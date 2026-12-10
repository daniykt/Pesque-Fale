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
const SUGESTAO_ID = '7b3f2c1e-2222-4a2b-8c3d-000000000003';
const CONTA_OFICIAL_ID = '69397c7f-3249-451c-98b4-6fb7dda07e3e';
const FOTO = 'https://res.cloudinary.com/nuvem-teste/image/upload/v1/publicacoes/abc.jpg';

const ADMIN = { rows: [{ role: 'admin' }] };

function linhaSugestao(extra = {}) {
  return {
    id: SUGESTAO_ID,
    nome: 'Prainha do Mogi',
    descricao: 'Barranco baixo.',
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

function linhaPonto() {
  return {
    id: 'ponto-novo',
    nome: 'Prainha do Mogi',
    descricao: 'Barranco baixo.',
    latitude: '-21.60820000',
    longitude: '-48.36580000',
    cidade: 'Matão',
    estado: 'SP',
    tipo: 'rio',
    foto_capa: FOTO,
    fotos: null,
    tags: null,
    avg_nota: '0.0',
    total_avaliacoes: 0,
    criado_por: CONTA_OFICIAL_ID,
    criado_em: '2026-12-11T09:00:00.000Z',
  };
}

const comToken = (req, id = ADMIN_ID) => req.set('Authorization', `Bearer ${gerarToken(id)}`);
const compacto = (sql) => sql.replace(/\s+/g, ' ');

function capturarLogs() {
  const erroLog = jest.spyOn(console, 'error').mockImplementation(() => {});
  const texto = () =>
    erroLog.mock.calls
      .flat()
      .map((arg) => (arg instanceof Error ? `${arg.message} ${arg.stack}` : util.inspect(arg, { depth: 5 })))
      .join('\n');
  return { erroLog, texto };
}

describe('rotas de moderação exigem admin', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it.each([
    ['get', '/v1/sugestoes-ponto'],
    ['post', `/v1/sugestoes-ponto/${SUGESTAO_ID}/aprovar`],
    ['post', `/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`],
  ])('%s %s responde 401 sem token', async (metodo, rota) => {
    const res = await request(app)[metodo](rota);

    expect(res.status).toBe(401);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it.each([
    ['get', '/v1/sugestoes-ponto'],
    ['post', `/v1/sugestoes-ponto/${SUGESTAO_ID}/aprovar`],
    ['post', `/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`],
  ])('%s %s responde 403 para conta comum, sem tocar nas sugestões', async (metodo, rota) => {
    pool.query.mockResolvedValueOnce({ rows: [{ role: 'usuario' }] });

    const res = await comToken(request(app)[metodo](rota), USUARIO_ID);

    expect(res.status).toBe(403);
    expect(res.body.error).toBe('SEM_PERMISSAO');
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  it('/minhas continua aberta a qualquer conta logada, sem passar pelo exigirAdmin', async () => {
    pool.query.mockResolvedValueOnce({ rows: [] }).mockResolvedValueOnce({ rows: [{ count: '0' }] });

    const res = await comToken(request(app).get('/v1/sugestoes-ponto/minhas'), USUARIO_ID);

    expect(res.status).toBe(200);
    expect(pool.query.mock.calls.map(([sql]) => sql)).not.toContain('SELECT role FROM usuarios WHERE id = $1');
  });
});

describe('GET /v1/sugestoes-ponto (fila do admin)', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('lista as pendentes das mais antigas para as mais novas, com quem sugeriu e sem email', async () => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({
        rows: [
          {
            ...linhaSugestao(),
            autor_id: USUARIO_ID,
            autor_nome: 'Fulano',
            autor_username: 'fulano',
            autor_foto_perfil: null,
            email: 'fulano@teste.com',
            senha_hash: 'hash-secreto',
          },
        ],
      })
      .mockResolvedValueOnce({ rows: [{ count: '1' }] });

    const res = await comToken(request(app).get('/v1/sugestoes-ponto'));

    expect(res.status).toBe(200);
    expect(res.body.meta).toEqual({ total: 1, pagina: 1, porPagina: 20 });
    expect(res.body.data[0]).toMatchObject({ id: SUGESTAO_ID, status: 'pendente', fotoUrl: FOTO });
    expect(res.body.data[0].sugeridoPor).toEqual({
      id: USUARIO_ID,
      nome: 'Fulano',
      username: 'fulano',
      fotoPerfil: null,
    });
    const corpo = JSON.stringify(res.body);
    expect(corpo).not.toContain('fulano@teste.com');
    expect(corpo).not.toContain('hash-secreto');

    const [sql, params] = pool.query.mock.calls[1];
    expect(compacto(sql)).toMatch(/WHERE s\.status = \$1 ORDER BY s\.criado_em ASC, s\.id ASC LIMIT \$2 OFFSET \$3/);
    expect(sql).not.toMatch(/u\.email|senha_hash|firebase_uid/);
    expect(params).toEqual(['pendente', 20, 0]);
    expect(pool.query.mock.calls[2][1]).toEqual(['pendente']);
  });

  it('aprovadas e rejeitadas vêm das moderadas mais recentemente, com porPagina até 100', async () => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ count: '0' }] });

    const res = await comToken(request(app).get('/v1/sugestoes-ponto?status=rejeitada&pagina=2&porPagina=999'));

    expect(res.status).toBe(200);
    expect(res.body.meta).toEqual({ total: 0, pagina: 2, porPagina: 100 });
    const [sql, params] = pool.query.mock.calls[1];
    expect(compacto(sql)).toContain('ORDER BY s.moderado_em DESC, s.id DESC');
    expect(params).toEqual(['rejeitada', 100, 100]);
  });

  it('status desconhecido responde 400', async () => {
    pool.query.mockResolvedValueOnce(ADMIN);

    const res = await comToken(request(app).get('/v1/sugestoes-ponto?status=todas'));

    expect(res.status).toBe(400);
    expect(res.body.details[0].campo).toBe('status');
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  it('erro do banco responde 500 e registra só o código e a mensagem', async () => {
    const { erroLog, texto } = capturarLogs();
    try {
      pool.query
        .mockResolvedValueOnce(ADMIN)
        .mockRejectedValue(Object.assign(new Error('falhou'), { code: '42P01', detail: 'detalhe-secreto' }));

      const res = await comToken(request(app).get('/v1/sugestoes-ponto'));

      expect(res.status).toBe(500);
      expect(erroLog).toHaveBeenCalledWith('Falha ao listar as sugestões para moderação:', '42P01', 'falhou');
      expect(texto()).not.toContain('detalhe-secreto');
    } finally {
      erroLog.mockRestore();
    }
  });
});

