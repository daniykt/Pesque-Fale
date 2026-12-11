const pool = require('../../config/database');

const PLATAFORMAS = ['android'];
const TAMANHO_MAXIMO_TOKEN = 4096;

const SQL_REGISTRAR = `
  INSERT INTO dispositivos_push (usuario_id, token, plataforma)
  VALUES ($1, $2, $3)
  ON CONFLICT (token) DO UPDATE
    SET usuario_id = EXCLUDED.usuario_id,
        plataforma = EXCLUDED.plataforma,
        atualizado_em = now()`;

const SQL_REMOVER = 'DELETE FROM dispositivos_push WHERE token = $1 AND usuario_id = $2';

function validarToken(token) {
  if (typeof token !== 'string' || token.trim().length === 0) {
    return { field: 'token', message: 'Informe o token do dispositivo.' };
  }
  if (token.trim().length > TAMANHO_MAXIMO_TOKEN) {
    return { field: 'token', message: `O token pode ter até ${TAMANHO_MAXIMO_TOKEN} caracteres.` };
  }
  return null;
}

function erroValidacao(res, details) {
  return res.status(400).json({ error: 'VALIDATION_ERROR', message: 'Verifique os campos.', details });
}

async function registrarDispositivo(req, res) {
  const { token, plataforma } = req.body ?? {};
  const details = [];
  const erroToken = validarToken(token);
  if (erroToken) details.push(erroToken);
  if (!PLATAFORMAS.includes(plataforma)) {
    details.push({ field: 'plataforma', message: 'Plataforma inválida. Use android.' });
  }
  if (details.length > 0) return erroValidacao(res, details);

  try {
    await pool.query(SQL_REGISTRAR, [req.usuario.id, token.trim(), plataforma]);
    return res.status(204).send();
  } catch (err) {
    if (err.code === '42P01') {
      return res.status(503).json({
        error: 'PUSH_INDISPONIVEL',
        message: 'As notificações no celular ainda não estão disponíveis.',
      });
    }
    console.error('Falha ao registrar o dispositivo de push:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function removerDispositivo(req, res) {
  const { token } = req.body ?? {};
  const erroToken = validarToken(token);
  if (erroToken) return erroValidacao(res, [erroToken]);

  try {
    await pool.query(SQL_REMOVER, [token.trim(), req.usuario.id]);
    return res.status(204).send();
  } catch (err) {
    if (err.code === '42P01') return res.status(204).send();
    console.error('Falha ao remover o dispositivo de push:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

module.exports = { registrarDispositivo, removerDispositivo };
