process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));
jest.mock('../src/config/socket-emitter', () => ({
  init: jest.fn(),
  emitToUser: jest.fn(),
  emitToFeed: jest.fn(),
}));

const request = require('supertest');
const pool = require('../src/config/database');
const { emitToUser } = require('../src/config/socket-emitter');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const EU = '11111111-1111-4111-8111-111111111111';
const OUTRO = '22222222-2222-4222-8222-222222222222';
const AUTOR = '33333333-3333-4333-8333-333333333333';
const PUBLICACAO = '44444444-4444-4444-8444-444444444444';
const CHAT_ID = `${EU}_${OUTRO}`;

const token = gerarToken(EU);

const publicacaoRow = {
  id: PUBLICACAO,
  imagem_url: 'https://res.cloudinary.com/demo/image/upload/tilapia.jpg',
  descricao: 'Tilápia de 2 kg no fim da tarde',
  autor_id: AUTOR,
  autor_nome: 'Carlos',
  autor_username: 'carlos_pesca',
  autor_foto: 'https://res.cloudinary.com/demo/image/upload/carlos.jpg',
  autor_email: 'carlos@teste.com',
  autor_senha_hash: 'hash',
};

function comBanco({ mutuo = true, publicacao = publicacaoRow, mensagensExistentes = 0, falharEm = null } = {}) {
  let total = mensagensExistentes;
  pool.query.mockImplementation(async (sql, params) => {
    if (falharEm && falharEm.test(sql)) throw new Error('falha simulada no banco');
    if (/AS mutuo/.test(sql)) return { rows: [{ mutuo }] };
    if (/FROM publicacoes p/.test(sql)) return { rows: publicacao ? [publicacao] : [] };
    if (/SELECT nome FROM usuarios/.test(sql)) return { rows: [{ nome: 'Ana' }] };
    if (/INSERT INTO chats/.test(sql)) return { rows: [] };
    if (/INSERT INTO mensagens/.test(sql)) {
      total++;
      const [chatId, userId, nome, texto, publicacaoId] = params;
      return {
        rows: [{
          id: 'msg-1',
          chat_id: chatId,
          user_id: userId,
          nome,
          texto,
          status: 'enviado',
          criado_em: '2026-12-07T12:00:00.000Z',
          tipo: 'publicacao',
          publicacao_id: publicacaoId,
        }],
      };
    }
    if (/SELECT COUNT\(\*\) FROM mensagens/.test(sql)) return { rows: [{ count: String(total) }] };
    if (/SELECT id, nome, username, foto_perfil FROM usuarios/.test(sql)) {
      return { rows: [{ id: EU, nome: 'Ana', username: 'ana', foto_perfil: null }] };
    }
    throw new Error(`query inesperada: ${sql}`);
  });
}

function compartilhar(corpo, comToken = true) {
  const req = request(app).post('/v1/chats/compartilhar');
  if (comToken) req.set('Authorization', `Bearer ${token}`);
  return req.send(corpo);
}

function eventos(evento) {
  return emitToUser.mock.calls.filter(([, e]) => e === evento);
}

const mensagemEsperada = {
  id: 'msg-1',
  chatId: CHAT_ID,
  userId: EU,
  nome: 'Ana',
  texto: 'Compartilhou uma publicação',
  status: 'enviado',
  criadoEm: '2026-12-07T12:00:00.000Z',
  tipo: 'publicacao',
  publicacao: {
    id: PUBLICACAO,
    imagemUrl: 'https://res.cloudinary.com/demo/image/upload/tilapia.jpg',
    descricao: 'Tilápia de 2 kg no fim da tarde',
    autor: {
      id: AUTOR,
      nome: 'Carlos',
      username: 'carlos_pesca',
      fotoUrl: 'https://res.cloudinary.com/demo/image/upload/carlos.jpg',
    },
  },
  imagem: null,
};

