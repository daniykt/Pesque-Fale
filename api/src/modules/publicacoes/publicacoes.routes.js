const { Router } = require('express');
const { listarPorUsuario, listar, criar, buscarPorId, deletar } = require('./publicacoes.controller');
const authMiddleware = require('../../middlewares/auth.middleware');
const authOpcional = require('../../middlewares/auth-opcional.middleware');

const router = Router();

/**
 * @swagger
 * /publicacoes:
 *   get:
 *     summary: Feed de publicações
 *     tags: [Publicações]
 *     security: []
 *     parameters:
 *       - in: query
 *         name: seguindo
 *         schema:
 *           type: boolean
 *         description: true para ver só publicações de quem você segue
 *       - in: query
 *         name: tipo
 *         schema:
 *           type: string
 *           enum: [video]
 *         description: video para listar só publicações de vídeo (página de vídeos). Combina com seguindo.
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
 *     responses:
 *       200:
 *         description: >-
 *           Lista paginada de publicações. Publicações de vídeo vêm com
 *           videoUrl, videoDuracao, videoLargura e videoAltura preenchidos e a
 *           capa do vídeo em imagemUrl; nas de foto esses campos são null.
 *       400:
 *         description: tipo diferente de video (VALIDATION_ERROR)
 *       503:
 *         description: tipo=video sem a migration 014 (VIDEOS_INDISPONIVEIS)
 */
router.get('/', authOpcional, listar);

/**
 * @swagger
 * /publicacoes/{id}:
 *   get:
 *     summary: Buscar publicação por ID
 *     description: >-
 *       Rota pública com autenticação opcional. Devolve a publicação no mesmo
 *       formato do feed (GET /publicacoes), com os dados do autor. Com token,
 *       jaCurtiu diz se o usuário logado curtiu; sem token (ou com token
 *       inválido), jaCurtiu vem false e não há 401. O email do autor nunca é
 *       devolvido.
 *     tags: [Publicações]
 *     security:
 *       - {}
 *       - bearerAuth: []
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Publicação encontrada, no mesmo formato do feed.
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data:
 *                   type: object
 *                   properties:
 *                     id:
 *                       type: string
 *                     autorId:
 *                       type: string
 *                     autorNome:
 *                       type: string
 *                       example: Ana Pescadora
 *                     autorUsername:
 *                       type: string
 *                       nullable: true
 *                       example: ana_pesca
 *                     autorFoto:
 *                       type: string
 *                       nullable: true
 *                       example: https://res.cloudinary.com/...
 *                     pontoId:
 *                       type: string
 *                       nullable: true
 *                     descricao:
 *                       type: string
 *                       nullable: true
 *                     imagemUrl:
 *                       type: string
 *                       nullable: true
 *                     localTexto:
 *                       type: string
 *                       nullable: true
 *                     avaliacaoNota:
 *                       type: number
 *                       nullable: true
 *                     tags:
 *                       type: array
 *                       items:
 *                         type: string
 *                     curtidasCount:
 *                       type: integer
 *                       example: 3
 *                     comentariosCount:
 *                       type: integer
 *                       example: 1
 *                     jaCurtiu:
 *                       type: boolean
 *                       description: false quando não autenticado.
 *                       example: true
 *                     videoUrl:
 *                       type: string
 *                       nullable: true
 *                       description: Endereço de entrega do vídeo (mp4). Null em publicação de foto; a capa fica em imagemUrl.
 *                     videoDuracao:
 *                       type: number
 *                       nullable: true
 *                       example: 12.4
 *                     videoLargura:
 *                       type: integer
 *                       nullable: true
 *                       example: 720
 *                     videoAltura:
 *                       type: integer
 *                       nullable: true
 *                       example: 1280
 *                     criadoEm:
 *                       type: string
 *                       format: date-time
 *                     atualizadoEm:
 *                       type: string
 *                       format: date-time
 *       404:
 *         description: Publicação não encontrada (PUBLICACAO_NAO_ENCONTRADA)
 *   delete:
 *     summary: Deletar publicação (só o autor)
 *     description: Se a publicação for de vídeo, o vídeo também é apagado no Cloudinary.
 *     tags: [Publicações]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       204:
 *         description: Publicação deletada
 *       403:
 *         description: Sem permissão
 */
router.get('/:id', authOpcional, buscarPorId);
router.delete('/:id', authMiddleware, deletar);

