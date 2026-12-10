const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const pool = require('../../config/database');

const VALIDADE_REFRESH_TOKEN = '30 days';

function gerarRefreshToken() {
  return crypto.randomBytes(32).toString('base64url');
}

function hashRefreshToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

function gerarAccessToken(usuario) {
  return jwt.sign(
    { id: usuario.id, email: usuario.email },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN }
  );
}

async function emitirRefreshToken(usuarioId) {
  const refreshToken = gerarRefreshToken();
  await pool.query(
    `INSERT INTO refresh_tokens (usuario_id, token_hash, expira_em)
     VALUES ($1, $2, now() + $3::interval)`,
    [usuarioId, hashRefreshToken(refreshToken), VALIDADE_REFRESH_TOKEN]
  );
  return refreshToken;
}

async function trocarRefreshToken(refreshToken) {
  const novoRefreshToken = gerarRefreshToken();
  const result = await pool.query(
    `WITH antigo AS (
       UPDATE refresh_tokens
       SET revogado_em = now()
       WHERE token_hash = $1 AND revogado_em IS NULL AND expira_em > now()
       RETURNING usuario_id
     ),
     novo AS (
       INSERT INTO refresh_tokens (usuario_id, token_hash, expira_em)
       SELECT usuario_id, $2, now() + $3::interval FROM antigo
       RETURNING usuario_id
     )
     SELECT u.id, u.email FROM novo JOIN usuarios u ON u.id = novo.usuario_id`,
    [hashRefreshToken(refreshToken), hashRefreshToken(novoRefreshToken), VALIDADE_REFRESH_TOKEN]
  );

  const usuario = result.rows[0];
  if (!usuario) return null;

  return { access_token: gerarAccessToken(usuario), refresh_token: novoRefreshToken };
}

async function revogarRefreshToken(refreshToken) {
  await pool.query(
    `UPDATE refresh_tokens SET revogado_em = now()
     WHERE token_hash = $1 AND revogado_em IS NULL`,
    [hashRefreshToken(refreshToken)]
  );
}

module.exports = { gerarAccessToken, emitirRefreshToken, trocarRefreshToken, revogarRefreshToken };
