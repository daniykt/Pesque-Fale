jest.mock('../src/config/database', () => ({ query: jest.fn() }));
jest.mock('../src/config/socket-emitter', () => ({ emitToUser: jest.fn() }));
jest.mock('../src/modules/push/push.service', () => ({
  ...jest.requireActual('../src/modules/push/push.service'),
  dispararPush: jest.fn(),
  dispararPushDeMensagem: jest.fn(),
}));

const pool = require('../src/config/database');
const push = require('../src/modules/push/push.service');
const { criarNotificacao } = require('../src/modules/notificacoes/notificacoes.helper');
const { emitirAvisosDaConversa } = require('../src/modules/chat/chat.mensagens');

const ANA = '11111111-1111-4111-8111-111111111111';
const BIA = '22222222-2222-4222-8222-222222222222';

function linhaNotificacao(extra) {
  return {
    id: 'n1',
    para: BIA,
    de_id: ANA,
    de: 'Ana',
    de_username: 'ana',
    de_foto: null,
    de_volta: false,
    ja_sigo_de: false,
    texto: null,
    post_id: null,
    chat_id: null,
    lida: false,
    criado_em: new Date(),
    ...extra,
  };
}

describe('de onde sai o push', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    pool.query.mockReset();
  });

  describe('criarNotificacao', () => {
    it('comentário gera push para o dono da publicação', async () => {
      pool.query.mockResolvedValueOnce({
        rows: [linhaNotificacao({ tipo: 'comentario', texto: 'que peixe!', post_id: 'p1' })],
      });

      await criarNotificacao({ para: BIA, deId: ANA, tipo: 'comentario', texto: 'que peixe!', postId: 'p1' });

      expect(push.dispararPush).toHaveBeenCalledTimes(1);
      const [para, mensagem] = push.dispararPush.mock.calls[0];
      expect(para).toBe(BIA);
      expect(mensagem.corpo).toBe('Ana comentou na sua publicação');
      expect(mensagem.dados).toMatchObject({ tipo: 'comentario', postId: 'p1' });
    });

    it('novo seguidor gera push', async () => {
      pool.query.mockResolvedValueOnce({ rows: [linhaNotificacao({ tipo: 'seguindo', de_volta: true })] });

      await criarNotificacao({ para: BIA, deId: ANA, tipo: 'seguindo', deVolta: true });

      expect(push.dispararPush).toHaveBeenCalledWith(BIA, expect.objectContaining({ corpo: 'Ana seguiu você de volta' }));
    });

    it('curtida cria a notificação interna, mas não gera push', async () => {
      pool.query.mockResolvedValueOnce({ rows: [linhaNotificacao({ tipo: 'curtida', post_id: 'p1' })] });

      await criarNotificacao({ para: BIA, deId: ANA, tipo: 'curtida', postId: 'p1' });

      expect(pool.query).toHaveBeenCalledTimes(1);
      expect(push.dispararPush).not.toHaveBeenCalled();
    });

    it('não manda push para si mesmo', async () => {
      await criarNotificacao({ para: ANA, deId: ANA, tipo: 'comentario', postId: 'p1' });

      expect(pool.query).not.toHaveBeenCalled();
      expect(push.dispararPush).not.toHaveBeenCalled();
    });

    it('se a notificação não foi criada, não manda push', async () => {
      pool.query.mockResolvedValueOnce({ rows: [] });

      await criarNotificacao({ para: BIA, deId: ANA, tipo: 'seguindo' });

      expect(push.dispararPush).not.toHaveBeenCalled();
    });

    it('se gravar a notificação falhar, não manda push', async () => {
      const erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
      pool.query.mockRejectedValueOnce(new Error('falha'));

      await criarNotificacao({ para: BIA, deId: ANA, tipo: 'comentario', postId: 'p1' });

      expect(push.dispararPush).not.toHaveBeenCalled();
      erroLog.mockRestore();
    });
  });

  describe('emitirAvisosDaConversa (texto, foto e publicação compartilhada passam por aqui)', () => {
    const chatId = [ANA, BIA].sort().join('_');

    it.each(['texto', 'imagem', 'publicacao'])('mensagem do tipo %s gera push só para o destinatário', async (tipo) => {
      pool.query.mockResolvedValueOnce({ rows: [{ count: '5' }] });
      const mensagem = { id: 'm1', chatId, userId: ANA, nome: 'Ana', tipo, texto: 'oi' };

      await emitirAvisosDaConversa(chatId, ANA, mensagem);

      expect(push.dispararPushDeMensagem).toHaveBeenCalledTimes(1);
      expect(push.dispararPushDeMensagem).toHaveBeenCalledWith(BIA, mensagem);
    });

    it('não acrescenta consultas ao banco no fluxo da mensagem', async () => {
      pool.query.mockResolvedValueOnce({ rows: [{ count: '5' }] });

      await emitirAvisosDaConversa(chatId, ANA, { id: 'm1', chatId, userId: ANA, tipo: 'texto' });

      expect(pool.query).toHaveBeenCalledTimes(1);
    });

    it('mesmo se os avisos do socket falharem, o push sai', async () => {
      const erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
      pool.query.mockRejectedValueOnce(new Error('falha'));

      await emitirAvisosDaConversa(chatId, BIA, { id: 'm1', chatId, userId: BIA, tipo: 'texto' });

      expect(push.dispararPushDeMensagem).toHaveBeenCalledWith(ANA, expect.objectContaining({ id: 'm1' }));
      erroLog.mockRestore();
    });
  });
});