/**
 * @swagger
 * /publicacoes:
 *   post:
 *     summary: Criar publicação
 *     description: >-
 *       Publicação de foto (imagemUrl) ou de vídeo (videoUrl), nunca as duas.
 *       Para vídeo, envie o secure_url devolvido pelo Cloudinary depois do
 *       upload assinado por POST /publicacoes/videos/assinatura. A API confere
 *       no Cloudinary o dono, o tipo, a duração (até 30 s) e o tamanho (até
 *       100 MB); se passar do limite, apaga o vídeo e responde 422. A capa do
 *       vídeo (primeiro quadro) vai em imagemUrl, para apps que não tocam vídeo.
 *     tags: [Publicações]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               descricao:
 *                 type: string
 *                 example: Pescaria incrível hoje!
 *               imagemUrl:
 *                 type: string
 *                 example: https://res.cloudinary.com/...
 *               videoUrl:
 *                 type: string
 *                 description: secure_url do vídeo enviado com a assinatura da API.
 *                 example: https://res.cloudinary.com/<cloud>/video/upload/v1765000000/videos/<usuarioId>/<uuid>.mp4
 *               localTexto:
 *                 type: string
 *                 example: Lago Azul, Matão-SP
 *               avaliacaoNota:
 *                 type: number
 *                 example: 4.5
 *               pontoId:
 *                 type: string
 *                 example: uuid-opcional
 *               tags:
 *                 type: array
 *                 items:
 *                   type: string
 *                 example: ["tucunaré", "família"]
 *     responses:
 *       201:
 *         description: Publicação criada, no mesmo formato do GET /publicacoes (com os dados do autor).
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data:
 *                   type: object
 *                   properties:
 *                     id:
 *                       type: string
 *                     autorId:
 *                       type: string
 *                     autorNome:
 *                       type: string
 *                       example: Ana Pescadora
 *                     autorUsername:
 *                       type: string
 *                       nullable: true
 *                       example: ana_pesca
 *                     autorFoto:
 *                       type: string
 *                       nullable: true
 *                       example: https://res.cloudinary.com/...
 *                     pontoId:
 *                       type: string
 *                       nullable: true
 *                     descricao:
 *                       type: string
 *                       nullable: true
 *                     imagemUrl:
 *                       type: string
 *                       nullable: true
 *                     localTexto:
 *                       type: string
 *                       nullable: true
 *                     avaliacaoNota:
 *                       type: number
 *                       nullable: true
 *                     tags:
 *                       type: array
 *                       items:
 *                         type: string
 *                     curtidasCount:
 *                       type: integer
 *                       example: 0
 *                     comentariosCount:
 *                       type: integer
 *                       example: 0
 *                     jaCurtiu:
 *                       type: boolean
 *                       example: false
 *                     videoUrl:
 *                       type: string
 *                       nullable: true
 *                       description: Endereço de entrega do vídeo (mp4, lado maior até 1280 px). Null em publicação de foto.
 *                     videoDuracao:
 *                       type: number
 *                       nullable: true
 *                       example: 12.4
 *                     videoLargura:
 *                       type: integer
 *                       nullable: true
 *                       example: 720
 *                     videoAltura:
 *                       type: integer
 *                       nullable: true
 *                       example: 1280
 *                     criadoEm:
 *                       type: string
 *                       format: date-time
 *                     atualizadoEm:
 *                       type: string
 *                       format: date-time
 *       400:
 *         description: >-
 *           Corpo contém imagem em base64 (BASE64_NAO_PERMITIDO; use POST /publicacoes/imagens),
 *           ou VALIDATION_ERROR (videoUrl fora do Cloudinary do projeto, ou foto e vídeo juntos).
 *       403:
 *         description: O vídeo pertence a outra pessoa (FORBIDDEN).
 *       409:
 *         description: Este vídeo já foi publicado (VIDEO_JA_PUBLICADO).
 *       413:
 *         description: Corpo maior que o limite do parser JSON (PAYLOAD_MUITO_GRANDE).
 *       422:
 *         description: >-
 *           VIDEO_INVALIDO (sem reserva, upload não concluído ou arquivo que não é vídeo),
 *           VIDEO_MUITO_LONGO (mais de 30 s) ou VIDEO_MUITO_GRANDE (mais de 100 MB).
 *       503:
 *         description: >-
 *           VIDEOS_INDISPONIVEIS (sem a migration 014 ou sem o Cloudinary configurado)
 *           ou VIDEO_NAO_CONFERIDO (o Cloudinary não respondeu).
 */
router.post('/', authMiddleware, criar);

module.exports = router;