describe('POST /v1/sugestoes-ponto/:id/aprovar', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('aprova e cria o ponto num único comando, com a conta oficial como criadora', async () => {
    pool.query.mockResolvedValueOnce(ADMIN).mockResolvedValueOnce({ rows: [linhaPonto()] });

    const res = await comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/aprovar`));

    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({
      id: 'ponto-novo',
      nome: 'Prainha do Mogi',
      latitude: -21.6082,
      longitude: -48.3658,
      fotoCapa: FOTO,
      criadoPor: CONTA_OFICIAL_ID,
      avgNota: 0,
      fotos: [],
      tags: [],
    });
    expect(pool.query).toHaveBeenCalledTimes(2);

    const [sql, params] = pool.query.mock.calls[1];
    const comando = compacto(sql);
    expect(comando).toMatch(/^WITH novo AS \( SELECT gen_random_uuid\(\) AS id \), sugestao AS \( UPDATE sugestoes_ponto/);
    expect(comando).toContain(
      "SET status = 'aprovada', moderado_por = $2, moderado_em = now(), ponto_id = (SELECT id FROM novo) WHERE id = $1 AND status = 'pendente'"
    );
    expect(comando).toMatch(/INSERT INTO pontos_de_pesca \(id, .*foto_capa, criado_por\) SELECT ponto_id, .*foto_url, \$3 FROM sugestao/);
    expect(params).toEqual([SUGESTAO_ID, ADMIN_ID, CONTA_OFICIAL_ID]);
  });

  it('sugestão já moderada responde 409 SUGESTAO_JA_MODERADA e não cria ponto', async () => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ status: 'aprovada' }] });

    const res = await comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/aprovar`));

    expect(res.status).toBe(409);
    expect(res.body).toEqual({ error: 'SUGESTAO_JA_MODERADA', message: 'Esta sugestão já foi analisada.' });
    expect(pool.query.mock.calls[2]).toEqual(['SELECT status FROM sugestoes_ponto WHERE id = $1', [SUGESTAO_ID]]);
  });

  it('sugestão inexistente responde 404', async () => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    const res = await comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/aprovar`));

    expect(res.status).toBe(404);
    expect(res.body.error).toBe('SUGESTAO_NAO_ENCONTRADA');
  });

  it('id que não é UUID responde 404', async () => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockRejectedValueOnce(Object.assign(new Error('invalid input syntax for type uuid'), { code: '22P02' }));

    const res = await comToken(request(app).post('/v1/sugestoes-ponto/abc/aprovar'));

    expect(res.status).toBe(404);
    expect(res.body.error).toBe('SUGESTAO_NAO_ENCONTRADA');
  });

  it('erro do banco responde 500 e registra só o código e a mensagem', async () => {
    const { erroLog, texto } = capturarLogs();
    try {
      pool.query
        .mockResolvedValueOnce(ADMIN)
        .mockRejectedValueOnce(
          Object.assign(new Error('insert or update violates foreign key'), {
            code: '23503',
            detail: 'Key (criado_por)=(detalhe-secreto) is not present.',
          })
        );

      const res = await comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/aprovar`));

      expect(res.status).toBe(500);
      expect(erroLog).toHaveBeenCalledWith(
        'Falha ao aprovar a sugestão de ponto:',
        '23503',
        'insert or update violates foreign key'
      );
      expect(texto()).not.toContain('detalhe-secreto');
    } finally {
      erroLog.mockRestore();
    }
  });
});

