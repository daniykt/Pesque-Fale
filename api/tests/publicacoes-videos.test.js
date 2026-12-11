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
const PUBLIC_ID = `videos/${AUTOR}/0b8f7a6e-5d4c-4b3a-9e8f-7a6b5c4d3e2f`;
const token = gerarToken(AUTOR);

const linhaVideo = {
  id: 'pub-v1',
  autor_id: AUTOR,
  ponto_id: null,
  descricao: 'Tucunaré',
  imagem_url: `https://res.cloudinary.com/nuvem-teste/video/upload/so_0/v1/${PUBLIC_ID}.jpg`,
  local_texto: null,
  avaliacao_nota: null,
  tags: [],
  curtidas_count: 2,
  comentarios_count: 1,
  criado_em: '2026-12-11T12:00:00.000Z',
  atualizado_em: '2026-12-11T12:00:00.000Z',
  video_url: `https://res.cloudinary.com/nuvem-teste/video/upload/v1/${PUBLIC_ID}.mp4`,
  video_duracao: '12.4',
  video_largura: '720',
  video_altura: '1280',
  autor_nome: 'Ana',
  autor_username: 'ana',
  autor_foto: null,
  ja_curtiu: false,
};

const linhaFoto = {
  ...linhaVideo,
  id: 'pub-f1',
  imagem_url: 'https://res.cloudinary.com/nuvem-teste/image/upload/foto.jpg',
  video_url: null,
  video_duracao: null,
  video_largura: null,
  video_altura: null,
};

function bancoListagem(linhas, total = linhas.length) {
  pool.query.mockImplementation(async (sql) => {
    if (sql.includes('COUNT(*)')) return { rows: [{ count: String(total) }] };
    if (sql.includes('SELECT id FROM usuarios')) return { rows: [{ id: AUTOR }] };
    return { rows: linhas };
  });
}

const sqlDa = (trecho) => pool.query.mock.calls.find(([sql]) => sql.includes(trecho));

