const { Router } = require('express');
const { cadastro, login, refresh, logout } = require('./auth.controller');

const router = Router();

/**
 * @swagger
 * /auth/cadastro:
 *   post:
 *     summary: Cadastro de novo usuário
 *     tags: [Auth]
 *     security: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [nome, email, senha, confirmarSenha]
 *             properties:
 *               nome:
 *                 type: string
 *                 example: João Vítor
 *               email:
 *                 type: string
 *                 example: joao@email.com
 *               senha:
 *                 type: string
 *                 example: "123456"
 *               confirmarSenha:
 *                 type: string
 *                 example: "123456"
 *     responses:
 *       201:
 *         description: Cadastro realizado com sucesso. Devolve access_token (24 h), refresh_token (30 dias) e usuario.
 *         content:
 *           application/json:
 *             schema:
 *               $ref: '#/components/schemas/SessaoAuth'
 *       400:
 *         description: Validação falhou
 *       409:
 *         description: Email já cadastrado
 */
router.post('/cadastro', cadastro);

/**
 * @swagger
 * /auth/login:
 *   post:
 *     summary: Login de usuário
 *     tags: [Auth]
 *     security: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, senha]
 *             properties:
 *               email:
 *                 type: string
 *                 example: joao@email.com
 *               senha:
 *                 type: string
 *                 example: "123456"
 *     responses:
 *       200:
 *         description: Login realizado com sucesso. Devolve access_token (24 h), refresh_token (30 dias) e usuario.
 *         content:
 *           application/json:
 *             schema:
 *               $ref: '#/components/schemas/SessaoAuth'
 *       401:
 *         description: Credenciais inválidas
 */
router.post('/login', login);

/**
 * @swagger
 * components:
 *   schemas:
 *     SessaoAuth:
 *       type: object
 *       properties:
 *         data:
 *           type: object
 *           properties:
 *             access_token:
 *               type: string
 *             refresh_token:
 *               type: string
 *               description: Válido por 30 dias e de uso único; cada renovação devolve um novo. Ausente quando não pôde ser emitido; a sessão vale só pelas 24 h do access_token.
 *             usuario:
 *               type: object
 *               description: Dados do próprio usuário, com o role (usuario ou admin; usuario quando a coluna ainda não existe).
 */

/**
 * @swagger
 * /auth/refresh:
 *   post:
 *     summary: Renova a sessão trocando o refresh token por um par novo
 *     description: O refresh token enviado é revogado e não pode ser usado de novo.
 *     tags: [Auth]
 *     security: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [refresh_token]
 *             properties:
 *               refresh_token:
 *                 type: string
 *     responses:
 *       200:
 *         description: Sessão renovada
 *         content:
 *           application/json:
 *             schema:
 *               type: object
 *               properties:
 *                 data:
 *                   type: object
 *                   properties:
 *                     access_token:
 *                       type: string
 *                     refresh_token:
 *                       type: string
 *       400:
 *         description: refresh_token ausente (VALIDATION_ERROR)
 *       401:
 *         description: Refresh token inválido, expirado ou já usado (REFRESH_TOKEN_INVALIDO)
 */
router.post('/refresh', refresh);

/**
 * @swagger
 * /auth/logout:
 *   post:
 *     summary: Encerra a sessão revogando o refresh token
 *     description: Idempotente. Responde 204 também quando o token não existe, expirou ou já foi revogado. O access_token continua válido até expirar.
 *     tags: [Auth]
 *     security: []
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [refresh_token]
 *             properties:
 *               refresh_token:
 *                 type: string
 *     responses:
 *       204:
 *         description: Refresh token revogado (ou já não estava ativo)
 *       400:
 *         description: refresh_token ausente (VALIDATION_ERROR)
 */
router.post('/logout', logout);

module.exports = router;