describe('POST /v1/sugestoes-ponto/:id/rejeitar', () => {
  beforeEach(() => {
    pool.query.mockReset();
  });

  it('rejeita com o motivo aparado e devolve a sugestão', async () => {
    pool.query.mockResolvedValueOnce(ADMIN).mockResolvedValueOnce({
      rows: [
        linhaSugestao({
          status: 'rejeitada',
          motivo_rejeicao: 'Já existe um ponto aqui.',
          moderado_em: '2026-12-11T09:00:00.000Z',
        }),
      ],
    });

    const res = await comToken(
      request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`).send({ motivo: '  Já existe um ponto aqui.  ' })
    );

    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      id: SUGESTAO_ID,
      status: 'rejeitada',
      motivoRejeicao: 'Já existe um ponto aqui.',
      pontoId: null,
    });
    const [sql, params] = pool.query.mock.calls[1];
    expect(compacto(sql)).toContain(
      "SET status = 'rejeitada', motivo_rejeicao = $3, moderado_por = $2, moderado_em = now() WHERE id = $1 AND status = 'pendente'"
    );
    expect(params).toEqual([SUGESTAO_ID, ADMIN_ID, 'Já existe um ponto aqui.']);
  });

  it.each([
    ['sem corpo', undefined],
    ['com motivo vazio', { motivo: '   ' }],
    ['com motivo null', { motivo: null }],
  ])('rejeita %s gravando motivo null', async (_, corpo) => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({ rows: [linhaSugestao({ status: 'rejeitada' })] });

    const req = comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`));
    const res = await (corpo === undefined ? req : req.send(corpo));

    expect(res.status).toBe(200);
    expect(pool.query.mock.calls[1][1][2]).toBeNull();
  });

  it.each([
    ['com mais de 500 caracteres', 'x'.repeat(501)],
    ['que não é texto', 42],
  ])('motivo %s responde 400 sem consultar as sugestões', async (_, motivo) => {
    pool.query.mockResolvedValueOnce(ADMIN);

    const res = await comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`).send({ motivo }));

    expect(res.status).toBe(400);
    expect(res.body.details[0].campo).toBe('motivo');
    expect(pool.query).toHaveBeenCalledTimes(1);
  });

  it('motivo com exatamente 500 caracteres é aceito', async () => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({ rows: [linhaSugestao({ status: 'rejeitada' })] });

    const res = await comToken(
      request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`).send({ motivo: 'x'.repeat(500) })
    );

    expect(res.status).toBe(200);
  });

  it('sugestão já moderada responde 409, inexistente responde 404', async () => {
    pool.query
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [{ status: 'rejeitada' }] })
      .mockResolvedValueOnce(ADMIN)
      .mockResolvedValueOnce({ rows: [] })
      .mockResolvedValueOnce({ rows: [] });

    const moderada = await comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`));
    const inexistente = await comToken(request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`));

    expect(moderada.status).toBe(409);
    expect(moderada.body.error).toBe('SUGESTAO_JA_MODERADA');
    expect(inexistente.status).toBe(404);
    expect(inexistente.body.error).toBe('SUGESTAO_NAO_ENCONTRADA');
  });

  it('erro do banco responde 500 e registra só o código e a mensagem, sem o motivo', async () => {
    const { erroLog, texto } = capturarLogs();
    try {
      pool.query
        .mockResolvedValueOnce(ADMIN)
        .mockRejectedValueOnce(Object.assign(new Error('falhou'), { code: '08006', detail: 'detalhe-secreto' }));

      const res = await comToken(
        request(app).post(`/v1/sugestoes-ponto/${SUGESTAO_ID}/rejeitar`).send({ motivo: 'motivo-do-corpo-xyz' })
      );

      expect(res.status).toBe(500);
      expect(erroLog).toHaveBeenCalledWith('Falha ao rejeitar a sugestão de ponto:', '08006', 'falhou');
      expect(texto()).not.toContain('detalhe-secreto');
      expect(texto()).not.toContain('motivo-do-corpo-xyz');
    } finally {
      erroLog.mockRestore();
    }
  });
});
