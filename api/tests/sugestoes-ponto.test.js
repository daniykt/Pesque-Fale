process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';
process.env.CLOUDINARY_CLOUD_NAME = 'nuvem-teste';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const util = require('util');
const request = require('supertest');
const pool = require('../src/config/database');
const cloudinary = require('../src/config/cloudinary');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const USUARIO_ID = '7b3f2c1e-1111-4a2b-8c3d-000000000002';
const FOTO = 'https://res.cloudinary.com/nuvem-teste/image/upload/v1/publicacoes/abc.jpg';

const SUGESTAO = {
  nome: '  Prainha do Mogi  ',
  descricao: 'Barranco baixo, bom para tilápia.',
  latitude: -21.6082,
  longitude: -48.3658,
  cidade: 'Matão',
  estado: 'sp',
  tipo: 'rio',
  fotoUrl: FOTO,
};

function linhaSugestao(extra = {}) {
  return {
    id: 'sug-1',
    nome: 'Prainha do Mogi',
    descricao: 'Barranco baixo, bom para tilápia.',
    latitude: '-21.60820000',
    longitude: '-48.36580000',
    cidade: 'Matão',
    estado: 'SP',
    tipo: 'rio',
    foto_url: FOTO,
    status: 'pendente',
    motivo_rejeicao: null,
    ponto_id: null,
    moderado_em: null,
    criado_em: '2026-12-10T12:00:00.000Z',
    ...extra,
  };
}

const enviar = (corpo, token = gerarToken(USUARIO_ID)) =>
  request(app).post('/v1/sugestoes-ponto').set('Authorization', `Bearer ${token}`).send(corpo);

