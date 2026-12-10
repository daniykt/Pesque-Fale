const { Router } = require('express');
const pool = require('../../config/database');
const authMiddleware = require('../../middlewares/auth.middleware');
const upload = require('../../config/multer');
const { handleMulterError } = require('../upload/upload.imagem');
const { enviarImagem } = require('./chat.imagem');
const { emitToUser } = require('../../config/socket-emitter');
const {
  TEXTO_PUBLICACAO_COMPARTILHADA,
  SELECT_MENSAGENS,
  outroParticipante,
  verificarMutualFollow,
  obterOuCriarChat,
  formatMensagem,
  emitirAvisosDaConversa,
} = require('./chat.mensagens');

const router = Router();

/**
 * @swagger
 * /chats:
 *   get:
 *     summary: Listar conversas do usuário autenticado
 *     tags: [Chat]
 *     responses:
 *       200:
 *         description: Lista de conversas com última mensagem e contagem de não lidas
 */
router.get('/', authMiddleware, async (req, res) => {
  const usuarioId = req.usuario.id;

  try {
    const result = await pool.query(
      `SELECT c.id, c.criado_em,
        CASE WHEN c.participante_a = $1 THEN c.participante_b ELSE c.participante_a END AS outro_id,
        u.nome AS outro_nome, u.username AS outro_username, u.foto_perfil AS outro_foto,
        (SELECT texto FROM mensagens WHERE chat_id = c.id ORDER BY criado_em DESC LIMIT 1) AS ultima_mensagem,
        (SELECT criado_em FROM mensagens WHERE chat_id = c.id ORDER BY criado_em DESC LIMIT 1) AS ultima_mensagem_em,
        (SELECT COUNT(*) FROM mensagens WHERE chat_id = c.id AND user_id != $1 AND status = 'enviado') AS nao_lidas
       FROM chats c
       JOIN usuarios u ON u.id = CASE WHEN c.participante_a = $1 THEN c.participante_b ELSE c.participante_a END
       WHERE c.participante_a = $1 OR c.participante_b = $1
       ORDER BY ultima_mensagem_em DESC NULLS LAST`,
      [usuarioId]
    );

    return res.json({
      data: result.rows.map(c => ({
        id: c.id,
        outroId: c.outro_id,
        outroNome: c.outro_nome,
        outroUsername: c.outro_username,
        outroFoto: c.outro_foto,
        ultimaMensagem: c.ultima_mensagem,
        ultimaMensagemEm: c.ultima_mensagem_em,
        naoLidas: parseInt(c.nao_lidas),
        criadoEm: c.criado_em,
      })),
    });
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
});

const FROM_MUTUOS_SEM_CONVERSA = `
  FROM usuario_seguidores eu_sigo
  JOIN usuario_seguidores me_segue
    ON me_segue.seguidor_id = eu_sigo.seguido_id AND me_segue.seguido_id = eu_sigo.seguidor_id
  JOIN usuarios u ON u.id = eu_sigo.seguido_id
  WHERE eu_sigo.seguidor_id = $1
    AND NOT EXISTS (
      SELECT 1 FROM chats c
      JOIN mensagens m ON m.chat_id = c.id
      WHERE (c.participante_a = $1 AND c.participante_b = u.id)
         OR (c.participante_a = u.id AND c.participante_b = $1)
    )`;

/**
 * @swagger
 * /chats/mutuos-sem-conversa:
 *   get:
 *     summary: Listar seguidores mútuos sem conversa
 *     description: >
 *       Pessoas que o usuário autenticado segue e que o seguem de volta, sem nenhum chat com mensagem
 *       entre os dois. Quem só tem um chat vazio (aberto e nunca usado) aparece. Ordem alfabética por nome.
 *     tags: [Chat]
 *     parameters:
 *       - in: query
 *         name: pagina
 *         schema:
 *           type: integer
 *           default: 1
 *       - in: query
 *         name: porPagina
 *         schema:
 *           type: integer
 *           default: 20
 *           maximum: 100
 *     responses:
 *       200:
 *         description: >
 *           Lista paginada: { data: [{ id, nome, username, fotoPerfil }], meta: { total, pagina, porPagina } }
 *       401:
 *         description: Token ausente ou inválido
 */
router.get('/mutuos-sem-conversa', authMiddleware, async (req, res) => {
  const usuarioId = req.usuario.id;
  const pagina = Math.max(1, parseInt(req.query.pagina) || 1);
  const porPagina = Math.min(100, Math.max(1, parseInt(req.query.porPagina) || 20));
  const offset = (pagina - 1) * porPagina;

  try {
    const [result, total] = await Promise.all([
      pool.query(
        `SELECT u.id, u.nome, u.username, u.foto_perfil
         ${FROM_MUTUOS_SEM_CONVERSA}
         ORDER BY u.nome ASC, u.id ASC
         LIMIT $2 OFFSET $3`,
        [usuarioId, porPagina, offset]
      ),
      pool.query(`SELECT COUNT(*) ${FROM_MUTUOS_SEM_CONVERSA}`, [usuarioId]),
    ]);

    return res.json({
      data: result.rows.map(u => ({
        id: u.id,
        nome: u.nome,
        username: u.username,
        fotoPerfil: u.foto_perfil,
      })),
      meta: { total: parseInt(total.rows[0].count), pagina, porPagina },
    });
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
});

/**
 * @swagger
 * /chats/{chatId}/mensagens:
 *   get:
 *     summary: Histórico de mensagens de um chat (REST fallback)
 *     tags: [Chat]
 *     parameters:
 *       - in: path
 *         name: chatId
 *         required: true
 *         schema:
 *           type: string
 *         description: ID do chat no formato uid1_uid2 (ordenados alfabeticamente)
 *       - in: query
 *         name: pagina
 *         schema:
 *           type: integer
 *           default: 1
 *       - in: query
 *         name: porPagina
 *         schema:
 *           type: integer
 *           default: 50
 *     responses:
 *       200:
 *         description: >
 *           Lista paginada de mensagens. Cada mensagem traz `tipo` ("texto", "publicacao" ou "imagem"),
 *           `publicacao` ({ id, imagemUrl, descricao, autor { id, nome, username, fotoUrl } }),
 *           que vem null fora do tipo "publicacao" e quando a publicação compartilhada foi excluída,
 *           e `imagem` ({ url, largura, altura }), que vem null fora do tipo "imagem".
 *       404:
 *         description: Chat não encontrado ou usuário não é participante
 */
router.get('/:chatId/mensagens', authMiddleware, async (req, res) => {
  const { chatId } = req.params;
  const usuarioId = req.usuario.id;
  const pagina = Math.max(1, parseInt(req.query.pagina) || 1);
  const porPagina = Math.min(100, Math.max(1, parseInt(req.query.porPagina) || 50));
  const offset = (pagina - 1) * porPagina;

  try {
    const chatExiste = await pool.query(
      'SELECT id FROM chats WHERE id = $1 AND (participante_a = $2 OR participante_b = $2)',
      [chatId, usuarioId]
    );

    if (chatExiste.rows.length === 0) {
      return res.status(404).json({ error: 'CHAT_NAO_ENCONTRADO', message: 'Chat não encontrado.' });
    }

    const [result, total] = await Promise.all([
      pool.query(
        `${SELECT_MENSAGENS}
         WHERE m.chat_id = $1
         ORDER BY m.criado_em ASC
         LIMIT $2 OFFSET $3`,
        [chatId, porPagina, offset]
      ),
      pool.query('SELECT COUNT(*) FROM mensagens WHERE chat_id = $1', [chatId]),
    ]);

    return res.json({
      data: result.rows.map(formatMensagem),
      meta: {
        total: parseInt(total.rows[0].count),
        pagina,
        porPagina,
      },
    });
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
});

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * @swagger
 * /chats/compartilhar:
 *   post:
 *     summary: Compartilhar uma publicação numa conversa
 *     description: >
 *       Envia a publicação como mensagem de tipo "publicacao" para outro usuário.
 *       Só entre quem se segue mutuamente. Cria a conversa se ela ainda não existir
 *       e emite nova_conversa (primeira mensagem), nova_mensagem_em_conversa e
 *       nova_mensagem nos rooms pessoais dos dois participantes.
 *     tags: [Chat]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [outroId, publicacaoId]
 *             properties:
 *               outroId:
 *                 type: string
 *                 format: uuid
 *               publicacaoId:
 *                 type: string
 *                 format: uuid
 *     responses:
 *       201:
 *         description: Mensagem criada, com tipo "publicacao" e os dados da publicação
 *       400:
 *         description: VALIDATION_ERROR (ids inválidos ou o próprio usuário)
 *       401:
 *         description: Token ausente ou inválido
 *       403:
 *         description: SEM_MUTUAL_FOLLOW
 *       404:
 *         description: PUBLICACAO_NAO_ENCONTRADA
 */
router.post('/compartilhar', authMiddleware, async (req, res) => {
  const usuarioId = req.usuario.id;
  const { outroId, publicacaoId } = req.body ?? {};

  const details = [];
  if (typeof outroId !== 'string' || !UUID.test(outroId)) {
    details.push({ campo: 'outroId', mensagem: 'Informe um usuário válido.' });
  } else if (outroId === usuarioId) {
    details.push({ campo: 'outroId', mensagem: 'Não é possível enviar para você mesmo.' });
  }
  if (typeof publicacaoId !== 'string' || !UUID.test(publicacaoId)) {
    details.push({ campo: 'publicacaoId', mensagem: 'Informe uma publicação válida.' });
  }
  if (details.length > 0) {
    return res.status(400).json({ error: 'VALIDATION_ERROR', message: 'Verifique os campos.', details });
  }

  let mensagem;
  let chatId;
  try {
    const mutuo = await verificarMutualFollow(usuarioId, outroId);
    if (!mutuo) {
      return res.status(403).json({
        error: 'SEM_MUTUAL_FOLLOW',
        message: 'Vocês precisam se seguir mutuamente para conversar.',
      });
    }

    const publicacao = await pool.query(
      `SELECT p.id, p.imagem_url, p.descricao,
              a.id AS autor_id, a.nome AS autor_nome, a.username AS autor_username, a.foto_perfil AS autor_foto
       FROM publicacoes p
       JOIN usuarios a ON a.id = p.autor_id
       WHERE p.id = $1`,
      [publicacaoId]
    );
    if (publicacao.rows.length === 0) {
      return res.status(404).json({
        error: 'PUBLICACAO_NAO_ENCONTRADA',
        message: 'Publicação não encontrada.',
      });
    }
    const p = publicacao.rows[0];

    const remetente = await pool.query('SELECT nome FROM usuarios WHERE id = $1', [usuarioId]);
    const nome = remetente.rows[0]?.nome ?? 'Usuário';

    chatId = await obterOuCriarChat(usuarioId, outroId);

    const inserida = await pool.query(
      `INSERT INTO mensagens (chat_id, user_id, nome, texto, tipo, publicacao_id)
       VALUES ($1, $2, $3, $4, 'publicacao', $5)
       RETURNING *`,
      [chatId, usuarioId, nome, TEXTO_PUBLICACAO_COMPARTILHADA, publicacaoId]
    );

    mensagem = formatMensagem({
      ...inserida.rows[0],
      publicacao_ref_id: p.id,
      publicacao_imagem_url: p.imagem_url,
      publicacao_descricao: p.descricao,
      publicacao_autor_id: p.autor_id,
      publicacao_autor_nome: p.autor_nome,
      publicacao_autor_username: p.autor_username,
      publicacao_autor_foto: p.autor_foto,
    });
  } catch (err) {
    console.error(err);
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
});

/**
 * @swagger
 * /chats/imagem:
 *   post:
 *     summary: Enviar uma foto numa conversa
 *     description: >
 *       Exige que os dois se sigam. Sobe a foto para o Cloudinary (pasta chat, lado maior de até 1600 px),
 *       grava uma mensagem de tipo "imagem" com o texto "Enviou uma foto" (o que o app antigo mostra)
 *       e emite nova_conversa (primeira mensagem), nova_mensagem_em_conversa e nova_mensagem
 *       nos rooms pessoais dos dois participantes. A URL da foto é pública, mas não dá para adivinhar.
 *     tags: [Chat]
 *     requestBody:
 *       required: true
 *       content:
 *         multipart/form-data:
 *           schema:
 *             type: object
 *             required: [outroId, imagem]
 *             properties:
 *               outroId:
 *                 type: string
 *                 format: uuid
 *               imagem:
 *                 type: string
 *                 format: binary
 *                 description: jpeg, png ou webp, até 5MB
 *     responses:
 *       201:
 *         description: >
 *           { "data": mensagem } com tipo "imagem" e
 *           imagem { url, largura, altura }
 *       400:
 *         description: VALIDATION_ERROR (outroId inválido, igual ao próprio usuário ou sem imagem)
 *       401:
 *         description: Token ausente ou inválido
 *       403:
 *         description: SEM_MUTUAL_FOLLOW
 *       413:
 *         description: ARQUIVO_MUITO_GRANDE (acima de 5MB)
 *       415:
 *         description: FORMATO_INVALIDO (não é jpeg, png ou webp)
 */
router.post('/imagem', authMiddleware, upload.single('imagem'), handleMulterError, enviarImagem);

module.exports = router;