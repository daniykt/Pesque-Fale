process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));
jest.mock('../src/config/socket-emitter', () => ({
  init: jest.fn(),
  emitToUser: jest.fn(),
  emitToFeed: jest.fn(),
}));
jest.mock('../src/config/cloudinary', () => ({
  config: jest.fn(() => ({ cloud_name: 'nuvem-teste' })),
  api: { resource: jest.fn() },
  uploader: { destroy: jest.fn() },
}));

const request = require('supertest');
const pool = require('../src/config/database');
const cloudinary = require('../src/config/cloudinary');
const { emitToFeed } = require('../src/config/socket-emitter');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const AUTOR = '11111111-1111-4111-8111-111111111111';
const OUTRO = '22222222-2222-4222-8222-222222222222';
const ARQUIVO = '0b8f7a6e-5d4c-4b3a-9e8f-7a6b5c4d3e2f';
const PUBLIC_ID = `videos/${AUTOR}/${ARQUIVO}`;
const BASE = 'https://res.cloudinary.com/nuvem-teste/video/upload/';
const VIDEO_URL = `${BASE}v1765000000/${PUBLIC_ID}.mp4`;
const MB = 1024 * 1024;
const token = gerarToken(AUTOR);

const recurso = (extra = {}) => ({
  public_id: PUBLIC_ID,
  resource_type: 'video',
  format: 'mp4',
  version: 1765000000,
  width: 720,
  height: 1280,
  bytes: 6 * MB,
  duration: 12.43,
  ...extra,
});

const linhaCriada = (params) => ({
  id: 'pub-v1',
  autor_id: AUTOR,
  ponto_id: params[1],
  descricao: params[2],
  imagem_url: params[3],
  local_texto: params[4],
  avaliacao_nota: params[5],
  tags: params[6],
  video_url: params[7],
  video_public_id: params[8],
  video_duracao: String(params[9]),
  video_largura: params[10],
  video_altura: params[11],
  curtidas_count: 0,
  comentarios_count: 0,
  criado_em: '2026-12-11T12:00:00.000Z',
  atualizado_em: '2026-12-11T12:00:00.000Z',
  autor_nome: 'Ana Pescadora',
  autor_username: 'ana_pesca',
  autor_foto: null,
});

function bancoComReserva() {
  pool.query.mockImplementation(async (sql, params) => {
    if (sql.includes('FROM uploads_video')) return { rows: [{ '?column?': 1 }] };
    if (sql.includes('INSERT INTO publicacoes')) return { rows: [linhaCriada(params)] };
    if (sql.includes('usuario_seguidores')) return { rows: [] };
    throw new Error(`query inesperada: ${sql}`);
  });
}

const publicar = (body) =>
  request(app).post('/v1/publicacoes').set('Authorization', `Bearer ${token}`).send(body);

const sqlDoInsert = () => pool.query.mock.calls.find(([sql]) => sql.includes('INSERT INTO publicacoes'));

