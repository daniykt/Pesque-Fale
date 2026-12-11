const pool = require('../config/database');

const SEM_PERMISSAO = {
  error: 'SEM_PERMISSAO',
  message: 'Só administradores podem fazer isso.',
};

async function exigirAdmin(req, res, next) {
  try {
    const result = await pool.query('SELECT role FROM usuarios WHERE id = $1', [req.usuario.id]);
    if (result.rows[0]?.role !== 'admin') {
      return res.status(403).json(SEM_PERMISSAO);
    }
    return next();
  } catch (err) {
    if (err.code === '42703' || err.code === '22P02') {
      return res.status(403).json(SEM_PERMISSAO);
    }
    console.error('Falha ao verificar o papel do usuário:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

module.exports = exigirAdmin;
