jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const mockEnviar = jest.fn();
const mockInitializeApp = jest.fn(() => ({ name: 'pesque-fale-push' }));
const mockCert = jest.fn((c) => ({ certificado: c }));

jest.mock('firebase-admin/app', () => ({
  initializeApp: mockInitializeApp,
  getApps: () => [],
  cert: mockCert,
}));
jest.mock('firebase-admin/messaging', () => ({
  getMessaging: () => ({ sendEachForMulticast: mockEnviar }),
}));

const util = require('util');

const SEGREDO = 'CHAVE-SECRETA-FALSA';
const CREDENCIAL = Buffer.from(
  JSON.stringify({ project_id: 'teste', client_email: 'push@teste.iam', private_key: SEGREDO })
).toString('base64');
const DESTINATARIO = '7b3f2c1e-1111-4a2b-8c3d-000000000002';

function carregar(credencial) {
  process.env.FIREBASE_SERVICE_ACCOUNT = credencial;
  let servico;
  let pool;
  jest.isolateModules(() => {
    servico = require('../src/modules/push/push.service');
    pool = require('../src/config/database');
  });
  pool.query.mockReset();
  return { servico, pool };
}

function sucesso(n) {
  return { responses: Array.from({ length: n }, () => ({ success: true })) };
}

describe('push.service', () => {
  let erroLog;
  let avisoLog;

  beforeEach(() => {
    mockEnviar.mockReset();
    mockInitializeApp.mockClear();
    mockCert.mockClear();
    erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
    avisoLog = jest.spyOn(console, 'warn').mockImplementation(() => {});
  });

  afterEach(() => {
    erroLog.mockRestore();
    avisoLog.mockRestore();
    process.env.FIREBASE_SERVICE_ACCOUNT = '';
  });

  const todosOsLogs = () =>
    [...erroLog.mock.calls, ...avisoLog.mock.calls].map((args) => util.format(...args)).join('\n');

  describe('sem a credencial', () => {
    it('não consulta o banco nem o Firebase e avisa uma única vez', async () => {
      const { servico, pool } = carregar('');

      await servico.enviarPush(DESTINATARIO, { corpo: 'Ana começou a seguir você' });
      await servico.enviarPush(DESTINATARIO, { corpo: 'Ana começou a seguir você' });
      await servico.enviarPushDeMensagem(DESTINATARIO, { chatId: 'a_b', userId: 'u1', tipo: 'texto' });

      expect(pool.query).not.toHaveBeenCalled();
      expect(mockInitializeApp).not.toHaveBeenCalled();
      expect(mockEnviar).not.toHaveBeenCalled();
      expect(avisoLog).toHaveBeenCalledTimes(1);
      expect(util.format(...avisoLog.mock.calls[0])).toBe(
        '[push] FIREBASE_SERVICE_ACCOUNT não configurada: notificações push desligadas.'
      );
    });
  });

  describe('com a credencial inválida', () => {
    it('desliga o push com um único erro no log, sem mostrar o valor', async () => {
      const invalida = Buffer.from(`{ "private_key": "${SEGREDO}"`).toString('base64');
      const { servico, pool } = carregar(invalida);

      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });
      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });

      expect(pool.query).not.toHaveBeenCalled();
      expect(mockEnviar).not.toHaveBeenCalled();
      expect(erroLog).toHaveBeenCalledTimes(1);
      const logs = todosOsLogs();
      expect(logs).toContain('não é um JSON em base64 válido');
      expect(logs).not.toContain(SEGREDO);
      expect(logs).not.toContain(invalida);
    });

    it('se o Firebase recusar a credencial, desliga o push e loga só o código', async () => {
      mockCert.mockImplementationOnce(() => {
        const err = new Error(`Failed to parse private key: ${SEGREDO}`);
        err.code = 'app/invalid-credential';
        throw err;
      });
      const { servico, pool } = carregar(CREDENCIAL);

      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });
      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });

      expect(pool.query).not.toHaveBeenCalled();
      expect(erroLog).toHaveBeenCalledTimes(1);
      const logs = todosOsLogs();
      expect(logs).toContain('app/invalid-credential');
      expect(logs).not.toContain(SEGREDO);
    });
  });

  describe('com a credencial', () => {
    it('inicia o Firebase uma vez só, com a credencial decodificada', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query.mockResolvedValue({ rows: [{ token: 't1' }] });
      mockEnviar.mockResolvedValue(sucesso(1));

      await servico.enviarPush(DESTINATARIO, { corpo: 'a' });
      await servico.enviarPush(DESTINATARIO, { corpo: 'b' });

      expect(mockInitializeApp).toHaveBeenCalledTimes(1);
      expect(mockCert).toHaveBeenCalledWith(expect.objectContaining({ private_key: SEGREDO }));
      expect(mockEnviar).toHaveBeenCalledTimes(2);
    });

    it('envia para todos os aparelhos do destinatário, com dados em texto, prioridade alta e tag', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query.mockResolvedValueOnce({ rows: [{ token: 't1' }, { token: 't2' }] });
      mockEnviar.mockResolvedValueOnce(sucesso(2));

      await servico.enviarPush(DESTINATARIO, {
        corpo: 'Ana enviou uma mensagem',
        dados: { tipo: 'mensagem', chatId: 'a_b', deFoto: null, deUsername: undefined },
        tag: 'a_b',
      });

      const [sql, params] = pool.query.mock.calls[0];
      expect(sql).toBe('SELECT token FROM dispositivos_push WHERE usuario_id = $1');
      expect(params).toEqual([DESTINATARIO]);
      expect(mockEnviar).toHaveBeenCalledWith({
        tokens: ['t1', 't2'],
        notification: { body: 'Ana enviou uma mensagem' },
        data: { tipo: 'mensagem', chatId: 'a_b', para: DESTINATARIO },
        android: { priority: 'high', notification: { tag: 'a_b' } },
      });
    });

    it('sem aparelho registrado, não chama o Firebase', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query.mockResolvedValueOnce({ rows: [] });

      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });

      expect(mockEnviar).not.toHaveBeenCalled();
    });

    it('sem a migration 013, não envia e não loga erro', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      const err = new Error('relation "dispositivos_push" does not exist');
      err.code = '42P01';
      pool.query.mockRejectedValueOnce(err);

      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });

      expect(mockEnviar).not.toHaveBeenCalled();
      expect(erroLog).not.toHaveBeenCalled();
    });

    it('apaga os tokens que o FCM recusa e só loga o código dos outros erros', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query
        .mockResolvedValueOnce({ rows: [{ token: 'tok-ok' }, { token: 'tok-velho' }, { token: 'tok-ruim' }, { token: 'tok-falhou' }] })
        .mockResolvedValueOnce({ rowCount: 2 });
      mockEnviar.mockResolvedValueOnce({
        responses: [
          { success: true },
          { success: false, error: { code: 'messaging/registration-token-not-registered', message: 'tok-velho' } },
          { success: false, error: { code: 'messaging/invalid-registration-token', message: 'tok-ruim' } },
          { success: false, error: { code: 'messaging/internal-error', message: 'tok-falhou' } },
        ],
      });

      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });

      expect(pool.query).toHaveBeenCalledTimes(2);
      expect(pool.query.mock.calls[1]).toEqual([
        'DELETE FROM dispositivos_push WHERE token = ANY($1)',
        [['tok-velho', 'tok-ruim']],
      ]);
      const logs = todosOsLogs();
      expect(logs).toContain('messaging/internal-error');
      for (const t of ['tok-ok', 'tok-velho', 'tok-ruim', 'tok-falhou']) {
        expect(logs).not.toContain(t);
      }
    });

    it('sem token recusado, não apaga nada', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query.mockResolvedValueOnce({ rows: [{ token: 't1' }] });
      mockEnviar.mockResolvedValueOnce(sucesso(1));

      await servico.enviarPush(DESTINATARIO, { corpo: 'x' });

      expect(pool.query).toHaveBeenCalledTimes(1);
    });

    it('se o Firebase falhar, não lança e loga só o código', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query.mockResolvedValueOnce({ rows: [{ token: 'tok-secreto' }] });
      const err = new Error('falhou para tok-secreto');
      err.code = 'messaging/server-unavailable';
      mockEnviar.mockRejectedValueOnce(err);

      await expect(servico.enviarPush(DESTINATARIO, { corpo: 'x' })).resolves.toBeUndefined();

      const logs = todosOsLogs();
      expect(logs).toContain('messaging/server-unavailable');
      expect(logs).not.toContain('tok-secreto');
    });

    it('dispararPush não espera o envio nem deixa erro escapar', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query.mockRejectedValueOnce(new Error('banco fora'));

      expect(servico.dispararPush(DESTINATARIO, { corpo: 'x' })).toBeUndefined();
      await new Promise((r) => setImmediate(r));

      expect(mockEnviar).not.toHaveBeenCalled();
    });

    it('push de mensagem busca o remetente e envia ao destinatário', async () => {
      const { servico, pool } = carregar(CREDENCIAL);
      pool.query
        .mockResolvedValueOnce({ rows: [{ nome: 'Ana', username: 'ana', foto_perfil: 'https://foto/ana.jpg' }] })
        .mockResolvedValueOnce({ rows: [{ token: 't1' }] });
      mockEnviar.mockResolvedValueOnce(sucesso(1));

      await servico.enviarPushDeMensagem(DESTINATARIO, {
        chatId: 'u1_u2',
        userId: 'u1',
        nome: 'Ana',
        tipo: 'texto',
        texto: 'conteúdo que não pode aparecer',
      });

      expect(pool.query.mock.calls[0]).toEqual([
        'SELECT nome, username, foto_perfil FROM usuarios WHERE id = $1',
        ['u1'],
      ]);
      expect(pool.query.mock.calls[1][1]).toEqual([DESTINATARIO]);
      const enviado = mockEnviar.mock.calls[0][0];
      expect(enviado.notification).toEqual({ body: 'Ana enviou uma mensagem' });
      expect(enviado.data).toEqual({
        tipo: 'mensagem',
        chatId: 'u1_u2',
        deId: 'u1',
        de: 'Ana',
        deUsername: 'ana',
        deFoto: 'https://foto/ana.jpg',
        para: DESTINATARIO,
      });
      expect(JSON.stringify(enviado)).not.toContain('conteúdo que não pode aparecer');
    });
  });

  describe('textos', () => {
    const { pushDeNotificacao, pushDeMensagem } = carregar('').servico;

    it.each([
      ['texto', 'Ana enviou uma mensagem'],
      ['imagem', 'Ana enviou uma foto'],
      ['publicacao', 'Ana compartilhou uma publicação'],
      [undefined, 'Ana enviou uma mensagem'],
    ])('mensagem do tipo %s: "%s", sem o conteúdo, agrupada pela conversa', (tipo, corpo) => {
      const push = pushDeMensagem(
        { chatId: 'u1_u2', userId: 'u1', nome: 'Ana', tipo, texto: 'segredo da conversa' },
        { nome: 'Ana', username: 'ana', foto_perfil: null }
      );

      expect(push.corpo).toBe(corpo);
      expect(push.tag).toBe('u1_u2');
      expect(JSON.stringify(push)).not.toContain('segredo da conversa');
    });

    it('comentário: avisa sem o texto e leva a publicação', () => {
      const push = pushDeNotificacao({
        tipo: 'comentario',
        de: 'Ana',
        de_id: 'u1',
        de_username: 'ana',
        de_foto: null,
        post_id: 'p1',
        texto: 'texto do comentário',
      });

      expect(push.corpo).toBe('Ana comentou na sua publicação');
      expect(push.dados).toMatchObject({ tipo: 'comentario', postId: 'p1', deId: 'u1' });
      expect(JSON.stringify(push)).not.toContain('texto do comentário');
    });

    it.each([
      [false, 'Ana começou a seguir você'],
      [true, 'Ana seguiu você de volta'],
    ])('novo seguidor (de volta: %s): "%s"', (deVolta, corpo) => {
      const push = pushDeNotificacao({ tipo: 'seguindo', de: 'Ana', de_id: 'u1', de_volta: deVolta });

      expect(push.corpo).toBe(corpo);
      expect(push.dados).toMatchObject({ tipo: 'seguindo', deId: 'u1' });
    });

    it.each(['curtida', 'sistema', 'mensagem'])('%s não gera push', (tipo) => {
      expect(pushDeNotificacao({ tipo, de: 'Ana', de_id: 'u1' })).toBeNull();
    });
  });
});
