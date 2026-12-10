process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const util = require('util');
const request = require('supertest');
const pool = require('../src/config/database');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const ADMIN_ID = '7b3f2c1e-1111-4a2b-8c3d-000000000001';
const USUARIO_ID = '7b3f2c1e-1111-4a2b-8c3d-000000000002';

const NOVO_PONTO = {
  nome: 'Lago Azul',
  latitude: -21.6,
  longitude: -48.36,
  cidade: 'Matão',
  estado: 'sp',
  tipo: 'lago',
};

function linhaPonto() {
  return {
    id: 'ponto-1',
    nome: 'Lago Azul',
    descricao: null,
    latitude: '-21.60000000',
    longitude: '-48.36000000',
    cidade: 'Matão',
    estado: 'SP',
    tipo: 'lago',
    foto_capa: null,
    fotos: null,
    tags: null,
    avg_nota: '0',
    total_avaliacoes: 0,
    criado_por: ADMIN_ID,
    criado_em: '2026-12-10T00:00:00.000Z',
  };
}

function linhaUsuario(extra = {}) {
  return {
    id: USUARIO_ID,
    nome: 'Fulano',
    email: 'fulano@teste.com',
    username: 'fulano',
    foto_perfil: null,
    banner: null,
    bio: '',
    localizacao: '',
    onboarding_concluido: true,
    criado_em: '2026-01-01T00:00:00.000Z',
    seguidores: '0',
    seguindo: '0',
    sou_seguidor: null,
    me_segue: null,
    ...extra,
  };
}

const erroPg = (code, message, extra = {}) => Object.assign(new Error(message), { code, ...extra });

