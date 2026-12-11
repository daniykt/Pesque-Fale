const { Router } = require('express');
const authMiddleware = require('../../middlewares/auth.middleware');
const { assinarUpload } = require('./videos.controller');

const router = Router();

/**
 * @swagger
 * /publicacoes/videos/assinatura:
 *   post:
 *     summary: Assinar o envio de um vídeo direto do app para o Cloudinary
 *     description: >-
 *       Reserva um upload de vídeo e devolve os campos assinados para o app
 *       enviar o arquivo direto ao Cloudinary (o vídeo não passa pela API).
 *       Cada assinatura vale para um único public_id
 *       (videos/<usuarioId>/<uuid>), só aceita mp4, mov ou webm e expira em
 *       1 hora. Vídeos de até 40 MB são guardados já reduzidos (lado maior de
 *       1280 px, em mp4); acima disso, até 100 MB, o original é guardado.
 *       Limites: 3 assinaturas por pessoa a cada 24 horas e um teto de
 *       assinaturas para todo o app nos últimos 30 dias (variável
 *       VIDEOS_POR_MES, padrão 50), que protege a cota do Cloudinary usada
 *       também pelas fotos. Para reenviar após uma falha, use a mesma
 *       assinatura enquanto ela valer.
 *     tags: [Upload]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [tamanho]
 *             properties:
 *               tamanho:
 *                 type: integer
 *                 minimum: 1
 *                 maximum: 104857600
 *                 description: Tamanho do arquivo em bytes.
 *     responses:
 *       201:
 *         description: Upload reservado e assinado
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data:
 *                   type: object
 *                   properties:
 *                     uploadUrl:
 *                       type: string
 *                       example: https://api.cloudinary.com/v1_1/<cloud>/video/upload
 *                     campos:
 *                       type: object
 *                       description: >-
 *                         Campos do formulário multipart, enviados como estão,
 *                         junto com o arquivo no campo file.
 *                       additionalProperties:
 *                         type: string
 *                     publicId:
 *                       type: string
 *                       example: videos/7d2c.../0b8f...
 *                     expiraEm:
 *                       type: string
 *                       format: date-time
 *                     reduzidoNoUpload:
 *                       type: boolean
 *                     duracaoMaxima:
 *                       type: integer
 *                       example: 30
 *                     tamanhoMaximo:
 *                       type: integer
 *                       example: 104857600
 *       400:
 *         description: Tamanho ausente ou inválido
 *       401:
 *         description: Sem login
 *       409:
 *         description: >-
 *           LIMITE_VIDEOS_DIARIO (3 vídeos nas últimas 24 horas) ou
 *           LIMITE_VIDEOS_MENSAL (teto do app nos últimos 30 dias)
 *       413:
 *         description: Vídeo maior que 100 MB
 *       503:
 *         description: Vídeos indisponíveis (Cloudinary sem configuração ou banco sem a migration 014)
 */
router.post('/assinatura', authMiddleware, assinarUpload);

module.exports = router;