describe('POST /v1/chats/compartilhar', () => {
  beforeEach(() => {
    pool.query.mockReset();
    emitToUser.mockReset();
  });

  it('201 grava a mensagem de tipo publicacao e devolve os dados da publicação', async () => {
    comBanco();

    const res = await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    expect(res.status).toBe(201);
    expect(res.body.data).toEqual(mensagemEsperada);

    const insert = pool.query.mock.calls.find(([sql]) => /INSERT INTO mensagens/.test(sql));
    expect(insert[0]).toMatch(/'publicacao'/);
    expect(insert[1]).toEqual([CHAT_ID, EU, 'Ana', 'Compartilhou uma publicação', PUBLICACAO]);
  });

  it('cria a conversa com os participantes ordenados', async () => {
    comBanco();

    await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    const insertChat = pool.query.mock.calls.find(([sql]) => /INSERT INTO chats/.test(sql));
    expect(insertChat[1]).toEqual([CHAT_ID, EU, OUTRO]);
  });

  it('a resposta não expõe email nem senha_hash', async () => {
    comBanco();

    const res = await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    const json = JSON.stringify(res.body);
    expect(json).not.toMatch(/email|senha_hash|firebase_uid/);
  });

  it('primeira mensagem emite nova_conversa, preview e nova_mensagem pros dois', async () => {
    comBanco({ mensagensExistentes: 0 });

    await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    expect(eventos('nova_conversa').map(([id]) => id).sort()).toEqual([EU, OUTRO]);
    expect(eventos('nova_conversa')[0][2].ultimaMensagem).toEqual(mensagemEsperada);

    const previews = eventos('nova_mensagem_em_conversa');
    expect(previews.map(([id]) => id).sort()).toEqual([EU, OUTRO]);
    expect(previews[0][2]).toEqual({
      conversaId: CHAT_ID,
      previewTexto: 'Compartilhou uma publicação',
      timestamp: '2026-12-07T12:00:00.000Z',
      remetenteId: EU,
    });

    const novas = eventos('nova_mensagem');
    expect(novas.map(([id]) => id).sort()).toEqual([EU, OUTRO]);
    novas.forEach(([, , payload]) => expect(payload).toEqual(mensagemEsperada));
  });

  it('conversa que já tinha mensagens não emite nova_conversa', async () => {
    comBanco({ mensagensExistentes: 3 });

    await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    expect(eventos('nova_conversa')).toHaveLength(0);
    expect(eventos('nova_mensagem_em_conversa')).toHaveLength(2);
    expect(eventos('nova_mensagem')).toHaveLength(2);
  });

  it('falha depois do insert só loga: responde 201 e ainda emite nova_mensagem', async () => {
    comBanco({ falharEm: /SELECT COUNT\(\*\) FROM mensagens/ });
    const erro = jest.spyOn(console, 'error').mockImplementation(() => {});

    const res = await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    expect(res.status).toBe(201);
    expect(eventos('nova_mensagem')).toHaveLength(2);
    expect(eventos('nova_mensagem_em_conversa')).toHaveLength(2);
    erro.mockRestore();
  });

  it('403 SEM_MUTUAL_FOLLOW quando não se seguem mutuamente, sem gravar nada', async () => {
    comBanco({ mutuo: false });

    const res = await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    expect(res.status).toBe(403);
    expect(res.body.error).toBe('SEM_MUTUAL_FOLLOW');
    expect(pool.query.mock.calls.some(([sql]) => /INSERT/.test(sql))).toBe(false);
    expect(emitToUser).not.toHaveBeenCalled();
  });

  it('404 PUBLICACAO_NAO_ENCONTRADA quando a publicação não existe, sem gravar nada', async () => {
    comBanco({ publicacao: null });

    const res = await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    expect(res.status).toBe(404);
    expect(res.body.error).toBe('PUBLICACAO_NAO_ENCONTRADA');
    expect(pool.query.mock.calls.some(([sql]) => /INSERT/.test(sql))).toBe(false);
    expect(emitToUser).not.toHaveBeenCalled();
  });

  it.each([
    ['sem corpo', {}, ['outroId', 'publicacaoId']],
    ['outroId que não é uuid', { outroId: 'abc', publicacaoId: PUBLICACAO }, ['outroId']],
    ['publicacaoId que não é uuid', { outroId: OUTRO, publicacaoId: 42 }, ['publicacaoId']],
    ['para si mesmo', { outroId: EU, publicacaoId: PUBLICACAO }, ['outroId']],
  ])('400 VALIDATION_ERROR %s, sem consultar o banco', async (_caso, corpo, campos) => {
    const res = await compartilhar(corpo);

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
    expect(res.body.details.map((d) => d.campo)).toEqual(campos);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('401 sem token', async () => {
    const res = await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO }, false);

    expect(res.status).toBe(401);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('500 INTERNAL_ERROR quando o insert falha, sem emitir nada', async () => {
    comBanco({ falharEm: /INSERT INTO mensagens/ });
    const erro = jest.spyOn(console, 'error').mockImplementation(() => {});

    const res = await compartilhar({ outroId: OUTRO, publicacaoId: PUBLICACAO });

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('INTERNAL_ERROR');
    expect(emitToUser).not.toHaveBeenCalled();
    erro.mockRestore();
  });
});
