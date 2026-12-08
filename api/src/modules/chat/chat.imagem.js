const pool = require('../../config/database');
const cloudinary = require('../../config/cloudinary');
const { emitToUser } = require('../../config/socket-emitter');
const { MIME_PERMITIDOS, detectarMimeReal } = require('../upload/upload.imagem');
const {
  TEXTO_IMAGEM,
  outroParticipante,
  verificarMutualFollow,
  obterOuCriarChat,
  formatMensagem,
  emitirAvisosDaConversa,
} = require('./chat.mensagens');

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function subirParaCloudinary(buffer) {
  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream(
      {
        folder: 'chat',
        overwrite: false,
        resource_type: 'image',
        transformation: [{ width: 1600, height: 1600, crop: 'limit', quality: 'auto' }],
      },
      (error, result) => {
        if (error) reject(error);
        else resolve(result);
      }
    );
    stream.end(buffer);
  });
}

async function apagarDoCloudinary(publicId) {
  try {
    await cloudinary.uploader.destroy(publicId);
  } catch (err) {
    console.error('[chat] não foi possível apagar a imagem órfã:', err);
  }
}

async function enviarImagem(req, res) {
  const usuarioId = req.usuario.id;
  const { outroId } = req.body ?? {};

  const details = [];
  if (typeof outroId !== 'string' || !UUID.test(outroId)) {
    details.push({ campo: 'outroId', mensagem: 'Informe um usuário válido.' });
  } else if (outroId === usuarioId) {
    details.push({ campo: 'outroId', mensagem: 'Não é possível enviar para você mesmo.' });
  }
  if (!req.file) {
    details.push({ campo: 'imagem', mensagem: 'Envie uma foto.' });
  }
  if (details.length > 0) {
    return res.status(400).json({ error: 'VALIDATION_ERROR', message: 'Verifique os campos.', details });
  }

  const mimeReal = detectarMimeReal(req.file.buffer);
  if (!mimeReal || !MIME_PERMITIDOS.includes(mimeReal)) {
    return res.status(415).json({ error: 'FORMATO_INVALIDO', message: 'Formato inválido. Use jpeg, png ou webp.' });
  }

  let mensagem;
  let chatId;
  let enviada = null;
  try {
    const mutuo = await verificarMutualFollow(usuarioId, outroId);
    if (!mutuo) {
      return res.status(403).json({
        error: 'SEM_MUTUAL_FOLLOW',
        message: 'Vocês precisam se seguir mutuamente para conversar.',
      });
    }

    enviada = await subirParaCloudinary(req.file.buffer);

    const remetente = await pool.query('SELECT nome FROM usuarios WHERE id = $1', [usuarioId]);
    const nome = remetente.rows[0]?.nome ?? 'Usuário';

    chatId = await obterOuCriarChat(usuarioId, outroId);

    const inserida = await pool.query(
      `INSERT INTO mensagens (chat_id, user_id, nome, texto, tipo, imagem_url, imagem_largura, imagem_altura)
       VALUES ($1, $2, $3, $4, 'imagem', $5, $6, $7)
       RETURNING *`,
      [chatId, usuarioId, nome, TEXTO_IMAGEM, enviada.secure_url, enviada.width, enviada.height]
    );

    mensagem = formatMensagem(inserida.rows[0]);
  } catch (err) {
    console.error(err);
    if (enviada?.public_id) await apagarDoCloudinary(enviada.public_id);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }

  await emitirAvisosDaConversa(chatId, usuarioId, mensagem);

  try {
    emitToUser(outroParticipante(chatId, usuarioId), 'nova_mensagem', mensagem);
    emitToUser(usuarioId, 'nova_mensagem', mensagem);
  } catch (err) {
    console.error('[chat] erro pós-insert, mensagem já salva:', err);
  }

  return res.status(201).json({ data: mensagem });
}

module.exports = { enviarImagem };
