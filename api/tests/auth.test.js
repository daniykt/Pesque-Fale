process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const request = require('supertest');
const pool = require('../src/config/database');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');
const crypto = require('crypto');
const util = require('util');
const jwt = require('jsonwebtoken');

const sha256 = (valor) => crypto.createHash('sha256').update(valor).digest('hex');

function conferirInsertDoRefresh([sql, params], usuarioId, refreshToken) {
  expect(sql).toMatch(/INSERT INTO refresh_tokens/);
  expect(params).toEqual([usuarioId, sha256(refreshToken), '30 days']);
  expect(JSON.stringify([sql, params])).not.toContain(refreshToken);
}

const usuarioMock = {
  id: 'user-1',
  nome: 'Fulano',
  email: 'fulano@teste.com',
  username: 'fulano',
  foto_perfil: null,
  banner: null,
  bio: '',
  localizacao: '',
  onboarding_concluido: false,
  criado_em: '2026-01-01T00:00:00.000Z',
};

describe('POST /v1/auth/cadastro', () => {
  beforeEach(() => pool.query.mockReset());

  it('201 com campos válidos', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [usuarioMock] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/cadastro').send({
      nome: 'Fulano',
      email: 'fulano@teste.com',
      senha: '123456',
      confirmarSenha: '123456',
    });

    expect(res.status).toBe(201);
    expect(res.body.data).toHaveProperty('access_token');
    expect(res.body.data.usuario.email).toBe('fulano@teste.com');
  });

  it('201 devolve refresh_token e guarda só o hash dele', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [usuarioMock] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/cadastro').send({
      nome: 'Fulano',
      email: 'fulano@teste.com',
      senha: '123456',
      confirmarSenha: '123456',
    });

    expect(res.status).toBe(201);
    const { refresh_token } = res.body.data;
    expect(refresh_token).toMatch(/^[A-Za-z0-9_-]{43}$/);
    conferirInsertDoRefresh(pool.query.mock.calls[2], 'user-1', refresh_token);
  });

  it('400 quando nome tem menos de 2 caracteres', async () => {
    const res = await request(app).post('/v1/auth/cadastro').send({
      nome: 'F',
      email: 'fulano@teste.com',
      senha: '123456',
      confirmarSenha: '123456',
    });
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
  });

  it('400 quando senha tem menos de 6 caracteres', async () => {
    const res = await request(app).post('/v1/auth/cadastro').send({
      nome: 'Fulano',
      email: 'fulano@teste.com',
      senha: '123',
      confirmarSenha: '123',
    });
    expect(res.status).toBe(400);
    expect(res.body.details[0].campo).toBe('senha');
  });

  it('400 quando senhas não conferem', async () => {
    const res = await request(app).post('/v1/auth/cadastro').send({
      nome: 'Fulano',
      email: 'fulano@teste.com',
      senha: '123456',
      confirmarSenha: '654321',
    });
    expect(res.status).toBe(400);
    expect(res.body.details[0].campo).toBe('confirmarSenha');
  });

  it('409 quando email já existe', async () => {
    pool.query.mockResolvedValueOnce({ rows: [{ id: 'user-x' }] });

    const res = await request(app).post('/v1/auth/cadastro').send({
      nome: 'Fulano',
      email: 'fulano@teste.com',
      senha: '123456',
      confirmarSenha: '123456',
    });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('EMAIL_JA_CADASTRADO');
  });
});

