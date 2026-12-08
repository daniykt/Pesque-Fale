process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const request = require('supertest');
const pool = require('../src/config/database');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const token = gerarToken('user-1');

const conversaMock = {
  id: 'user-1_user-2',
  outro_id: 'user-2',
  outro_nome: 'Henrique',
  outro_username: 'henrique',
  outro_foto: null,
  ultima_mensagem: 'Boa pescaria!',
  ultima_mensagem_em: '2026-01-01T00:00:00.000Z',
  nao_lidas: '0',
  criado_em: '2026-01-01T00:00:00.000Z',
};

const mensagemMock = {
  id: 'msg-1',
  chat_id: 'user-1_user-2',
  user_id: 'user-1',
  nome: 'Fulano',
  texto: 'Boa pescaria!',
  status: 'enviado',
  criado_em: '2026-01-01T00:00:00.000Z',
};

describe('GET /v1/chats', () => {
  beforeEach(() => pool.query.mockReset());

  it('200 retorna lista de conversas', async () => {
    pool.query.mockResolvedValueOnce({ rows: [conversaMock] });

    const res = await request(app)
      .get('/v1/chats')
      .set('Authorization', `Bearer ${token}`);

    expect(res.status).toBe(200);
    expect(res.body.data).toHaveLength(1);
    expect(res.body.data[0]).toHaveProperty('outroId');
    expect(res.body.data[0]).toHaveProperty('naoLidas');
  });

  it('401 sem token', async () => {
    const res = await request(app).get('/v1/chats');
    expect(res.status).toBe(401);
  });

  it('lista vazia quando não há conversas', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app)
      .get('/v1/chats')
      .set('Authorization', `Bearer ${token}`);

    expect(res.status).toBe(200);
    expect(res.body.data).toHaveLength(0);
  });
});

describe('GET /v1/chats/:chatId/mensagens', () => {
  beforeEach(() => pool.query.mockReset());

  it('200 retorna histórico paginado', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ id: 'user-1_user-2' }] })
      .mockResolvedValueOnce({ rows: [mensagemMock] })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });

    const res = await request(app)
      .get('/v1/chats/user-1_user-2/mensagens')
      .set('Authorization', `Bearer ${token}`);

    expect(res.status).toBe(200);
    expect(res.body.data).toHaveLength(1);
    expect(res.body.data[0]).toHaveProperty('texto');
    expect(res.body.data[0]).toHaveProperty('status');
    expect(res.body.meta).toHaveProperty('total');
  });

  it('mensagem de texto anterior à migration 009 vem com tipo texto e publicacao null', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ id: 'user-1_user-2' }] })
      .mockResolvedValueOnce({ rows: [mensagemMock] })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });

    const res = await request(app)
      .get('/v1/chats/user-1_user-2/mensagens')
      .set('Authorization', `Bearer ${token}`);

    expect(res.body.data[0]).toEqual({
      id: 'msg-1',
      chatId: 'user-1_user-2',
      userId: 'user-1',
      nome: 'Fulano',
      texto: 'Boa pescaria!',
      status: 'enviado',
      criadoEm: '2026-01-01T00:00:00.000Z',
      tipo: 'texto',
      publicacao: null,
      imagem: null,
    });
  });

  it('publicação compartilhada vem com os dados da publicação e do autor, sem email', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ id: 'user-1_user-2' }] })
      .mockResolvedValueOnce({
        rows: [{
          ...mensagemMock,
          texto: 'Compartilhou uma publicação',
          tipo: 'publicacao',
          publicacao_id: 'pub-1',
          publicacao_ref_id: 'pub-1',
          publicacao_imagem_url: 'https://res.cloudinary.com/demo/image/upload/pub.jpg',
          publicacao_descricao: 'Tucunaré na represa',
          publicacao_autor_id: 'user-3',
          publicacao_autor_nome: 'Carlos',
          publicacao_autor_username: 'carlos_pesca',
          publicacao_autor_foto: null,
          email: 'nao-deve-sair@teste.com',
        }],
      })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });

    const res = await request(app)
      .get('/v1/chats/user-1_user-2/mensagens')
      .set('Authorization', `Bearer ${token}`);

    const [sql] = pool.query.mock.calls[1];
    expect(sql).toMatch(/LEFT JOIN publicacoes p ON p\.id = m\.publicacao_id/);
    expect(sql).toMatch(/LEFT JOIN usuarios a ON a\.id = p\.autor_id/);
    expect(res.body.data[0].tipo).toBe('publicacao');
    expect(res.body.data[0].publicacao).toEqual({
      id: 'pub-1',
      imagemUrl: 'https://res.cloudinary.com/demo/image/upload/pub.jpg',
      descricao: 'Tucunaré na represa',
      autor: { id: 'user-3', nome: 'Carlos', username: 'carlos_pesca', fotoUrl: null },
    });
    expect(JSON.stringify(res.body)).not.toMatch(/email/);
  });

  it('publicação compartilhada e depois excluída vem com tipo publicacao e publicacao null', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ id: 'user-1_user-2' }] })
      .mockResolvedValueOnce({
        rows: [{
          ...mensagemMock,
          texto: 'Compartilhou uma publicação',
          tipo: 'publicacao',
          publicacao_id: null,
          publicacao_ref_id: null,
        }],
      })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });

    const res = await request(app)
      .get('/v1/chats/user-1_user-2/mensagens')
      .set('Authorization', `Bearer ${token}`);

    expect(res.status).toBe(200);
    expect(res.body.data[0].tipo).toBe('publicacao');
    expect(res.body.data[0].publicacao).toBeNull();
    expect(res.body.data[0].texto).toBe('Compartilhou uma publicação');
  });

  it('foto enviada vem com tipo imagem, url e dimensões, e publicacao null', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ id: 'user-1_user-2' }] })
      .mockResolvedValueOnce({
        rows: [{
          ...mensagemMock,
          texto: 'Enviou uma foto',
          tipo: 'imagem',
          publicacao_id: null,
          publicacao_ref_id: null,
          imagem_url: 'https://res.cloudinary.com/demo/image/upload/chat/tucunare.jpg',
          imagem_largura: 1200,
          imagem_altura: 900,
        }],
      })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });

    const res = await request(app)
      .get('/v1/chats/user-1_user-2/mensagens')
      .set('Authorization', `Bearer ${token}`);

    expect(res.status).toBe(200);
    expect(res.body.data[0].tipo).toBe('imagem');
    expect(res.body.data[0].texto).toBe('Enviou uma foto');
    expect(res.body.data[0].publicacao).toBeNull();
    expect(res.body.data[0].imagem).toEqual({
      url: 'https://res.cloudinary.com/demo/image/upload/chat/tucunare.jpg',
      largura: 1200,
      altura: 900,
    });
  });

  it('404 quando chat não existe ou usuário não é participante', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app)
      .get('/v1/chats/nao-existe/mensagens')
      .set('Authorization', `Bearer ${token}`);

    expect(res.status).toBe(404);
    expect(res.body.error).toBe('CHAT_NAO_ENCONTRADO');
  });

  it('401 sem token', async () => {
    const res = await request(app).get('/v1/chats/user-1_user-2/mensagens');
    expect(res.status).toBe(401);
  });
});