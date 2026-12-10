const { Router } = require('express');
const { criar, listarMinhas } = require('./sugestoes-ponto.controller');
const authMiddleware = require('../../middlewares/auth.middleware');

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

module.exports = router;
