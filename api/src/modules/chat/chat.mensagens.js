const pool = require('../../config/database');
const { emitToUser } = require('../../config/socket-emitter');
const { dispararPushDeMensagem } = require('../push/push.service');

const TEXTO_PUBLICACAO_COMPARTILHADA = 'Compartilhou uma publicação';
const TEXTO_IMAGEM = 'Enviou uma foto';

const SELECT_MENSAGENS = `SELECT m.*,
  p.id AS publicacao_ref_id, p.imagem_url AS publicacao_imagem_url, p.descricao AS publicacao_descricao,
  a.id AS publicacao_autor_id, a.nome AS publicacao_autor_nome,
  a.username AS publicacao_autor_username, a.foto_perfil AS publicacao_autor_foto
  FROM mensagens m
  LEFT JOIN publicacoes p ON p.id = m.publicacao_id
  LEFT JOIN usuarios a ON a.id = p.autor_id`;

function gerarChatId(uid1, uid2) {
  return [uid1, uid2].sort().join('_');
}

function outroParticipante(chatId, usuarioId) {
  const [a, b] = chatId.split('_');
  return a === usuarioId ? b : a;
}

async function verificarMutualFollow(uid1, uid2) {
  const result = await pool.query(
    `SELECT EXISTS (SELECT 1 FROM usuario_seguidores WHERE seguidor_id = $1 AND seguido_id = $2)
        AND EXISTS (SELECT 1 FROM usuario_seguidores WHERE seguidor_id = $2 AND seguido_id = $1) AS mutuo`,
    [uid1, uid2]
  );
  return result.rows[0].mutuo;
}

async function obterOuCriarChat(uid1, uid2) {
  const chatId = gerarChatId(uid1, uid2);
  const [a, b] = [uid1, uid2].sort();

  await pool.query(
    `INSERT INTO chats (id, participante_a, participante_b)
     VALUES ($1, $2, $3)
     ON CONFLICT (id) DO NOTHING`,
    [chatId, a, b]
  );

  return chatId;
}

async function contarMensagens(chatId) {
  const result = await pool.query(
    'SELECT COUNT(*) FROM mensagens WHERE chat_id = $1',
    [chatId]
  );
  return parseInt(result.rows[0].count, 10);
}

async function buscarDadosRemetente(userId) {
  const result = await pool.query(
    'SELECT id, nome, username, foto_perfil FROM usuarios WHERE id = $1',
    [userId]
  );
  return result.rows[0] ?? null;
}

function formatMensagem(m) {
  return {
    id: m.id,
    chatId: m.chat_id,
    userId: m.user_id,
    nome: m.nome,
    texto: m.texto,
    status: m.status,
    criadoEm: m.criado_em,
    tipo: m.tipo ?? 'texto',
    publicacao: m.publicacao_ref_id
      ? {
          id: m.publicacao_ref_id,
          imagemUrl: m.publicacao_imagem_url,
          descricao: m.publicacao_descricao,
          autor: {
            id: m.publicacao_autor_id,
            nome: m.publicacao_autor_nome,
            username: m.publicacao_autor_username,
            fotoUrl: m.publicacao_autor_foto,
          },
        }
      : null,
    imagem: m.imagem_url
      ? { url: m.imagem_url, largura: m.imagem_largura, altura: m.imagem_altura }
      : null,
  };
}

async function emitirAvisosDaConversa(chatId, remetenteId, mensagemFormatada) {
  const destinatarioId = outroParticipante(chatId, remetenteId);

  try {
    const primeiraMensagem = (await contarMensagens(chatId)) === 1;
    if (primeiraMensagem) {
      const remetente = await buscarDadosRemetente(remetenteId);
      if (remetente) {
        const payloadNovaConversa = {
          conversaId: chatId,
          remetente: {
            id: remetente.id,
            nome: remetente.nome,
            username: remetente.username,
            fotoUrl: remetente.foto_perfil,
          },
          ultimaMensagem: mensagemFormatada,
        };
        emitToUser(destinatarioId, 'nova_conversa', payloadNovaConversa);
        emitToUser(remetenteId, 'nova_conversa', payloadNovaConversa);
      }
    }
  } catch (err) {
    console.error('[chat] erro pós-insert, mensagem já salva:', err);
  }

  try {
    const payloadPreview = {
      conversaId: chatId,
      previewTexto: mensagemFormatada.texto,
      timestamp: mensagemFormatada.criadoEm,
      remetenteId,
    };
    emitToUser(destinatarioId, 'nova_mensagem_em_conversa', payloadPreview);
    emitToUser(remetenteId, 'nova_mensagem_em_conversa', payloadPreview);
  } catch (err) {
    console.error('[chat] erro pós-insert, mensagem já salva:', err);
  }

  dispararPushDeMensagem(destinatarioId, mensagemFormatada);
}

module.exports = {
  TEXTO_PUBLICACAO_COMPARTILHADA,
  TEXTO_IMAGEM,
  SELECT_MENSAGENS,
  gerarChatId,
  outroParticipante,
  verificarMutualFollow,
  obterOuCriarChat,
  contarMensagens,
  buscarDadosRemetente,
  formatMensagem,
  emitirAvisosDaConversa,
};