describe('POST /v1/auth/login', () => {
  beforeEach(() => pool.query.mockReset());

  it('200 com credenciais válidas', async () => {
    const bcrypt = require('bcryptjs');
    const hash = await bcrypt.hash('123456', 1);
    pool.query
      .mockResolvedValueOnce({ rows: [{ ...usuarioMock, senha_hash: hash }] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/login').send({
      email: 'fulano@teste.com',
      senha: '123456',
    });
    expect(res.status).toBe(200);
    expect(res.body.data).toHaveProperty('access_token');
  });

  it('200 mantém o access_token de 24 h e devolve refresh_token guardado só como hash', async () => {
    const bcrypt = require('bcryptjs');
    const hash = await bcrypt.hash('123456', 1);
    pool.query
      .mockResolvedValueOnce({ rows: [{ ...usuarioMock, senha_hash: hash }] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/login').send({
      email: 'fulano@teste.com',
      senha: '123456',
    });

    expect(res.status).toBe(200);
    const payload = jwt.verify(res.body.data.access_token, 'test_secret');
    expect(payload.id).toBe('user-1');
    expect(payload.email).toBe('fulano@teste.com');
    expect(payload.exp - payload.iat).toBe(24 * 60 * 60);

    const { refresh_token } = res.body.data;
    expect(refresh_token).toMatch(/^[A-Za-z0-9_-]{43}$/);
    conferirInsertDoRefresh(pool.query.mock.calls[1], 'user-1', refresh_token);
  });

  it('cada login gera um refresh_token diferente', async () => {
    const bcrypt = require('bcryptjs');
    const hash = await bcrypt.hash('123456', 1);
    pool.query
      .mockResolvedValueOnce({ rows: [{ ...usuarioMock, senha_hash: hash }] })
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ ...usuarioMock, senha_hash: hash }] })
      .mockResolvedValueOnce({ rows: [] });

    const corpo = { email: 'fulano@teste.com', senha: '123456' };
    const primeiro = await request(app).post('/v1/auth/login').send(corpo);
    const segundo = await request(app).post('/v1/auth/login').send(corpo);

    expect(primeiro.body.data.refresh_token).not.toBe(segundo.body.data.refresh_token);
  });

  it('401 não gera refresh_token', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/login').send({
      email: 'naoexiste@teste.com',
      senha: '123456',
    });

    expect(res.status).toBe(401);
    expect(res.body).not.toHaveProperty('data');
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  it('401 com senha errada', async () => {
    const bcrypt = require('bcryptjs');
    const hash = await bcrypt.hash('outrasenha', 1);
    pool.query.mockResolvedValueOnce({
      rows: [{ ...usuarioMock, senha_hash: hash }],
    });

    const res = await request(app).post('/v1/auth/login').send({
      email: 'fulano@teste.com',
      senha: '123456',
    });
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('CREDENCIAIS_INVALIDAS');
  });

  it('401 quando usuário não existe', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/login').send({
      email: 'naoexiste@teste.com',
      senha: '123456',
    });
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('CREDENCIAIS_INVALIDAS');
  });
});

describe('login e cadastro sem a tabela refresh_tokens', () => {
  const TOKEN_FIXO = Buffer.alloc(32, 7);
  const TOKEN_FIXO_TEXTO = TOKEN_FIXO.toString('base64url');
  let erroLog;
  let randomBytes;

  beforeEach(() => {
    pool.query.mockReset();
    erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
    const original = crypto.randomBytes;
    randomBytes = jest
      .spyOn(crypto, 'randomBytes')
      .mockImplementation((tamanho, ...resto) => (tamanho === 32 ? TOKEN_FIXO : original(tamanho, ...resto)));
  });

  afterEach(() => {
    erroLog.mockRestore();
    randomBytes.mockRestore();
  });

  const tabelaAusente = () =>
    Object.assign(new Error('relation "refresh_tokens" does not exist'), { code: '42P01' });

  const textoDosLogs = () =>
    erroLog.mock.calls
      .flat()
      .map((arg) => (arg instanceof Error ? `${arg.message} ${arg.stack}` : util.inspect(arg, { depth: 5 })))
      .join(' ');

  function conferirLogSemDadosSensiveis(...proibidos) {
    expect(erroLog).toHaveBeenCalledTimes(1);
    expect(erroLog).toHaveBeenCalledWith('Falha ao emitir o refresh token:', '42P01', 'relation "refresh_tokens" does not exist');
    const logs = textoDosLogs();
    for (const valor of [TOKEN_FIXO_TEXTO, sha256(TOKEN_FIXO_TEXTO), ...proibidos]) {
      expect(logs).not.toContain(valor);
    }
  }

  it('login responde 200 com access_token e usuario, sem refresh_token, e registra o erro', async () => {
    const bcrypt = require('bcryptjs');
    const hash = await bcrypt.hash('senhaSecreta1', 1);
    pool.query
      .mockResolvedValueOnce({ rows: [{ ...usuarioMock, senha_hash: hash }] })
      .mockRejectedValueOnce(tabelaAusente());

    const res = await request(app).post('/v1/auth/login').send({
      email: 'fulano@teste.com',
      senha: 'senhaSecreta1',
    });

    expect(res.status).toBe(200);
    expect(Object.keys(res.body.data).sort()).toEqual(['access_token', 'usuario']);
    expect(jwt.verify(res.body.data.access_token, 'test_secret').id).toBe('user-1');
    expect(res.body.data.usuario.email).toBe('fulano@teste.com');
    expect(pool.query.mock.calls[1][1][1]).toBe(sha256(TOKEN_FIXO_TEXTO));
    conferirLogSemDadosSensiveis('senhaSecreta1', hash, 'fulano@teste.com');
  });

  it('cadastro responde 201 com access_token e usuario, sem refresh_token, e registra o erro', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [usuarioMock] })
      .mockRejectedValueOnce(tabelaAusente());

    const res = await request(app).post('/v1/auth/cadastro').send({
      nome: 'Fulano',
      email: 'fulano@teste.com',
      senha: 'senhaSecreta1',
      confirmarSenha: 'senhaSecreta1',
    });

    expect(res.status).toBe(201);
    expect(Object.keys(res.body.data).sort()).toEqual(['access_token', 'usuario']);
    expect(jwt.verify(res.body.data.access_token, 'test_secret').id).toBe('user-1');
    expect(res.body.data.usuario.email).toBe('fulano@teste.com');
    expect(pool.query.mock.calls[2][1][1]).toBe(sha256(TOKEN_FIXO_TEXTO));
    conferirLogSemDadosSensiveis('senhaSecreta1', 'fulano@teste.com');
  });
});