describe('POST /v1/sugestoes-ponto', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('sem token responde 401 sem consultar o banco', async () => {
    const res = await request(app).post('/v1/sugestoes-ponto').send(SUGESTAO);

    expect(res.status).toBe(401);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('cria a sugestão pendente, com nome aparado e UF em maiúsculas', async () => {
    pool.query.mockResolvedValueOnce({ rows: [linhaSugestao()] });

    const res = await enviar(SUGESTAO);

    expect(res.status).toBe(201);
    expect(res.body.data).toEqual({
      id: 'sug-1',
      nome: 'Prainha do Mogi',
      descricao: 'Barranco baixo, bom para tilápia.',
      latitude: -21.6082,
      longitude: -48.3658,
      cidade: 'Matão',
      estado: 'SP',
      tipo: 'rio',
      fotoUrl: FOTO,
      status: 'pendente',
      motivoRejeicao: null,
      pontoId: null,
      moderadoEm: null,
      criadoEm: '2026-12-10T12:00:00.000Z',
    });
    const [, params] = pool.query.mock.calls[0];
    expect(params).toEqual([
      USUARIO_ID,
      'Prainha do Mogi',
      'Barranco baixo, bom para tilápia.',
      -21.6082,
      -48.3658,
      'Matão',
      'SP',
      'rio',
      FOTO,
      5,
    ]);
  });

  it('conta e insere num único comando, sem lock', async () => {
    pool.query.mockResolvedValueOnce({ rows: [linhaSugestao()] });

    await enviar(SUGESTAO);

    expect(pool.query).toHaveBeenCalledTimes(1);
    const [sql] = pool.query.mock.calls[0];
    const compacto = sql.replace(/\s+/g, ' ');
    expect(compacto).toContain('INSERT INTO sugestoes_ponto');
    expect(compacto).toMatch(
      /SELECT \$1::uuid, .* WHERE \( SELECT COUNT\(\*\) FROM sugestoes_ponto WHERE sugerido_por = \$1::uuid AND status = 'pendente' \) < \$10/
    );
    expect(compacto).not.toMatch(/LOCK|FOR UPDATE|pg_advisory/i);
  });

  it('sem foto e sem descrição grava null nos dois', async () => {
    pool.query.mockResolvedValueOnce({ rows: [linhaSugestao({ foto_url: null, descricao: null })] });

    const { fotoUrl, descricao, ...semOpcionais } = SUGESTAO;
    const res = await enviar(semOpcionais);

    expect(res.status).toBe(201);
    expect(res.body.data.fotoUrl).toBeNull();
    const [, params] = pool.query.mock.calls[0];
    expect(params[2]).toBeNull();
    expect(params[8]).toBeNull();
  });

  it('a 6ª sugestão pendente recebe 409 LIMITE_SUGESTOES_PENDENTES', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] });

    const res = await enviar(SUGESTAO);

    expect(res.status).toBe(409);
    expect(res.body).toEqual({
      error: 'LIMITE_SUGESTOES_PENDENTES',
      message: 'Você já tem 5 sugestões em análise. Aguarde a resposta antes de enviar outra.',
    });
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  it('valida os campos sem consultar o banco', async () => {
    const res = await enviar({
      nome: ' a ',
      descricao: 'x'.repeat(1001),
      latitude: '-21.6',
      longitude: 181,
      cidade: '',
      estado: 'S1',
      tipo: 'oceano',
    });

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
    expect(res.body.details.map((d) => d.campo)).toEqual([
      'nome',
      'descricao',
      'latitude',
      'longitude',
      'cidade',
      'estado',
      'tipo',
    ]);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it.each([
    ['de outra conta do Cloudinary', 'https://res.cloudinary.com/outra-nuvem/image/upload/a.jpg'],
    ['que só começa com o nome da nuvem', 'https://res.cloudinary.com/nuvem-teste-falsa/image/upload/a.jpg'],
    ['de outro site', 'https://exemplo.com/nuvem-teste/a.jpg'],
    ['em http', 'http://res.cloudinary.com/nuvem-teste/image/upload/a.jpg'],
    ['com espaço', 'https://res.cloudinary.com/nuvem-teste/image/upload/a b.jpg'],
    ['que não é texto', 123],
  ])('recusa fotoUrl %s', async (_, fotoUrl) => {
    const res = await enviar({ ...SUGESTAO, fotoUrl });

    expect(res.status).toBe(400);
    expect(res.body.details).toEqual([
      { campo: 'fotoUrl', mensagem: 'Envie a foto pelo app antes de sugerir o ponto.' },
    ]);
    expect(pool.query).not.toHaveBeenCalled();
  });

  describe('cloud name lido da mesma configuração do upload', () => {
    let original;

    beforeEach(() => {
      original = cloudinary.config().cloud_name;
    });

    afterEach(() => {
      cloudinary.config({ cloud_name: original });
    });

    it('segue o SDK mesmo quando a variável de ambiente é outra', async () => {
      cloudinary.config({ cloud_name: 'nuvem-do-sdk' });
      process.env.CLOUDINARY_CLOUD_NAME = 'nuvem-da-variavel';
      pool.query.mockResolvedValueOnce({ rows: [linhaSugestao()] });

      try {
        const doSdk = await enviar({
          ...SUGESTAO,
          fotoUrl: 'https://res.cloudinary.com/nuvem-do-sdk/image/upload/v1/publicacoes/a.jpg',
        });
        const daVariavel = await enviar({
          ...SUGESTAO,
          fotoUrl: 'https://res.cloudinary.com/nuvem-da-variavel/image/upload/v1/publicacoes/a.jpg',
        });

        expect(doSdk.status).toBe(201);
        expect(daVariavel.status).toBe(400);
        expect(daVariavel.body.details[0].campo).toBe('fotoUrl');
      } finally {
        process.env.CLOUDINARY_CLOUD_NAME = 'nuvem-teste';
      }
    });

    it('recusa qualquer fotoUrl quando o SDK não tem cloud name', async () => {
      cloudinary.config({ cloud_name: '' });

      const res = await enviar(SUGESTAO);

      expect(res.status).toBe(400);
      expect(res.body.details[0].campo).toBe('fotoUrl');
      expect(pool.query).not.toHaveBeenCalled();
    });
  });

  describe('erros do banco', () => {
    let erroLog;

    beforeEach(() => {
      erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
    });

    afterEach(() => {
      erroLog.mockRestore();
    });

    const textoDosLogs = () =>
      erroLog.mock.calls
        .flat()
        .map((arg) => (arg instanceof Error ? `${arg.message} ${arg.stack}` : util.inspect(arg, { depth: 5 })))
        .join('\n');

    it('sem a migration 012 responde 500 e registra só o código e a mensagem', async () => {
      const token = gerarToken(USUARIO_ID);
      pool.query.mockRejectedValueOnce(
        Object.assign(new Error('relation "sugestoes_ponto" does not exist'), {
          code: '42P01',
          detail: 'detalhe-secreto-do-pg',
        })
      );

      const res = await enviar({ ...SUGESTAO, nome: 'Nome-do-corpo-xyz' }, token);

      expect(res.status).toBe(500);
      expect(res.body.error).toBe('INTERNAL_ERROR');
      expect(erroLog).toHaveBeenCalledWith(
        'Falha ao criar a sugestão de ponto:',
        '42P01',
        'relation "sugestoes_ponto" does not exist'
      );
      const logs = textoDosLogs();
      expect(logs).not.toContain('detalhe-secreto-do-pg');
      expect(logs).not.toContain('Nome-do-corpo-xyz');
      expect(logs).not.toContain(token);
    });
  });
});

describe('GET /v1/sugestoes-ponto/minhas', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('sem token responde 401', async () => {
    const res = await request(app).get('/v1/sugestoes-ponto/minhas');

    expect(res.status).toBe(401);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('lista só as sugestões de quem pediu, com status, motivo e pontoId', async () => {
    pool.query
      .mockResolvedValueOnce({
        rows: [
          linhaSugestao({ id: 'sug-3', status: 'rejeitada', motivo_rejeicao: 'Já existe.', moderado_em: '2026-12-11T00:00:00.000Z' }),
          linhaSugestao({ id: 'sug-2', status: 'aprovada', ponto_id: 'ponto-9', moderado_em: '2026-12-11T00:00:00.000Z' }),
          linhaSugestao(),
        ],
      })
      .mockResolvedValueOnce({ rows: [{ count: '3' }] });

    const res = await request(app)
      .get('/v1/sugestoes-ponto/minhas')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`);

    expect(res.status).toBe(200);
    expect(res.body.meta).toEqual({ total: 3, pagina: 1, porPagina: 20 });
    expect(res.body.data.map((s) => [s.id, s.status, s.motivoRejeicao, s.pontoId])).toEqual([
      ['sug-3', 'rejeitada', 'Já existe.', null],
      ['sug-2', 'aprovada', null, 'ponto-9'],
      ['sug-1', 'pendente', null, null],
    ]);
    expect(res.body.data[0]).not.toHaveProperty('sugeridoPor');
    expect(res.body.data[0]).not.toHaveProperty('moderadoPor');
    const [sql, params] = pool.query.mock.calls[0];
    expect(sql).toMatch(/WHERE sugerido_por = \$1/);
    expect(sql).toMatch(/ORDER BY criado_em DESC/);
    expect(params).toEqual([USUARIO_ID, 20, 0]);
    expect(pool.query.mock.calls[1][1]).toEqual([USUARIO_ID]);
  });

  it('pagina com porPagina limitado a 100', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] }).mockResolvedValueOnce({ rows: [{ count: '0' }] });

    const res = await request(app)
      .get('/v1/sugestoes-ponto/minhas?pagina=3&porPagina=500')
      .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`);

    expect(res.status).toBe(200);
    expect(res.body.meta).toEqual({ total: 0, pagina: 3, porPagina: 100 });
    expect(pool.query.mock.calls[0][1]).toEqual([USUARIO_ID, 100, 200]);
  });

  it('erro do banco responde 500 e registra só o código e a mensagem', async () => {
    const erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
    try {
      pool.query.mockRejectedValue(Object.assign(new Error('falhou'), { code: '42P01', detail: 'detalhe-secreto' }));

      const res = await request(app)
        .get('/v1/sugestoes-ponto/minhas')
        .set('Authorization', `Bearer ${gerarToken(USUARIO_ID)}`);

      expect(res.status).toBe(500);
      expect(erroLog).toHaveBeenCalledWith('Falha ao listar as sugestões de ponto:', '42P01', 'falhou');
      expect(util.inspect(erroLog.mock.calls)).not.toContain('detalhe-secreto');
    } finally {
      erroLog.mockRestore();
    }
  });
});
