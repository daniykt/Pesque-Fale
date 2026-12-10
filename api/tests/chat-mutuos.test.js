process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));

const request = require('supertest');
const pool = require('../src/config/database');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const EU = '11111111-1111-4111-8111-111111111111';
const token = gerarToken(EU);

const linhaBruno = {
  id: '22222222-2222-4222-8222-222222222222',
  nome: 'Bruno',
  username: 'bruno',
  foto_perfil: 'https://res.cloudinary.com/demo/image/upload/bruno.jpg',
  email: 'bruno@teste.com',
  senha_hash: 'hash',
  firebase_uid: 'uid',
};

const linhaCarla = {
  id: '33333333-3333-4333-8333-333333333333',
  nome: 'Carla',
  username: 'carla',
  foto_perfil: null,
};

function comBanco({ linhas = [linhaBruno, linhaCarla], total = linhas.length, falhar = false } = {}) {
  pool.query.mockImplementation(async (sql) => {
    if (falhar) throw new Error('falha simulada no banco');
    if (/SELECT COUNT\(\*\)/.test(sql)) return { rows: [{ count: String(total) }] };
    if (/SELECT u\.id, u\.nome/.test(sql)) return { rows: linhas };
    throw new Error(`query inesperada: ${sql}`);
  });
}

function listar(query = '', comToken = true) {
  const req = request(app).get(`/v1/chats/mutuos-sem-conversa${query}`);
  if (comToken) req.set('Authorization', `Bearer ${token}`);
  return req;
}

function queryDaLista() {
  return pool.query.mock.calls.find(([sql]) => /SELECT u\.id, u\.nome/.test(sql));
}

function queryDoTotal() {
  return pool.query.mock.calls.find(([sql]) => /SELECT COUNT\(\*\)/.test(sql));
}

function semEspacos(sql) {
  return sql.replace(/\s+/g, ' ');
}

describe('GET /v1/chats/mutuos-sem-conversa', () => {
  beforeEach(() => pool.query.mockReset());

  it('401 sem token', async () => {
    const res = await listar('', false);

    expect(res.status).toBe(401);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('200 devolve os mútuos com o mesmo formato de /usuarios/:id/seguidores, sem email', async () => {
    comBanco();

    const res = await listar();

    expect(res.status).toBe(200);
    expect(res.body.data).toEqual([
      {
        id: linhaBruno.id,
        nome: 'Bruno',
        username: 'bruno',
        fotoPerfil: 'https://res.cloudinary.com/demo/image/upload/bruno.jpg',
      },
      { id: linhaCarla.id, nome: 'Carla', username: 'carla', fotoPerfil: null },
    ]);
    const corpo = JSON.stringify(res.body);
    expect(corpo).not.toMatch(/email|senha|firebase/i);
  });

  it('não é capturada pela rota de um chat', async () => {
    comBanco();

    await listar();

    const consultas = pool.query.mock.calls.map(([sql]) => semEspacos(sql));
    expect(consultas).toHaveLength(2);
    expect(consultas.some(sql => /SELECT id FROM chats WHERE id/.test(sql))).toBe(false);
  });

  it('filtra pelo usuário logado e só traz quem segue de volta', async () => {
    comBanco();

    await listar();

    const [sql, params] = queryDaLista();
    const texto = semEspacos(sql);
    expect(params[0]).toBe(EU);
    expect(texto).toContain('WHERE eu_sigo.seguidor_id = $1');
    expect(texto).toContain(
      'ON me_segue.seguidor_id = eu_sigo.seguido_id AND me_segue.seguido_id = eu_sigo.seguidor_id'
    );
  });

  it('deixa de fora só quem tem chat com mensagem', async () => {
    comBanco();

    await listar();

    const texto = semEspacos(queryDaLista()[0]);
    expect(texto).toContain('NOT EXISTS ( SELECT 1 FROM chats c JOIN mensagens m ON m.chat_id = c.id');
    expect(texto).toContain('(c.participante_a = $1 AND c.participante_b = u.id)');
    expect(texto).toContain('(c.participante_a = u.id AND c.participante_b = $1)');
  });

  it('o total usa o mesmo filtro da lista', async () => {
    comBanco();

    await listar();

    const [sqlLista] = queryDaLista();
    const [sqlTotal, paramsTotal] = queryDoTotal();
    const filtro = semEspacos(sqlLista).split('FROM usuario_seguidores')[1].split('ORDER BY')[0].trim();
    expect(semEspacos(sqlTotal)).toContain(filtro);
    expect(paramsTotal).toEqual([EU]);
  });

  it('ordena por nome, com o id como desempate', async () => {
    comBanco();

    await listar();

    expect(semEspacos(queryDaLista()[0])).toContain('ORDER BY u.nome ASC, u.id ASC');
  });

  it('pagina com padrão 1 e 20', async () => {
    comBanco({ total: 42 });

    const res = await listar();

    expect(res.body.meta).toEqual({ total: 42, pagina: 1, porPagina: 20 });
    expect(queryDaLista()[1]).toEqual([EU, 20, 0]);
  });

  it('usa pagina e porPagina da query', async () => {
    comBanco({ total: 42 });

    const res = await listar('?pagina=3&porPagina=10');

    expect(res.body.meta).toEqual({ total: 42, pagina: 3, porPagina: 10 });
    expect(queryDaLista()[1]).toEqual([EU, 10, 20]);
  });

  it('limita porPagina a 100 e corrige valores inválidos', async () => {
    comBanco();

    const grande = await listar('?porPagina=500');
    expect(grande.body.meta.porPagina).toBe(100);

    const invalido = await listar('?pagina=0&porPagina=abc');
    expect(invalido.body.meta).toMatchObject({ pagina: 1, porPagina: 20 });
  });

  it('lista vazia com total zero', async () => {
    comBanco({ linhas: [] });

    const res = await listar();

    expect(res.status).toBe(200);
    expect(res.body).toEqual({ data: [], meta: { total: 0, pagina: 1, porPagina: 20 } });
  });

  it('500 quando o banco falha', async () => {
    comBanco({ falhar: true });
    jest.spyOn(console, 'error').mockImplementation(() => {});

    const res = await listar();

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('INTERNAL_ERROR');
    console.error.mockRestore();
  });
});
