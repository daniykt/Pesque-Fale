process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';
process.env.CLOUDINARY_CLOUD_NAME = 'nuvem-teste';
process.env.CLOUDINARY_API_KEY = 'chave-publica-teste';
process.env.CLOUDINARY_API_SECRET = 'segredo-super-secreto-teste';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const request = require('supertest');
const pool = require('../src/config/database');
const cloudinary = require('../src/config/cloudinary');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const USUARIO = '11111111-1111-4111-8111-111111111111';
const token = gerarToken(USUARIO);
const MB = 1024 * 1024;
const ROTA = '/v1/publicacoes/videos/assinatura';

const assinar = (body) =>
  request(app).post(ROTA).set('Authorization', `Bearer ${token}`).send(body);

const reserva = (doUsuario, doMes, reservado) => ({
  rows: [{ do_usuario: doUsuario, do_mes: doMes, reservado }],
});

describe('POST /v1/publicacoes/videos/assinatura', () => {
  let erroLog;

  beforeEach(() => {
    pool.query.mockReset();
    delete process.env.VIDEOS_POR_MES;
    erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(() => {
    erroLog.mockRestore();
  });

  it('exige login', async () => {
    const res = await request(app).post(ROTA).send({ tamanho: MB });
    expect(res.status).toBe(401);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it.each([
    ['sem tamanho', {}],
    ['tamanho em texto', { tamanho: '1000' }],
    ['tamanho zero', { tamanho: 0 }],
    ['tamanho negativo', { tamanho: -5 }],
    ['tamanho quebrado', { tamanho: 10.5 }],
  ])('recusa %s com 400 sem reservar', async (_nome, body) => {
    const res = await assinar(body);
    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
    expect(res.body.details).toEqual([
      { field: 'tamanho', message: 'Informe o tamanho do vídeo em bytes.' },
    ]);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('recusa vídeo acima de 100 MB com 413 sem reservar', async () => {
    const res = await assinar({ tamanho: 100 * MB + 1 });
    expect(res.status).toBe(413);
    expect(res.body).toEqual({
      error: 'VIDEO_MUITO_GRANDE',
      message: 'O vídeo deve ter no máximo 100 MB.',
    });
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('até 40 MB assina com a transformação de entrada para 720p em mp4', async () => {
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1));
    const res = await assinar({ tamanho: 40 * MB });

    expect(res.status).toBe(201);
    const { data } = res.body;
    expect(data.uploadUrl).toBe('https://api.cloudinary.com/v1_1/nuvem-teste/video/upload');
    expect(data.reduzidoNoUpload).toBe(true);
    expect(data.duracaoMaxima).toBe(30);
    expect(data.tamanhoMaximo).toBe(100 * MB);
    expect(data.campos).toEqual({
      allowed_formats: 'mp4,mov,webm',
      overwrite: 'false',
      public_id: data.publicId,
      timestamp: expect.stringMatching(/^\d+$/),
      transformation: 'c_limit,w_1280,h_1280,q_auto',
      format: 'mp4',
      api_key: 'chave-publica-teste',
      signature: expect.any(String),
    });
  });

  it('acima de 40 MB assina sem transformação de entrada', async () => {
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1));
    const res = await assinar({ tamanho: 40 * MB + 1 });

    expect(res.status).toBe(201);
    expect(res.body.data.reduzidoNoUpload).toBe(false);
    expect(res.body.data.campos).not.toHaveProperty('transformation');
    expect(res.body.data.campos).not.toHaveProperty('format');
    expect(res.body.data.campos.allowed_formats).toBe('mp4,mov,webm');
  });

  it.each([
    ['até 40 MB', 5 * MB],
    ['acima de 40 MB', 80 * MB],
  ])('a assinatura (%s) confere com o segredo e cobre todos os campos enviados', async (_nome, tamanho) => {
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1));
    const res = await assinar({ tamanho });

    const { signature, api_key: _apiKey, ...assinados } = res.body.data.campos;
    expect(signature).toBe(
      cloudinary.utils.api_sign_request(assinados, 'segredo-super-secreto-teste')
    );
    const outra = { ...assinados, public_id: `videos/${USUARIO}/outro` };
    expect(signature).not.toBe(cloudinary.utils.api_sign_request(outra, 'segredo-super-secreto-teste'));
  });

  it('gera um public_id único na pasta de vídeos do usuário logado e o reserva', async () => {
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1)).mockResolvedValueOnce(reserva(1, 1, 1));
    const a = await assinar({ tamanho: MB });
    const b = await assinar({ tamanho: MB });

    const padrao = new RegExp(`^videos/${USUARIO}/[0-9a-f-]{36}$`);
    expect(a.body.data.publicId).toMatch(padrao);
    expect(b.body.data.publicId).toMatch(padrao);
    expect(a.body.data.publicId).not.toBe(b.body.data.publicId);

    const [sql, params] = pool.query.mock.calls[0];
    expect(sql).toMatch(/INSERT INTO uploads_video \(usuario_id, public_id\)/);
    expect(sql).toMatch(/interval '24 hours'/);
    expect(sql).toMatch(/interval '30 days'/);
    expect(params).toEqual([USUARIO, a.body.data.publicId, 3, 50]);
  });

  it('a assinatura expira 1 hora depois do timestamp assinado', async () => {
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1));
    const res = await assinar({ tamanho: MB });
    const timestamp = Number(res.body.data.campos.timestamp);
    expect(Math.abs(timestamp - Date.now() / 1000)).toBeLessThan(5);
    expect(new Date(res.body.data.expiraEm).getTime()).toBe((timestamp + 3600) * 1000);
  });

  it('nunca devolve o api_secret', async () => {
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1));
    const res = await assinar({ tamanho: MB });
    expect(JSON.stringify(res.body)).not.toContain('segredo-super-secreto-teste');
    expect(JSON.stringify(res.body)).not.toMatch(/api_secret|apiSecret/);
  });

  it('com 3 vídeos nas últimas 24 horas responde 409 LIMITE_VIDEOS_DIARIO', async () => {
    pool.query.mockResolvedValueOnce(reserva(3, 10, 0));
    const res = await assinar({ tamanho: MB });
    expect(res.status).toBe(409);
    expect(res.body).toEqual({
      error: 'LIMITE_VIDEOS_DIARIO',
      message: 'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
    });
  });

  it('com o teto do mês atingido responde 409 LIMITE_VIDEOS_MENSAL, mesmo se a pessoa também atingiu o diário', async () => {
    pool.query.mockResolvedValueOnce(reserva(3, 50, 0));
    const res = await assinar({ tamanho: MB });
    expect(res.status).toBe(409);
    expect(res.body).toEqual({
      error: 'LIMITE_VIDEOS_MENSAL',
      message: 'Os vídeos estão temporariamente indisponíveis. Tente de novo mais tarde.',
    });
  });

  it('usa o VIDEOS_POR_MES do ambiente como teto', async () => {
    process.env.VIDEOS_POR_MES = '10';
    pool.query.mockResolvedValueOnce(reserva(0, 10, 0));
    const res = await assinar({ tamanho: MB });
    expect(pool.query.mock.calls[0][1][3]).toBe(10);
    expect(res.body.error).toBe('LIMITE_VIDEOS_MENSAL');
  });

  it('VIDEOS_POR_MES=0 desliga o envio de vídeos', async () => {
    process.env.VIDEOS_POR_MES = '0';
    pool.query.mockResolvedValueOnce(reserva(0, 0, 0));
    const res = await assinar({ tamanho: MB });
    expect(pool.query.mock.calls[0][1][3]).toBe(0);
    expect(res.status).toBe(409);
    expect(res.body.error).toBe('LIMITE_VIDEOS_MENSAL');
  });

  it.each(['', 'abc', '-3', '12.5'])('VIDEOS_POR_MES inválido (%p) usa o padrão 50', async (valor) => {
    process.env.VIDEOS_POR_MES = valor;
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1));
    await assinar({ tamanho: MB });
    expect(pool.query.mock.calls[0][1][3]).toBe(50);
  });

  it('sem a migration 014 responde 503 VIDEOS_INDISPONIVEIS', async () => {
    pool.query.mockRejectedValueOnce(Object.assign(new Error('relation "uploads_video" does not exist'), { code: '42P01' }));
    const res = await assinar({ tamanho: MB });
    expect(res.status).toBe(503);
    expect(res.body).toEqual({
      error: 'VIDEOS_INDISPONIVEIS',
      message: 'Os vídeos ainda não estão disponíveis.',
    });
  });

  it('sem o Cloudinary configurado responde 503 sem reservar', async () => {
    const config = jest.spyOn(cloudinary, 'config').mockReturnValueOnce({ cloud_name: 'nuvem-teste' });
    const res = await assinar({ tamanho: MB });
    config.mockRestore();
    expect(res.status).toBe(503);
    expect(res.body.error).toBe('VIDEOS_INDISPONIVEIS');
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('erro inesperado do banco: 500 e o log tem só código e mensagem', async () => {
    pool.query.mockRejectedValueOnce(
      Object.assign(new Error('falha'), { code: 'XX000', detail: 'Key (public_id)=(videos/x) já existe' })
    );
    const res = await assinar({ tamanho: MB });
    expect(res.status).toBe(500);
    expect(res.body.error).toBe('INTERNAL_ERROR');
    expect(erroLog).toHaveBeenCalledWith('Falha ao reservar o upload de vídeo:', 'XX000', 'falha');
    const logado = JSON.stringify(erroLog.mock.calls);
    expect(logado).not.toContain('Key (public_id)');
    expect(logado).not.toContain('segredo-super-secreto-teste');
    expect(logado).not.toContain(token);
  });

  it('não é capturada pelas rotas de publicação nem existe sob /v1/usuarios', async () => {
    pool.query.mockResolvedValueOnce(reserva(0, 0, 1));
    const res = await assinar({ tamanho: MB });
    expect(res.status).toBe(201);

    const usuarios = await request(app)
      .post('/v1/usuarios/videos/assinatura')
      .set('Authorization', `Bearer ${token}`)
      .send({ tamanho: MB });
    expect(usuarios.status).toBe(404);
  });
});
