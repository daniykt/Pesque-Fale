process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const util = require('util');
const request = require('supertest');
const pool = require('../src/config/database');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const USUARIO_ID = '7b3f2c1e-1111-4a2b-8c3d-000000000002';
const TOKEN_FCM = 'fcm-token-do-aparelho-abc123';

function erroPg(code, message = 'falha') {
  const err = new Error(message);
  err.code = code;
  err.detail = 'detalhe-secreto-do-pg';
  return err;
}

describe('dispositivos de push', () => {
  let token;
  let erroLog;

  beforeEach(() => {
    jest.clearAllMocks();
    pool.query.mockReset();
    token = gerarToken(USUARIO_ID);
    erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(() => {
    erroLog.mockRestore();
  });

  const textoDosLogs = () => erroLog.mock.calls.map((args) => util.format(...args)).join('\n');

  describe('PUT /v1/usuarios/me/dispositivos', () => {
    const registrar = (corpo) =>
      request(app).put('/v1/usuarios/me/dispositivos').set('Authorization', `Bearer ${token}`).send(corpo);

    it('exige login', async () => {
      const res = await request(app)
        .put('/v1/usuarios/me/dispositivos')
        .send({ token: TOKEN_FCM, plataforma: 'android' });

      expect(res.status).toBe(401);
      expect(pool.query).not.toHaveBeenCalled();
    });

    it('registra o aparelho com upsert pelo token e responde 204 sem corpo', async () => {
      pool.query.mockResolvedValueOnce({ rowCount: 1, rows: [] });

      const res = await registrar({ token: `  ${TOKEN_FCM}  `, plataforma: 'android' });

      expect(res.status).toBe(204);
      expect(res.text).toBe('');
      expect(pool.query).toHaveBeenCalledTimes(1);
      const [sql, params] = pool.query.mock.calls[0];
      expect(params).toEqual([USUARIO_ID, TOKEN_FCM, 'android']);
      const sqlLimpo = sql.replace(/\s+/g, ' ');
      expect(sqlLimpo).toContain('INSERT INTO dispositivos_push (usuario_id, token, plataforma) VALUES ($1, $2, $3)');
      expect(sqlLimpo).toContain('ON CONFLICT (token) DO UPDATE SET usuario_id = EXCLUDED.usuario_id');
      expect(sqlLimpo).toContain('atualizado_em = now()');
    });

    it.each([
      ['sem token', { plataforma: 'android' }],
      ['token vazio', { token: '', plataforma: 'android' }],
      ['token só com espaços', { token: '   ', plataforma: 'android' }],
      ['token que não é texto', { token: 123, plataforma: 'android' }],
      ['token longo demais', { token: 'a'.repeat(4097), plataforma: 'android' }],
    ])('recusa %s com 400', async (_, corpo) => {
      const res = await registrar(corpo);

      expect(res.status).toBe(400);
      expect(res.body.error).toBe('VALIDATION_ERROR');
      expect(res.body.details.map((d) => d.field)).toEqual(['token']);
      expect(pool.query).not.toHaveBeenCalled();
    });

    it('aceita token com exatamente 4096 caracteres', async () => {
      pool.query.mockResolvedValueOnce({ rowCount: 1, rows: [] });

      const res = await registrar({ token: 'a'.repeat(4096), plataforma: 'android' });

      expect(res.status).toBe(204);
    });

    it.each([
      ['sem plataforma', { token: TOKEN_FCM }],
      ['plataforma ios', { token: TOKEN_FCM, plataforma: 'ios' }],
      ['plataforma web', { token: TOKEN_FCM, plataforma: 'web' }],
      ['plataforma em maiúsculas', { token: TOKEN_FCM, plataforma: 'ANDROID' }],
    ])('recusa %s com 400', async (_, corpo) => {
      const res = await registrar(corpo);

      expect(res.status).toBe(400);
      expect(res.body.details.map((d) => d.field)).toEqual(['plataforma']);
      expect(pool.query).not.toHaveBeenCalled();
    });

    it('sem corpo, aponta os dois campos', async () => {
      const res = await registrar(undefined);

      expect(res.status).toBe(400);
      expect(res.body.details.map((d) => d.field)).toEqual(['token', 'plataforma']);
    });

    it('sem a migration 013, responde 503 PUSH_INDISPONIVEL sem logar erro', async () => {
      pool.query.mockRejectedValueOnce(erroPg('42P01', 'relation "dispositivos_push" does not exist'));

      const res = await registrar({ token: TOKEN_FCM, plataforma: 'android' });

      expect(res.status).toBe(503);
      expect(res.body).toEqual({
        error: 'PUSH_INDISPONIVEL',
        message: 'As notificações no celular ainda não estão disponíveis.',
      });
      expect(erroLog).not.toHaveBeenCalled();
    });

    it('erro inesperado responde 500 e o log não mostra o token nem o detalhe do banco', async () => {
      pool.query.mockRejectedValueOnce(erroPg('XX000', 'falha no banco'));

      const res = await registrar({ token: TOKEN_FCM, plataforma: 'android' });

      expect(res.status).toBe(500);
      expect(res.body.error).toBe('INTERNAL_ERROR');
      const logs = textoDosLogs();
      expect(logs).toContain('XX000');
      expect(logs).not.toContain(TOKEN_FCM);
      expect(logs).not.toContain('detalhe-secreto-do-pg');
      expect(logs).not.toContain(token);
    });
  });

  describe('DELETE /v1/usuarios/me/dispositivos', () => {
    const remover = (corpo) =>
      request(app).delete('/v1/usuarios/me/dispositivos').set('Authorization', `Bearer ${token}`).send(corpo);

    it('exige login', async () => {
      const res = await request(app).delete('/v1/usuarios/me/dispositivos').send({ token: TOKEN_FCM });

      expect(res.status).toBe(401);
      expect(pool.query).not.toHaveBeenCalled();
    });

    it('apaga só se o token for da própria conta e responde 204', async () => {
      pool.query.mockResolvedValueOnce({ rowCount: 1, rows: [] });

      const res = await remover({ token: ` ${TOKEN_FCM} ` });

      expect(res.status).toBe(204);
      expect(res.text).toBe('');
      const [sql, params] = pool.query.mock.calls[0];
      expect(sql.replace(/\s+/g, ' ')).toBe(
        'DELETE FROM dispositivos_push WHERE token = $1 AND usuario_id = $2'
      );
      expect(params).toEqual([TOKEN_FCM, USUARIO_ID]);
    });

    it('token de outra conta ou inexistente também responde 204, sem revelar nada', async () => {
      pool.query.mockResolvedValueOnce({ rowCount: 0, rows: [] });

      const res = await remover({ token: TOKEN_FCM });

      expect(res.status).toBe(204);
    });

    it.each([
      ['sem token', {}],
      ['token vazio', { token: '  ' }],
      ['token que não é texto', { token: ['x'] }],
      ['token longo demais', { token: 'a'.repeat(4097) }],
    ])('recusa %s com 400', async (_, corpo) => {
      const res = await remover(corpo);

      expect(res.status).toBe(400);
      expect(res.body.details.map((d) => d.field)).toEqual(['token']);
      expect(pool.query).not.toHaveBeenCalled();
    });

    it('sem a migration 013, responde 204 (não há nada para remover)', async () => {
      pool.query.mockRejectedValueOnce(erroPg('42P01'));

      const res = await remover({ token: TOKEN_FCM });

      expect(res.status).toBe(204);
      expect(erroLog).not.toHaveBeenCalled();
    });

    it('erro inesperado responde 500 e o log não mostra o token nem o detalhe do banco', async () => {
      pool.query.mockRejectedValueOnce(erroPg('XX000', 'falha no banco'));

      const res = await remover({ token: TOKEN_FCM });

      expect(res.status).toBe(500);
      const logs = textoDosLogs();
      expect(logs).not.toContain(TOKEN_FCM);
      expect(logs).not.toContain('detalhe-secreto-do-pg');
    });
  });

  it('as rotas novas não são capturadas por /usuarios/:id', async () => {
    pool.query.mockResolvedValueOnce({ rowCount: 1, rows: [] });

    const res = await request(app)
      .put('/v1/usuarios/me/dispositivos')
      .set('Authorization', `Bearer ${token}`)
      .send({ token: TOKEN_FCM, plataforma: 'android' });

    expect(res.status).toBe(204);
    expect(pool.query.mock.calls[0][0]).toContain('dispositivos_push');
  });
});