describe('POST /v1/auth/refresh', () => {
  beforeEach(() => pool.query.mockReset());

  it('200 troca o refresh token por um par novo numa única query', async () => {
    pool.query.mockResolvedValueOnce({ rows: [{ id: 'user-1', email: 'fulano@teste.com' }] });

    const res = await request(app).post('/v1/auth/refresh').send({ refresh_token: 'antigo' });

    expect(res.status).toBe(200);
    expect(Object.keys(res.body.data).sort()).toEqual(['access_token', 'refresh_token']);

    const payload = jwt.verify(res.body.data.access_token, 'test_secret');
    expect(payload.id).toBe('user-1');
    expect(payload.email).toBe('fulano@teste.com');
    expect(payload.exp - payload.iat).toBe(24 * 60 * 60);

    const novo = res.body.data.refresh_token;
    expect(novo).toMatch(/^[A-Za-z0-9_-]{43}$/);
    expect(novo).not.toBe('antigo');

    expect(pool.query).toHaveBeenCalledTimes(1);
    const [sql, params] = pool.query.mock.calls[0];
    expect(params).toEqual([sha256('antigo'), sha256(novo), '30 days']);
    expect(JSON.stringify(params)).not.toContain('antigo');
    expect(JSON.stringify(params)).not.toContain(novo);
  });

  it('a query revoga o antigo só se ele estiver ativo e cria o novo a partir dele', async () => {
    pool.query.mockResolvedValueOnce({ rows: [{ id: 'user-1', email: 'fulano@teste.com' }] });

    await request(app).post('/v1/auth/refresh').send({ refresh_token: 'antigo' });

    const sql = pool.query.mock.calls[0][0].replace(/\s+/g, ' ');
    expect(sql).toContain('UPDATE refresh_tokens SET revogado_em = now()');
    expect(sql).toContain('WHERE token_hash = $1 AND revogado_em IS NULL AND expira_em > now()');
    expect(sql).toContain('INSERT INTO refresh_tokens (usuario_id, token_hash, expira_em) SELECT usuario_id, $2, now() + $3::interval FROM antigo');
  });

  it('401 REFRESH_TOKEN_INVALIDO quando o token não existe, expirou ou já foi usado', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app).post('/v1/auth/refresh').send({ refresh_token: 'usado' });

    expect(res.status).toBe(401);
    expect(res.body).toEqual({
      error: 'REFRESH_TOKEN_INVALIDO',
      message: 'Sua sessão expirou. Entre de novo.',
    });
  });

  it.each([
    ['sem corpo', undefined],
    ['sem refresh_token', {}],
    ['refresh_token vazio', { refresh_token: '' }],
    ['refresh_token que não é texto', { refresh_token: 123 }],
  ])('400 VALIDATION_ERROR %s, sem consultar o banco', async (_caso, corpo) => {
    const req = request(app).post('/v1/auth/refresh');
    const res = corpo === undefined ? await req : await req.send(corpo);

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
    expect(res.body.details[0].campo).toBe('refresh_token');
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('não exige o access token', async () => {
    pool.query.mockResolvedValueOnce({ rows: [{ id: 'user-1', email: 'fulano@teste.com' }] });

    const res = await request(app)
      .post('/v1/auth/refresh')
      .set('Authorization', 'Bearer token_vencido')
      .send({ refresh_token: 'antigo' });

    expect(res.status).toBe(200);
  });

  it('500 INTERNAL_ERROR quando o banco falha, sem o refresh_token no log', async () => {
    const erro = jest.spyOn(console, 'error').mockImplementation(() => {});
    pool.query.mockRejectedValueOnce(new Error('falhou'));

    const res = await request(app).post('/v1/auth/refresh').send({ refresh_token: 'tokenEnviadoPeloApp' });

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('INTERNAL_ERROR');
    expect(erro).toHaveBeenCalled();
    const logs = erro.mock.calls
      .flat()
      .map((arg) => (arg instanceof Error ? `${arg.message} ${arg.stack}` : util.inspect(arg, { depth: 5 })))
      .join(' ');
    expect(logs).not.toContain('tokenEnviadoPeloApp');
    expect(logs).not.toContain(sha256('tokenEnviadoPeloApp'));
    erro.mockRestore();
  });
});

