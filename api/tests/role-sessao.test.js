process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const request = require('supertest');
const bcrypt = require('bcryptjs');
const pool = require('../src/config/database');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const EXPRESSAO_ROLE = "to_jsonb(usuarios) ->> 'role' AS role";

const linhaUsuario = {
  id: 'user-1',
  nome: 'Fulano',
  email: 'fulano@teste.com',
  username: 'fulano',
  foto_perfil: null,
  banner: null,
  bio: '',
  localizacao: '',
  onboarding_concluido: true,
  criado_em: '2026-01-01T00:00:00.000Z',
};

function conferirSqlTolerante(sql) {
  expect(sql).toContain(EXPRESSAO_ROLE);
  expect(sql.replace(EXPRESSAO_ROLE, '')).not.toMatch(/\brole\b/);
}

function conferirSemSegredos(body, ...valores) {
  const texto = JSON.stringify(body);
  expect(texto).not.toContain('senha_hash');
  expect(texto).not.toContain('senhaHash');
  expect(texto).not.toContain('firebase_uid');
  expect(texto).not.toContain('firebaseUid');
  for (const valor of valores) expect(texto).not.toContain(valor);
}

beforeEach(() => pool.query.mockReset());

describe('POST /v1/auth/cadastro devolve o role', () => {
  const corpo = { nome: 'Fulano', email: 'fulano@teste.com', senha: '123456', confirmarSenha: '123456' };

  it('devolve o role que veio do banco', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ ...linhaUsuario, role: 'usuario' }] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/cadastro').send(corpo);

    expect(res.status).toBe(201);
    expect(res.body.data.usuario.role).toBe('usuario');
    conferirSqlTolerante(pool.query.mock.calls[1][0]);
  });

  it('sem a coluna role (migration 012 ausente) responde 201 com role usuario e sem segredos', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ ...linhaUsuario, role: null, senha_hash: 'hash-secreto', firebase_uid: 'fb-uid-secreto' }] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/cadastro').send(corpo);

    expect(res.status).toBe(201);
    expect(res.body.data.access_token).toBeDefined();
    expect(res.body.data.usuario.role).toBe('usuario');
    conferirSemSegredos(res.body, 'hash-secreto', 'fb-uid-secreto');
  });
});

describe('POST /v1/auth/login devolve o role', () => {
  let hash;

  beforeAll(async () => {
    hash = await bcrypt.hash('123456', 1);
  });

  it('devolve role admin para a conta admin', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ ...linhaUsuario, senha_hash: hash, role: 'admin' }] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/login').send({ email: 'fulano@teste.com', senha: '123456' });

    expect(res.status).toBe(200);
    expect(res.body.data.usuario.role).toBe('admin');
    conferirSqlTolerante(pool.query.mock.calls[0][0]);
  });

  it('sem a coluna role (migration 012 ausente) responde 200 com role usuario e sem segredos', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ ...linhaUsuario, senha_hash: hash, firebase_uid: 'fb-uid-secreto', role: null }] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/login').send({ email: 'fulano@teste.com', senha: '123456' });

    expect(res.status).toBe(200);
    expect(res.body.data.access_token).toBeDefined();
    expect(res.body.data.usuario.role).toBe('usuario');
    conferirSemSegredos(res.body, hash, 'fb-uid-secreto');
  });
});

describe('PATCH /v1/usuarios/me devolve o role', () => {
  const token = gerarToken('user-1');

  function mockUpdate(extra) {
    pool.query.mockResolvedValueOnce({ rows: [{ ...linhaUsuario, seguidores: '0', seguindo: '0', ...extra }] });
  }

  it('mantém role admin depois de editar o perfil', async () => {
    mockUpdate({ role: 'admin' });

    const res = await request(app).patch('/v1/usuarios/me').set('Authorization', `Bearer ${token}`).send({ nome: 'Novo nome' });

    expect(res.status).toBe(200);
    expect(res.body.data.role).toBe('admin');
    expect(pool.query).toHaveBeenCalledTimes(1);
    conferirSqlTolerante(pool.query.mock.calls[0][0]);
  });

  it('sem a coluna role (migration 012 ausente) responde 200 com role usuario e sem segredos', async () => {
    mockUpdate({ role: null, senha_hash: 'hash-secreto', firebase_uid: 'fb-uid-secreto' });

    const res = await request(app)
      .patch('/v1/usuarios/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ onboardingConcluido: true });

    expect(res.status).toBe(200);
    expect(res.body.data.role).toBe('usuario');
    conferirSemSegredos(res.body, 'hash-secreto', 'fb-uid-secreto');
  });

  it('o role do corpo é ignorado: não entra no UPDATE', async () => {
    mockUpdate({ role: 'usuario' });

    const res = await request(app)
      .patch('/v1/usuarios/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ nome: 'Novo nome', role: 'admin' });

    expect(res.status).toBe(200);
    expect(res.body.data.role).toBe('usuario');
    const [sql, valores] = pool.query.mock.calls[0];
    expect(sql).not.toMatch(/role\s*=/);
    expect(valores).not.toContain('admin');
  });
});
