process.env.JWT_SECRET = 'test_secret';
process.env.JWT_EXPIRES_IN = '24h';

jest.mock('../src/config/database', () => ({ query: jest.fn() }));
jest.mock('../src/config/socket-emitter', () => ({
  init: jest.fn(),
  emitToUser: jest.fn(),
  emitToFeed: jest.fn(),
}));
jest.mock('../src/config/cloudinary', () => ({
  uploader: { upload_stream: jest.fn(), destroy: jest.fn() },
}));

const request = require('supertest');
const pool = require('../src/config/database');
const cloudinary = require('../src/config/cloudinary');
const { emitToUser } = require('../src/config/socket-emitter');
const app = require('../src/app');
const { gerarToken } = require('./helpers/token');

const EU = '11111111-1111-4111-8111-111111111111';
const OUTRO = '22222222-2222-4222-8222-222222222222';
const CHAT_ID = `${EU}_${OUTRO}`;
const URL_FOTO = 'https://res.cloudinary.com/demo/image/upload/v1/chat/abc.jpg';

const token = gerarToken(EU);

const bufferJpeg = () => Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(64, 7)]);
const bufferFalso = () => Buffer.from('isto não é uma imagem, só texto com cara de jpg');

function comCloudinary({ falhar = false } = {}) {
  cloudinary.uploader.upload_stream.mockImplementation((_opcoes, cb) => ({
    end: () =>
      falhar
        ? cb(new Error('falha simulada no Cloudinary'))
        : cb(null, { secure_url: URL_FOTO, public_id: 'chat/abc', width: 1200, height: 900 }),
  }));
  cloudinary.uploader.destroy.mockResolvedValue({ result: 'ok' });
}

function comBanco({ mutuo = true, mensagensExistentes = 0, falharEm = null } = {}) {
  let total = mensagensExistentes;
  pool.query.mockImplementation(async (sql, params) => {
    if (falharEm && falharEm.test(sql)) throw new Error('falha simulada no banco');
    if (/AS mutuo/.test(sql)) return { rows: [{ mutuo }] };
    if (/SELECT nome FROM usuarios/.test(sql)) return { rows: [{ nome: 'Ana' }] };
    if (/INSERT INTO chats/.test(sql)) return { rows: [] };
    if (/INSERT INTO mensagens/.test(sql)) {
      total++;
      const [chatId, userId, nome, texto, imagemUrl, largura, altura] = params;
      return {
        rows: [{
          id: 'msg-1',
          chat_id: chatId,
          user_id: userId,
          nome,
          texto,
          status: 'enviado',
          criado_em: '2026-12-08T12:00:00.000Z',
          tipo: 'imagem',
          publicacao_id: null,
          imagem_url: imagemUrl,
          imagem_largura: largura,
          imagem_altura: altura,
        }],
      };
    }
    if (/SELECT COUNT\(\*\) FROM mensagens/.test(sql)) return { rows: [{ count: String(total) }] };
    if (/SELECT id, nome, username, foto_perfil FROM usuarios/.test(sql)) {
      return { rows: [{ id: EU, nome: 'Ana', username: 'ana', foto_perfil: null }] };
    }
    throw new Error(`query inesperada: ${sql}`);
  });
}

function enviar({ outroId = OUTRO, arquivo = bufferJpeg(), comToken = true, contentType = 'image/jpeg' } = {}) {
  const req = request(app).post('/v1/chats/imagem');
  if (comToken) req.set('Authorization', `Bearer ${token}`);
  if (outroId !== undefined) req.field('outroId', outroId);
  if (arquivo) req.attach('imagem', arquivo, { filename: 'foto.jpg', contentType });
  return req;
}

function eventos(evento) {
  return emitToUser.mock.calls.filter(([, e]) => e === evento);
}

const nadaGravado = () => pool.query.mock.calls.some(([sql]) => /INSERT/.test(sql)) === false;