describe('POST /v1/auth/logout', () => {
  beforeEach(() => pool.query.mockReset());

  it('204 revoga o refresh token pelo hash, sem corpo na resposta', async () => {
    pool.query.mockResolvedValueOnce({ rowCount: 1, rows: [] });

    const res = await request(app).post('/v1/auth/logout').send({ refresh_token: 'ativo' });

    expect(res.status).toBe(204);
    expect(res.body).toEqual({});
    expect(pool.query).toHaveBeenCalledTimes(1);
    const [sql, params] = pool.query.mock.calls[0];
    expect(sql.replace(/\s+/g, ' ')).toContain(
      'UPDATE refresh_tokens SET revogado_em = now() WHERE token_hash = $1 AND revogado_em IS NULL'
    );
    expect(params).toEqual([sha256('ativo')]);
  });

  it('204 também quando o token não existe ou já foi revogado (idempotente)', async () => {
    pool.query.mockResolvedValue({ rowCount: 0, rows: [] });

    const primeiro = await request(app).post('/v1/auth/logout').send({ refresh_token: 'revogado' });
    const segundo = await request(app).post('/v1/auth/logout').send({ refresh_token: 'revogado' });

    expect(primeiro.status).toBe(204);
    expect(segundo.status).toBe(204);
  });

  it('não exige o access token', async () => {
    pool.query.mockResolvedValueOnce({ rowCount: 1, rows: [] });

    const res = await request(app)
      .post('/v1/auth/logout')
      .set('Authorization', 'Bearer token_vencido')
      .send({ refresh_token: 'ativo' });

    expect(res.status).toBe(204);
  });

  it('depois do logout, o mesmo token não renova a sessão', async () => {
    pool.query
      .mockResolvedValueOnce({ rowCount: 1, rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    await request(app).post('/v1/auth/logout').send({ refresh_token: 'ativo' });
    const res = await request(app).post('/v1/auth/refresh').send({ refresh_token: 'ativo' });

    expect(res.status).toBe(401);
    expect(res.body.error).toBe('REFRESH_TOKEN_INVALIDO');
    expect(pool.query.mock.calls[1][1][0]).toBe(sha256('ativo'));
  });

  it.each([
    ['sem corpo', undefined],
    ['sem refresh_token', {}],
    ['refresh_token vazio', { refresh_token: '' }],
    ['refresh_token que não é texto', { refresh_token: 123 }],
  ])('400 VALIDATION_ERROR %s, sem consultar o banco', async (_caso, corpo) => {
    const req = request(app).post('/v1/auth/logout');
    const res = corpo === undefined ? await req : await req.send(corpo);

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
    expect(res.body.details[0].campo).toBe('refresh_token');
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('500 INTERNAL_ERROR quando o banco falha, sem o refresh_token no log', async () => {
    const erro = jest.spyOn(console, 'error').mockImplementation(() => {});
    pool.query.mockRejectedValueOnce(new Error('falhou'));

    const res = await request(app).post('/v1/auth/logout').send({ refresh_token: 'tokenEnviadoPeloApp' });

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('INTERNAL_ERROR');
    const logs = erro.mock.calls
      .flat()
      .map((arg) => (arg instanceof Error ? `${arg.message} ${arg.stack}` : util.inspect(arg, { depth: 5 })))
      .join(' ');
    expect(logs).not.toContain('tokenEnviadoPeloApp');
    expect(logs).not.toContain(sha256('tokenEnviadoPeloApp'));
    erro.mockRestore();
  });
});

describe('Middleware JWT', () => {
  it('401 sem token em rota protegida', async () => {
    const res = await request(app).get('/v1/usuarios/me');
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('TOKEN_INVALIDO');
  });

  it('401 com token inválido', async () => {
    const res = await request(app)
      .get('/v1/usuarios/me')
      .set('Authorization', 'Bearer token_invalido');
    expect(res.status).toBe(401);
    expect(res.body.error).toBe('TOKEN_INVALIDO');
  });

  it('200 com token válido', async () => {
    pool.query.mockReset();
    pool.query.mockResolvedValue({
      rows: [{ ...usuarioMock, seguidores: '0', seguindo: '0' }],
    });
    const token = gerarToken('user-1');
    const res = await request(app)
      .get('/v1/usuarios/me')
      .set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
  });
});