describe('publicações de vídeo nas listagens', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('GET /publicacoes?tipo=video filtra por p.video_url na lista e no total', async () => {
    bancoListagem([linhaVideo], 7);
    const res = await request(app).get('/v1/publicacoes?tipo=video&pagina=2&porPagina=5');

    expect(res.status).toBe(200);
    const [sqlLista, paramsLista] = pool.query.mock.calls.find(([sql]) => sql.includes('LIMIT'));
    const [sqlTotal] = sqlDa('COUNT(*)');
    expect(sqlLista).toMatch(/WHERE p\.video_url IS NOT NULL\s+ORDER BY p\.criado_em DESC/);
    expect(sqlTotal).toMatch(/WHERE p\.video_url IS NOT NULL/);
    expect(paramsLista).toEqual([5, 5]);
    expect(res.body.meta).toEqual({ total: 7, pagina: 2, porPagina: 5 });
  });

  it('tipo=video combina com seguindo', async () => {
    bancoListagem([linhaVideo]);
    const res = await request(app)
      .get('/v1/publicacoes?tipo=video&seguindo=true')
      .set('Authorization', `Bearer ${token}`);

    expect(res.status).toBe(200);
    const [sqlTotal, paramsTotal] = sqlDa('COUNT(*)');
    expect(sqlTotal).toMatch(/WHERE p\.autor_id IN \(SELECT seguido_id FROM usuario_seguidores WHERE seguidor_id = \$1\) AND p\.video_url IS NOT NULL/);
    expect(paramsTotal).toEqual([AUTOR]);
  });

  it('o feed sem tipo não filtra por vídeo e traz foto e vídeo juntos', async () => {
    bancoListagem([linhaVideo, linhaFoto]);
    const res = await request(app).get('/v1/publicacoes');

    expect(res.status).toBe(200);
    expect(sqlDa('COUNT(*)')[0]).not.toMatch(/video_url/);
    expect(res.body.data.map((p) => p.videoUrl)).toEqual([linhaVideo.video_url, null]);
  });

  it.each(['foto', 'VIDEO', 'videos', ''])('tipo=%p responde 400 sem consultar o banco', async (tipo) => {
    const res = await request(app).get(`/v1/publicacoes?tipo=${tipo}`);
    expect(res.status).toBe(400);
    expect(res.body).toEqual({
      error: 'VALIDATION_ERROR',
      message: 'Dados inválidos.',
      details: [{ field: 'tipo', message: 'Use tipo=video ou não envie o filtro.' }],
    });
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('tipo=video sem a migration 014 responde 503 VIDEOS_INDISPONIVEIS', async () => {
    pool.query.mockRejectedValue(Object.assign(new Error('column p.video_url does not exist'), { code: '42703' }));
    const res = await request(app).get('/v1/publicacoes?tipo=video');
    expect(res.status).toBe(503);
    expect(res.body).toEqual({ error: 'VIDEOS_INDISPONIVEIS', message: 'Os vídeos ainda não estão disponíveis.' });
  });

  it('o feed sem tipo com erro 42703 segue o tratamento de sempre (500)', async () => {
    const erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
    pool.query.mockRejectedValue(Object.assign(new Error('outra coluna'), { code: '42703' }));
    const res = await request(app).get('/v1/publicacoes');
    erroLog.mockRestore();
    expect(res.status).toBe(500);
  });

  it.each([
    ['o feed', '/v1/publicacoes'],
    ['o perfil', `/v1/usuarios/${AUTOR}/publicacoes`],
    ['o detalhe', '/v1/publicacoes/pub-v1'],
  ])('%s lê as colunas de vídeo com to_jsonb, sem citar p.video_url', async (_nome, rota) => {
    bancoListagem([linhaVideo]);
    const res = await request(app).get(rota);

    expect(res.status).toBe(200);
    const [sql] = pool.query.mock.calls.find(([s]) => s.includes('JOIN usuarios u'));
    for (const coluna of ['video_url', 'video_duracao', 'video_largura', 'video_altura']) {
      expect(sql).toContain(`to_jsonb(p) ->> '${coluna}' AS ${coluna}`);
    }
    expect(sql).not.toMatch(/p\.video_/);
    expect(sql).not.toMatch(/video_public_id/);
  });

  it('converte as colunas lidas como texto em números e não devolve o public_id', async () => {
    bancoListagem([linhaVideo]);
    const res = await request(app).get('/v1/publicacoes/pub-v1');

    expect(res.body.data).toMatchObject({
      imagemUrl: linhaVideo.imagem_url,
      videoUrl: linhaVideo.video_url,
      videoDuracao: 12.4,
      videoLargura: 720,
      videoAltura: 1280,
    });
    expect(JSON.stringify(res.body)).not.toContain('public_id');
    expect(JSON.stringify(res.body)).not.toContain('PublicId');
  });

  it('publicação de foto (ou banco sem a 014) devolve os campos de vídeo como null', async () => {
    const semColunas = { ...linhaFoto };
    for (const c of ['video_url', 'video_duracao', 'video_largura', 'video_altura']) delete semColunas[c];
    bancoListagem([semColunas]);
    const res = await request(app).get('/v1/publicacoes/pub-f1');
    expect(res.body.data).toMatchObject({ videoUrl: null, videoDuracao: null, videoLargura: null, videoAltura: null });
  });
});

describe('DELETE /v1/publicacoes/:id com vídeo', () => {
  let erroLog;

  function bancoExclusao({ autor = AUTOR, publicId = PUBLIC_ID } = {}) {
    pool.query.mockImplementation(async (sql) => {
      if (sql.includes('SELECT autor_id FROM publicacoes')) return { rows: [{ autor_id: autor }] };
      if (sql.includes('DELETE FROM publicacoes')) return { rows: [{ video_public_id: publicId }], rowCount: 1 };
      throw new Error(`query inesperada: ${sql}`);
    });
  }

  const apagar = () =>
    request(app).delete('/v1/publicacoes/pub-v1').set('Authorization', `Bearer ${token}`);

  beforeEach(() => {
    pool.query.mockReset();
    cloudinary.uploader.destroy.mockReset().mockResolvedValue({ result: 'ok' });
    emitToFeed.mockReset();
    erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(() => {
    erroLog.mockRestore();
  });

  it('apaga o vídeo no Cloudinary depois de apagar a publicação', async () => {
    bancoExclusao();
    const res = await apagar();

    expect(res.status).toBe(204);
    const [sql, params] = sqlDa('DELETE FROM publicacoes');
    expect(sql).toMatch(/RETURNING to_jsonb\(p\) ->> 'video_public_id' AS video_public_id/);
    expect(params).toEqual(['pub-v1']);
    expect(cloudinary.uploader.destroy).toHaveBeenCalledWith(PUBLIC_ID, { resource_type: 'video', invalidate: true });
    expect(emitToFeed).toHaveBeenCalledWith('publicacao_removida', { publicacaoId: 'pub-v1', autorId: AUTOR });
  });

  it('publicação de foto não chama o Cloudinary', async () => {
    bancoExclusao({ publicId: null });
    const res = await apagar();
    expect(res.status).toBe(204);
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
  });

  it('DELETE sem linha devolvida (já apagada por outra requisição) não chama o Cloudinary', async () => {
    pool.query.mockImplementation(async (sql) => {
      if (sql.includes('SELECT autor_id FROM publicacoes')) return { rows: [{ autor_id: AUTOR }] };
      return { rows: [], rowCount: 0 };
    });
    const res = await apagar();
    expect(res.status).toBe(204);
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
  });

  it('publicação de outra pessoa: 403 e nada é apagado no Cloudinary', async () => {
    bancoExclusao({ autor: '22222222-2222-4222-8222-222222222222' });
    const res = await apagar();
    expect(res.status).toBe(403);
    expect(sqlDa('DELETE FROM publicacoes')).toBeUndefined();
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
  });

  it('falha ao apagar no Cloudinary mantém o 204 e registra só código e mensagem', async () => {
    bancoExclusao();
    cloudinary.uploader.destroy.mockRejectedValueOnce({
      error: { message: 'falhou', http_code: 500 },
      request_options: { auth: 'segredo-que-nao-pode-vazar' },
    });
    const res = await apagar();
    expect(res.status).toBe(204);
    expect(erroLog).toHaveBeenCalledWith('Falha ao apagar o vídeo no Cloudinary:', 500, 'falhou');
    expect(JSON.stringify(erroLog.mock.calls)).not.toContain('segredo-que-nao-pode-vazar');
  });
});