describe('POST /v1/publicacoes com videoUrl', () => {
  let erroLog;

  beforeEach(() => {
    pool.query.mockReset();
    cloudinary.config.mockReset().mockReturnValue({ cloud_name: 'nuvem-teste' });
    cloudinary.api.resource.mockReset();
    cloudinary.uploader.destroy.mockReset().mockResolvedValue({ result: 'ok' });
    emitToFeed.mockReset();
    erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(() => {
    erroLog.mockRestore();
  });

  it('vídeo de até 40 MB já reduzido: grava o mp4 direto, a capa e os dados do vídeo', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso());

    const res = await publicar({ videoUrl: VIDEO_URL, descricao: 'Tucunaré no rio', tags: ['tucunaré'] });

    expect(res.status).toBe(201);
    expect(cloudinary.api.resource).toHaveBeenCalledWith(PUBLIC_ID, { resource_type: 'video', media_metadata: true });
    expect(res.body.data).toMatchObject({
      id: 'pub-v1',
      autorId: AUTOR,
      descricao: 'Tucunaré no rio',
      imagemUrl: `${BASE}so_0/v1765000000/${PUBLIC_ID}.jpg`,
      videoUrl: `${BASE}v1765000000/${PUBLIC_ID}.mp4`,
      videoDuracao: 12.4,
      videoLargura: 720,
      videoAltura: 1280,
      tags: ['tucunaré'],
    });
    expect(res.body.data).not.toHaveProperty('videoPublicId');
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
    expect(emitToFeed).toHaveBeenCalledWith('publicacao_criada', expect.objectContaining({ publicacaoId: 'pub-v1' }));
  });

  it('grava com o autor do token e os parâmetros na ordem das colunas', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso());

    await publicar({ videoUrl: VIDEO_URL, pontoId: 'ponto-1', localTexto: 'Rio Mogi', avaliacaoNota: 4 });

    const reserva = pool.query.mock.calls.find(([sql]) => sql.includes('FROM uploads_video'));
    expect(reserva[1]).toEqual([PUBLIC_ID, AUTOR]);
    const [sql, params] = sqlDoInsert();
    expect(sql).toMatch(/video_url, video_public_id, video_duracao, video_largura, video_altura/);
    expect(params).toEqual([
      AUTOR, 'ponto-1', null, `${BASE}so_0/v1765000000/${PUBLIC_ID}.jpg`, 'Rio Mogi', 4, [],
      `${BASE}v1765000000/${PUBLIC_ID}.mp4`, PUBLIC_ID, 12.4, 720, 1280,
    ]);
  });

  it.each([
    ['original acima de 40 MB', { bytes: 60 * MB, width: 1080, height: 1920 }, 720, 1280],
    ['mov guardado sem conversão', { format: 'mov', bytes: 10 * MB, width: 1080, height: 1920 }, 720, 1280],
    ['mp4 pequeno com lado maior acima de 1280', { bytes: 30 * MB, width: 1920, height: 1080 }, 1280, 720],
  ])('%s: entrega com c_limit,w_1280,h_1280,q_auto,f_mp4 e dimensões reduzidas', async (_nome, extra, largura, altura) => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso(extra));

    const res = await publicar({ videoUrl: VIDEO_URL });

    expect(res.status).toBe(201);
    expect(res.body.data.videoUrl).toBe(
      `${BASE}c_limit,w_1280,h_1280,q_auto,f_mp4/v1765000000/${PUBLIC_ID}.mp4`
    );
    expect(res.body.data.videoLargura).toBe(largura);
    expect(res.body.data.videoAltura).toBe(altura);
  });

  it('aceita o secure_url sem a versão e em mov ou webm', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValue(recurso());
    for (const url of [`${BASE}${PUBLIC_ID}.mp4`, `${BASE}v1/${PUBLIC_ID}.mov`, `${BASE}v1/${PUBLIC_ID}.webm`]) {
      const res = await publicar({ videoUrl: url });
      expect(res.status).toBe(201);
    }
  });

  it.each([
    ['outro cloud', `https://res.cloudinary.com/outra-nuvem/video/upload/v1/${PUBLIC_ID}.mp4`],
    ['imagem em vez de vídeo', `https://res.cloudinary.com/nuvem-teste/image/upload/v1/${PUBLIC_ID}.mp4`],
    ['http sem s', `http://res.cloudinary.com/nuvem-teste/video/upload/v1/${PUBLIC_ID}.mp4`],
    ['outro domínio', `https://exemplo.com/nuvem-teste/video/upload/v1/${PUBLIC_ID}.mp4`],
    ['com transformação', `${BASE}c_scale,w_10/v1/${PUBLIC_ID}.mp4`],
    ['fora da pasta de vídeos', `${BASE}v1/publicacoes/${AUTOR}/${ARQUIVO}.mp4`],
    ['formato não aceito', `${BASE}v1/${PUBLIC_ID}.avi`],
    ['sem extensão', `${BASE}v1/${PUBLIC_ID}`],
    ['com sufixo extra', `${BASE}v1/${PUBLIC_ID}.mp4?x=1`],
    ['número em vez de texto', 123],
  ])('recusa videoUrl %s com 400, sem consultar banco nem Cloudinary', async (_nome, videoUrl) => {
    const res = await publicar({ videoUrl });
    expect(res.status).toBe(400);
    expect(res.body).toEqual({
      error: 'VALIDATION_ERROR',
      message: 'Dados inválidos.',
      details: [{ field: 'videoUrl', message: 'Envie o endereço do vídeo devolvido pelo Cloudinary.' }],
    });
    expect(pool.query).not.toHaveBeenCalled();
    expect(cloudinary.api.resource).not.toHaveBeenCalled();
  });

  it('recusa foto e vídeo juntos com 400', async () => {
    const res = await publicar({ videoUrl: VIDEO_URL, imagemUrl: 'https://res.cloudinary.com/nuvem-teste/image/upload/x.jpg' });
    expect(res.status).toBe(400);
    expect(res.body.details).toEqual([{ field: 'videoUrl', message: 'Envie uma foto ou um vídeo, não os dois.' }]);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('vídeo na pasta de outra pessoa: 403 sem consultar banco nem Cloudinary', async () => {
    const res = await publicar({ videoUrl: `${BASE}v1/videos/${OUTRO}/${ARQUIVO}.mp4` });
    expect(res.status).toBe(403);
    expect(res.body).toEqual({ error: 'FORBIDDEN', message: 'Este vídeo pertence a outra pessoa.' });
    expect(pool.query).not.toHaveBeenCalled();
    expect(cloudinary.api.resource).not.toHaveBeenCalled();
  });

  it('public_id sem reserva da pessoa: 422 VIDEO_INVALIDO sem consultar o Cloudinary', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(422);
    expect(res.body).toEqual({ error: 'VIDEO_INVALIDO', message: 'Vídeo não encontrado. Envie o vídeo de novo.' });
    expect(cloudinary.api.resource).not.toHaveBeenCalled();
  });

  it('upload não concluído (404 no Cloudinary): 422 sem apagar nada', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockRejectedValueOnce({ error: { message: 'Resource not found', http_code: 404 } });
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(422);
    expect(res.body).toEqual({ error: 'VIDEO_INVALIDO', message: 'O envio do vídeo não terminou. Envie o vídeo de novo.' });
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
    expect(sqlDoInsert()).toBeUndefined();
  });

  it('Cloudinary fora do ar: 503 VIDEO_NAO_CONFERIDO, sem apagar e log só com código e mensagem', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockRejectedValueOnce({
      error: { message: 'Rate Limit Exceeded', http_code: 420 },
      request_options: { auth: 'segredo-que-nao-pode-vazar' },
    });
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(503);
    expect(res.body.error).toBe('VIDEO_NAO_CONFERIDO');
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
    expect(erroLog).toHaveBeenCalledWith('Falha ao conferir o vídeo no Cloudinary:', 420, 'Rate Limit Exceeded');
    expect(JSON.stringify(erroLog.mock.calls)).not.toContain('segredo-que-nao-pode-vazar');
  });

  it('resposta sem duração: 503 sem apagar o vídeo', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso({ duration: undefined }));
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(503);
    expect(res.body.error).toBe('VIDEO_NAO_CONFERIDO');
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
  });

  it('lê a duração de video_metadata.format.duration quando não vem no topo', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(
      recurso({ duration: undefined, video_metadata: { format: { duration: '29.96' } } })
    );
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(201);
    expect(res.body.data.videoDuracao).toBe(30);
  });

  it.each([
    ['30,5 s', 30.5],
    ['30,54 s (arredonda para 30,5)', 30.54],
  ])('aceita vídeo de %s', async (_nome, duration) => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso({ duration }));
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(201);
    expect(res.body.data.videoDuracao).toBe(30.5);
  });

  it('vídeo de 30,6 s: apaga no Cloudinary e responde 422 VIDEO_MUITO_LONGO', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso({ duration: 30.6 }));
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(422);
    expect(res.body).toEqual({ error: 'VIDEO_MUITO_LONGO', message: 'O vídeo deve ter no máximo 30 segundos.' });
    expect(cloudinary.uploader.destroy).toHaveBeenCalledWith(PUBLIC_ID, { resource_type: 'video', invalidate: true });
    expect(sqlDoInsert()).toBeUndefined();
  });

  it('vídeo acima de 100 MB: apaga e responde 422 VIDEO_MUITO_GRANDE', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso({ bytes: 100 * MB + 1 }));
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(422);
    expect(res.body).toEqual({ error: 'VIDEO_MUITO_GRANDE', message: 'O vídeo deve ter no máximo 100 MB.' });
    expect(cloudinary.uploader.destroy).toHaveBeenCalledWith(PUBLIC_ID, { resource_type: 'video', invalidate: true });
  });

  it.each([
    ['áudio sem imagem', { width: undefined, height: undefined }],
    ['formato fora da lista', { format: 'mp3' }],
    ['tipo diferente de vídeo', { resource_type: 'image' }],
  ])('%s: apaga e responde 422 VIDEO_INVALIDO', async (_nome, extra) => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso(extra));
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(422);
    expect(res.body).toEqual({ error: 'VIDEO_INVALIDO', message: 'O arquivo enviado não é um vídeo válido.' });
    expect(cloudinary.uploader.destroy).toHaveBeenCalledWith(PUBLIC_ID, { resource_type: 'video', invalidate: true });
    expect(sqlDoInsert()).toBeUndefined();
  });

  it('se apagar no Cloudinary falhar, ainda responde 422 e só registra código e mensagem', async () => {
    bancoComReserva();
    cloudinary.api.resource.mockResolvedValueOnce(recurso({ duration: 45 }));
    cloudinary.uploader.destroy.mockRejectedValueOnce({ error: { message: 'falhou', http_code: 500 } });
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(422);
    expect(erroLog).toHaveBeenCalledWith('Falha ao apagar o vídeo no Cloudinary:', 500, 'falhou');
  });

  it('mesmo vídeo publicado duas vezes: 409 VIDEO_JA_PUBLICADO', async () => {
    pool.query.mockImplementation(async (sql) => {
      if (sql.includes('FROM uploads_video')) return { rows: [{}] };
      throw Object.assign(new Error('duplicate key'), { code: '23505' });
    });
    cloudinary.api.resource.mockResolvedValueOnce(recurso());
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(409);
    expect(res.body).toEqual({ error: 'VIDEO_JA_PUBLICADO', message: 'Este vídeo já foi publicado.' });
  });

  it('sem a migration 014: 503 VIDEOS_INDISPONIVEIS sem consultar o Cloudinary', async () => {
    pool.query.mockRejectedValueOnce(Object.assign(new Error('relation does not exist'), { code: '42P01' }));
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(503);
    expect(res.body).toEqual({ error: 'VIDEOS_INDISPONIVEIS', message: 'Os vídeos ainda não estão disponíveis.' });
    expect(cloudinary.api.resource).not.toHaveBeenCalled();
  });

  it('sem o Cloudinary configurado: 503 VIDEOS_INDISPONIVEIS', async () => {
    cloudinary.config.mockReturnValue({});
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(503);
    expect(res.body.error).toBe('VIDEOS_INDISPONIVEIS');
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('erro inesperado ao gravar: 500 e o log não traz o detail do Postgres', async () => {
    pool.query.mockImplementation(async (sql) => {
      if (sql.includes('FROM uploads_video')) return { rows: [{}] };
      throw Object.assign(new Error('falha'), { code: 'XX000', detail: 'Key (autor_id)=(x) segredo' });
    });
    cloudinary.api.resource.mockResolvedValueOnce(recurso());
    const res = await publicar({ videoUrl: VIDEO_URL });
    expect(res.status).toBe(500);
    expect(erroLog).toHaveBeenCalledWith('Falha ao gravar a publicação de vídeo:', 'XX000', 'falha');
    expect(JSON.stringify(erroLog.mock.calls)).not.toContain('Key (autor_id)');
  });

  it('publicação de foto continua igual: não consulta uploads_video nem o Cloudinary', async () => {
    pool.query.mockImplementation(async (sql, params) => {
      if (sql.includes('INSERT INTO publicacoes')) {
        return { rows: [{ ...linhaCriada([...params, null, null, null, null, null]), video_duracao: null }] };
      }
      return { rows: [] };
    });
    const res = await publicar({ imagemUrl: 'https://res.cloudinary.com/nuvem-teste/image/upload/x.jpg', videoUrl: null });
    expect(res.status).toBe(201);
    const [sql, params] = sqlDoInsert();
    expect(sql).not.toMatch(/video_/);
    expect(params).toHaveLength(7);
    expect(res.body.data).toMatchObject({ videoUrl: null, videoDuracao: null, videoLargura: null, videoAltura: null });
    expect(cloudinary.api.resource).not.toHaveBeenCalled();
  });
});