const mensagemEsperada = {
  id: 'msg-1',
  chatId: CHAT_ID,
  userId: EU,
  nome: 'Ana',
  texto: 'Enviou uma foto',
  status: 'enviado',
  criadoEm: '2026-12-08T12:00:00.000Z',
  tipo: 'imagem',
  publicacao: null,
  imagem: { url: URL_FOTO, largura: 1200, altura: 900 },
};

describe('POST /v1/chats/imagem', () => {
  beforeEach(() => {
    pool.query.mockReset();
    emitToUser.mockReset();
    cloudinary.uploader.upload_stream.mockReset();
    cloudinary.uploader.destroy.mockReset();
  });

  it('201 sobe a foto, grava a mensagem de tipo imagem e devolve url e dimensões', async () => {
    comBanco();
    comCloudinary();

    const res = await enviar();

    expect(res.status).toBe(201);
    expect(res.body.data).toEqual(mensagemEsperada);

    const insert = pool.query.mock.calls.find(([sql]) => /INSERT INTO mensagens/.test(sql));
    expect(insert[0]).toMatch(/'imagem'/);
    expect(insert[1]).toEqual([CHAT_ID, EU, 'Ana', 'Enviou uma foto', URL_FOTO, 1200, 900]);
  });

  it('sobe para a pasta chat, sem sobrescrever, com lado maior de até 1600 px', async () => {
    comBanco();
    comCloudinary();

    await enviar();

    expect(cloudinary.uploader.upload_stream.mock.calls[0][0]).toEqual({
      folder: 'chat',
      overwrite: false,
      resource_type: 'image',
      transformation: [{ width: 1600, height: 1600, crop: 'limit', quality: 'auto' }],
    });
  });

  it('cria a conversa com os participantes ordenados', async () => {
    comBanco();
    comCloudinary();

    await enviar();

    const insertChat = pool.query.mock.calls.find(([sql]) => /INSERT INTO chats/.test(sql));
    expect(insertChat[1]).toEqual([CHAT_ID, EU, OUTRO]);
  });

  it('primeira mensagem emite nova_conversa, preview e nova_mensagem pros dois', async () => {
    comBanco({ mensagensExistentes: 0 });
    comCloudinary();

    await enviar();

    expect(eventos('nova_conversa').map(([id]) => id).sort()).toEqual([EU, OUTRO]);
    expect(eventos('nova_conversa')[0][2].ultimaMensagem).toEqual(mensagemEsperada);

    const previews = eventos('nova_mensagem_em_conversa');
    expect(previews.map(([id]) => id).sort()).toEqual([EU, OUTRO]);
    expect(previews[0][2]).toEqual({
      conversaId: CHAT_ID,
      previewTexto: 'Enviou uma foto',
      timestamp: '2026-12-08T12:00:00.000Z',
      remetenteId: EU,
    });

    const novas = eventos('nova_mensagem');
    expect(novas.map(([id]) => id).sort()).toEqual([EU, OUTRO]);
    novas.forEach(([, , payload]) => expect(payload).toEqual(mensagemEsperada));
  });

  it('conversa que já tinha mensagens não emite nova_conversa', async () => {
    comBanco({ mensagensExistentes: 3 });
    comCloudinary();

    await enviar();

    expect(eventos('nova_conversa')).toHaveLength(0);
    expect(eventos('nova_mensagem_em_conversa')).toHaveLength(2);
    expect(eventos('nova_mensagem')).toHaveLength(2);
  });

  it('a resposta não expõe email, senha_hash nem firebase_uid', async () => {
    comBanco();
    comCloudinary();

    const res = await enviar();

    expect(JSON.stringify(res.body)).not.toMatch(/email|senha_hash|firebase_uid/);
  });

  it('403 SEM_MUTUAL_FOLLOW sem subir a foto nem gravar nada', async () => {
    comBanco({ mutuo: false });
    comCloudinary();

    const res = await enviar();

    expect(res.status).toBe(403);
    expect(res.body.error).toBe('SEM_MUTUAL_FOLLOW');
    expect(cloudinary.uploader.upload_stream).not.toHaveBeenCalled();
    expect(nadaGravado()).toBe(true);
    expect(emitToUser).not.toHaveBeenCalled();
  });

  it('400 sem a foto', async () => {
    comBanco();

    const res = await enviar({ arquivo: null });

    expect(res.status).toBe(400);
    expect(res.body.error).toBe('VALIDATION_ERROR');
    expect(res.body.details).toEqual([{ campo: 'imagem', mensagem: 'Envie uma foto.' }]);
  });

  it('400 com outroId inválido', async () => {
    comBanco();

    const res = await enviar({ outroId: 'nao-e-uuid' });

    expect(res.status).toBe(400);
    expect(res.body.details).toEqual([{ campo: 'outroId', mensagem: 'Informe um usuário válido.' }]);
    expect(pool.query).not.toHaveBeenCalled();
  });

  it('400 ao enviar para si mesmo', async () => {
    comBanco();

    const res = await enviar({ outroId: EU });

    expect(res.status).toBe(400);
    expect(res.body.details).toEqual([{ campo: 'outroId', mensagem: 'Não é possível enviar para você mesmo.' }]);
  });

  it('413 ARQUIVO_MUITO_GRANDE acima de 5MB', async () => {
    comBanco();

    const grande = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(5 * 1024 * 1024 + 1)]);
    const res = await enviar({ arquivo: grande });

    expect(res.status).toBe(413);
    expect(res.body.error).toBe('ARQUIVO_MUITO_GRANDE');
    expect(cloudinary.uploader.upload_stream).not.toHaveBeenCalled();
  });

  it('415 FORMATO_INVALIDO quando o tipo declarado não é imagem', async () => {
    comBanco();

    const res = await enviar({ contentType: 'application/pdf' });

    expect(res.status).toBe(415);
    expect(res.body.error).toBe('FORMATO_INVALIDO');
  });

  it('415 FORMATO_INVALIDO quando o conteúdo não é imagem, mesmo declarado como jpeg', async () => {
    comBanco();

    const res = await enviar({ arquivo: bufferFalso() });

    expect(res.status).toBe(415);
    expect(res.body.error).toBe('FORMATO_INVALIDO');
    expect(cloudinary.uploader.upload_stream).not.toHaveBeenCalled();
    expect(nadaGravado()).toBe(true);
  });

  it('401 sem token', async () => {
    const res = await enviar({ comToken: false });

    expect(res.status).toBe(401);
    expect(cloudinary.uploader.upload_stream).not.toHaveBeenCalled();
  });

  it('falha no Cloudinary responde 500 sem gravar nada', async () => {
    comBanco();
    comCloudinary({ falhar: true });
    const erro = jest.spyOn(console, 'error').mockImplementation(() => {});

    const res = await enviar();

    expect(res.status).toBe(500);
    expect(res.body.error).toBe('INTERNAL_ERROR');
    expect(nadaGravado()).toBe(true);
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
    expect(emitToUser).not.toHaveBeenCalled();
    erro.mockRestore();
  });

  it('falha no INSERT apaga a foto do Cloudinary e responde 500 sem emitir', async () => {
    comBanco({ falharEm: /INSERT INTO mensagens/ });
    comCloudinary();
    const erro = jest.spyOn(console, 'error').mockImplementation(() => {});

    const res = await enviar();

    expect(res.status).toBe(500);
    expect(cloudinary.uploader.destroy).toHaveBeenCalledWith('chat/abc');
    expect(emitToUser).not.toHaveBeenCalled();
    erro.mockRestore();
  });

  it('falha depois do insert só loga: responde 201 e ainda emite nova_mensagem', async () => {
    comBanco({ falharEm: /SELECT COUNT\(\*\) FROM mensagens/ });
    comCloudinary();
    const erro = jest.spyOn(console, 'error').mockImplementation(() => {});

    const res = await enviar();

    expect(res.status).toBe(201);
    expect(cloudinary.uploader.destroy).not.toHaveBeenCalled();
    expect(eventos('nova_mensagem')).toHaveLength(2);
    erro.mockRestore();
  });
});
