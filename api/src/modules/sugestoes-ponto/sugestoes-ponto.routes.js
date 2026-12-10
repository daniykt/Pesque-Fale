const { Router } = require('express');
const {
  criar,
  listarMinhas,
  listarParaModeracao,
  aprovar,
  rejeitar,
} = require('./sugestoes-ponto.controller');
const authMiddleware = require('../../middlewares/auth.middleware');
const exigirAdmin = require('../../middlewares/exigir-admin.middleware');

const router = Router();

/**
 * @swagger
 * /sugestoes-ponto:
 *   post:
 *     summary: Sugerir um ponto de pesca
 *     description: >-
 *       A sugestão fica pendente até um admin aprovar ou rejeitar. Cada pessoa
 *       pode ter até 5 sugestões pendentes. A foto é opcional: o app sobe a
 *       imagem em POST /publicacoes/imagens e manda a URL devolvida.
 *     tags: [Sugestões de ponto]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [nome, latitude, longitude, cidade, estado, tipo]
 *             properties:
 *               nome:
 *                 type: string
 *                 minLength: 2
 *                 maxLength: 150
 *                 example: Prainha do Rio Mogi
 *               descricao:
 *                 type: string
 *                 maxLength: 1000
 *               latitude:
 *                 type: number
 *                 minimum: -90
 *                 maximum: 90
 *                 example: -21.6082
 *               longitude:
 *                 type: number
 *                 minimum: -180
 *                 maximum: 180
 *                 example: -48.3658
 *               cidade:
 *                 type: string
 *                 maxLength: 100
 *                 example: Matão
 *               estado:
 *                 type: string
 *                 example: SP
 *               tipo:
 *                 type: string
 *                 enum: [pesqueiro, rio, lago, represa, mar]
 *               fotoUrl:
 *                 type: string
 *                 description: URL do Cloudinary do projeto, vinda de POST /publicacoes/imagens
 *     responses:
 *       201:
 *         description: >-
 *           Sugestão criada com status pendente. { data: { id, nome, descricao,
 *           latitude, longitude, cidade, estado, tipo, fotoUrl, status,
 *           motivoRejeicao, pontoId, moderadoEm, criadoEm } }
 *       400:
 *         description: VALIDATION_ERROR, com details por campo
 *       401:
 *         description: Token inválido
 *       409:
 *         description: LIMITE_SUGESTOES_PENDENTES; já há 5 sugestões em análise
 */
router.post('/', authMiddleware, criar);

/**
 * @swagger
 * /sugestoes-ponto/minhas:
 *   get:
 *     summary: Listar as próprias sugestões de ponto
 *     description: >-
 *       Mais recentes primeiro, com o status (pendente, aprovada ou
 *       rejeitada), o motivo da rejeição e o pontoId quando aprovada.
 *     tags: [Sugestões de ponto]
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
 *         description: Lista paginada, com meta { total, pagina, porPagina }
 *       401:
 *         description: Token inválido
 */
router.get('/minhas', authMiddleware, listarMinhas);

/**
 * @swagger
 * /sugestoes-ponto:
 *   get:
 *     summary: Fila de sugestões de ponto (só admin)
 *     description: >-
 *       Pendentes vêm das mais antigas para as mais novas; aprovadas e
 *       rejeitadas, das moderadas mais recentemente. Cada item traz
 *       sugeridoPor { id, nome, username, fotoPerfil }, sem email.
 *     tags: [Sugestões de ponto]
 *     parameters:
 *       - in: query
 *         name: status
 *         schema:
 *           type: string
 *           enum: [pendente, aprovada, rejeitada]
 *           default: pendente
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
 *         description: Lista paginada, com meta { total, pagina, porPagina }
 *       400:
 *         description: VALIDATION_ERROR; status desconhecido
 *       401:
 *         description: Token inválido
 *       403:
 *         description: SEM_PERMISSAO; a conta não é admin
 */
router.get('/', authMiddleware, exigirAdmin, listarParaModeracao);

/**
 * @swagger
 * /sugestoes-ponto/{id}/aprovar:
 *   post:
 *     summary: Aprovar uma sugestão de ponto (só admin)
 *     description: >-
 *       Num único comando, marca a sugestão como aprovada, cria o ponto em
 *       pontos_de_pesca (com a conta oficial como criadora e a foto como
 *       fotoCapa) e grava o pontoId na sugestão.
 *     tags: [Sugestões de ponto]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     responses:
 *       201:
 *         description: Ponto criado, no mesmo formato de GET /pontos/{id}
 *       401:
 *         description: Token inválido
 *       403:
 *         description: SEM_PERMISSAO; a conta não é admin
 *       404:
 *         description: SUGESTAO_NAO_ENCONTRADA
 *       409:
 *         description: SUGESTAO_JA_MODERADA; já foi aprovada ou rejeitada
 */
router.post('/:id/aprovar', authMiddleware, exigirAdmin, aprovar);

/**
 * @swagger
 * /sugestoes-ponto/{id}/rejeitar:
 *   post:
 *     summary: Rejeitar uma sugestão de ponto (só admin)
 *     tags: [Sugestões de ponto]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *           format: uuid
 *     requestBody:
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               motivo:
 *                 type: string
 *                 maxLength: 500
 *                 description: Opcional; quem sugeriu vê o motivo em /sugestoes-ponto/minhas
 *     responses:
 *       200:
 *         description: Sugestão rejeitada, no mesmo formato de /sugestoes-ponto/minhas
 *       400:
 *         description: VALIDATION_ERROR; motivo com mais de 500 caracteres
 *       401:
 *         description: Token inválido
 *       403:
 *         description: SEM_PERMISSAO; a conta não é admin
 *       404:
 *         description: SUGESTAO_NAO_ENCONTRADA
 *       409:
 *         description: SUGESTAO_JA_MODERADA; já foi aprovada ou rejeitada
 */
router.post('/:id/rejeitar', authMiddleware, exigirAdmin, rejeitar);

module.exports = router;