describe('POST /v1/pontos só para admin', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('sem token responde 401 sem consultar o banco', async () => {
    const res = await request(app).post('/v1/pontos').send(NOVO_PONTO);

    expect(res.status).toBe(401);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('conta comum recebe 403 SEM_PERMISSAO e o ponto não é criado', async () => {
    pool.query.mockResolvedValueOnce({ rows: [{ role: 'usuario' }] });

    const res = await request(app)
      .post('/v1/pontos')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`)
      .send(NOVO_PONTO);

    expect(res.status).toBe(403);
    expect(res.body).toEqual({ error: 'SEM_PERMISSAO', message: 'Só administradores podem fazer isso.' });
    expect(pool.query).toHaveBeenCalledTimes(1);
    expect(pool.query.mock.calls[0]).toEqual(['SELECT role FROM usuarios WHERE id = $1', [USUARIO_ID]]);
  });

  it('conta que não existe mais recebe 403', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });

    const res = await request(app)
      .post('/v1/pontos')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`)
      .send(NOVO_PONTO);

    expect(res.status).toBe(403);
    expect(res.body.error).toBe('SEM_PERMISSAO');
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  it('sem a migration 012 (coluna role ausente) responde 403, não 500', async () => {
    pool.query.mockRejectedValueOnce(erroPg('42703', 'column "role" does not exist'));

    const res = await request(app)
      .post('/v1/pontos')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`)
      .send(NOVO_PONTO);

    expect(res.status).toBe(403);
    expect(res.body.error).toBe('SEM_PERMISSAO');
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  it('admin cria o ponto com o mesmo corpo e a mesma resposta de antes', async () => {
    pool.query
      .mockResolvedValueOnce({ rows: [{ role: 'admin' }] })
      .mockResolvedValueOnce({ rows: [linhaPonto()] });

    const res = await request(app)
      .post('/v1/pontos')
      .set('Authorization', `Bearer ${gerarToken(ADMIN_ID)}`)
      .send(NOVO_PONTO);

    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ id: 'ponto-1', nome: 'Lago Azul', estado: 'SP', criadoPor: ADMIN_ID });
    expect(pool.query).toHaveBeenCalledTimes(2);
    const [sql, params] = pool.query.mock.calls[1];
    expect(sql).toContain('INSERT INTO pontos_de_pesca');
    expect(params[params.length - 1]).toBe(ADMIN_ID);
  });

  it('admin com corpo inválido continua recebendo 400', async () => {
    pool.query.mockResolvedValueOnce({ rows: [{ role: 'admin' }] });

    const res = await request(app)
      .post('/v1/pontos')
      .set('Authorization', `Bearer ${gerarToken(ADMIN_ID)}`)
      .send({ nome: 'L' });

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  describe('erro inesperado ao ler o papel', () => {
    let erroLog;

    beforeEach(() => {
      erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
    });

    afterEach(() => {
      erroLog.mockRestore();
    });

    it('responde 500 e registra só o código e a mensagem do erro', async () => {
      const token = gerarToken(USUARIO_ID);
      pool.query.mockRejectedValueOnce(
        erroPg('08006', 'conexão perdida', { detail: 'Key (id)=(segredo-do-detail) is weird.' })
      );

      const res = await request(app)
        .post('/v1/pontos')
        .set('Authorization', `Bearer ${token}`)
        .send({ ...NOVO_PONTO, nome: 'Nome-do-corpo-xyz' });

      expect(res.status).toBe(500);
      expect(res.body.error).toBe('INTERNAL_ERROR');
      expect(erroLog).toHaveBeenCalledWith('Falha ao verificar o papel do usuário:', '08006', 'conexão perdida');
      const logs = erroLog.mock.calls
        .flat()
        .map((arg) => (arg instanceof Error ? `${arg.message} ${arg.stack}` : util.inspect(arg, { depth: 5 })))
        .join('\n');
      expect(logs).not.toContain('segredo-do-detail');
      expect(logs).not.toContain('Nome-do-corpo-xyz');
      expect(logs).not.toContain(token);
    });
  });
});

describe('role no GET /v1/usuarios/me', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('devolve role admin para a conta admin', async () => {
    pool.query.mockResolvedValueOnce({ rows: [linhaUsuario({ role: 'admin' })] });

    const res = await request(app)
      .get('/v1/usuarios/me')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`);

    expect(res.status).toBe(200);
    expect(res.body.data.role).toBe('admin');
    expect(res.body.data.email).toBe('fulano@teste.com');
  });

  it('lê o role sem citar a coluna, então a consulta funciona sem a migration 012', async () => {
    pool.query.mockResolvedValueOnce({ rows: [linhaUsuario({ role: null })] });

    const res = await request(app)
      .get('/v1/usuarios/me')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`);

    expect(res.status).toBe(200);
    expect(res.body.data.role).toBe('usuario');
    expect(pool.query).toHaveBeenCalledTimes(1);
    const [sql] = pool.query.mock.calls[0];
    expect(sql).toContain("to_jsonb(u) ->> 'role' AS role");
    expect(sql).not.toMatch(/u\.role\b/);
  });

  it('não expõe senha_hash nem firebase_uid junto com o role', async () => {
    pool.query.mockResolvedValueOnce({
      rows: [linhaUsuario({ role: 'usuario', senha_hash: 'hash-secreto', firebase_uid: 'fb-123' })],
    });

    const res = await request(app)
      .get('/v1/usuarios/me')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`);

    expect(res.status).toBe(200);
    expect(res.body.data).not.toHaveProperty('senhaHash');
    expect(res.body.data).not.toHaveProperty('firebaseUid');
    expect(JSON.stringify(res.body)).not.toContain('hash-secreto');
    expect(JSON.stringify(res.body)).not.toContain('fb-123');
  });

  it('o perfil público não traz role nem lê o papel', async () => {
    pool.query.mockResolvedValueOnce({ rows: [linhaUsuario({ role: 'admin' })] });

    const res = await request(app).get(`/v1/usuarios/${USUARIO_ID}`);

    expect(res.status).toBe(200);
    expect(res.body.data).not.toHaveProperty('role');
    expect(res.body.data).not.toHaveProperty('email');
    expect(pool.query.mock.calls[0][0]).not.toContain('role');
  });
});
