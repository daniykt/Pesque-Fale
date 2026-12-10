const pool = require('../../config/database');
const cloudinary = require('../../config/cloudinary');
const { formatarPonto } = require('../pontos/pontos.controller');

const TIPOS_VALIDOS = ['pesqueiro', 'rio', 'lago', 'represa', 'mar'];
const LIMITE_PENDENTES = 5;
const STATUS_VALIDOS = ['pendente', 'aprovada', 'rejeitada'];
const CONTA_OFICIAL_ID = '69397c7f-3249-451c-98b4-6fb7dda07e3e';
const MOTIVO_MAXIMO = 500;

const NAO_ENCONTRADA = {
  error: 'SUGESTAO_NAO_ENCONTRADA',
  message: 'Sugestão não encontrada.',
};

const JA_MODERADA = {
  error: 'SUGESTAO_JA_MODERADA',
  message: 'Esta sugestão já foi analisada.',
};

const COLUNAS = `id, nome, descricao, latitude, longitude, cidade, estado, tipo, foto_url,
  status, motivo_rejeicao, ponto_id, moderado_em, criado_em`;

function _texto(valor) {
  return typeof valor === 'string' ? valor.trim() : '';
}

function _coordenada(valor, limite) {
  return typeof valor === 'number' && Number.isFinite(valor) && Math.abs(valor) <= limite;
}

function _prefixoFoto() {
  const cloudName = cloudinary.config().cloud_name;
  return cloudName ? `https://res.cloudinary.com/${cloudName}/` : null;
}

function _validar(body) {
  const nome = _texto(body.nome);
  const descricao = _texto(body.descricao);
  const cidade = _texto(body.cidade);
  const estado = _texto(body.estado).toUpperCase();
  const { latitude, longitude, tipo, fotoUrl } = body;

  const details = [];
  if (nome.length < 2 || nome.length > 150) {
    details.push({ campo: 'nome', mensagem: 'Nome deve ter de 2 a 150 caracteres.' });
  }
  if (descricao.length > 1000) {
    details.push({ campo: 'descricao', mensagem: 'Descrição deve ter até 1000 caracteres.' });
  }
  if (!_coordenada(latitude, 90)) {
    details.push({ campo: 'latitude', mensagem: 'Latitude deve ser um número entre -90 e 90.' });
  }
  if (!_coordenada(longitude, 180)) {
    details.push({ campo: 'longitude', mensagem: 'Longitude deve ser um número entre -180 e 180.' });
  }
  if (!cidade || cidade.length > 100) {
    details.push({ campo: 'cidade', mensagem: 'Cidade é obrigatória e deve ter até 100 caracteres.' });
  }
  if (!/^[A-Z]{2}$/.test(estado)) {
    details.push({ campo: 'estado', mensagem: 'Estado deve ter 2 letras (UF).' });
  }
  if (!TIPOS_VALIDOS.includes(tipo)) {
    details.push({ campo: 'tipo', mensagem: `Tipo deve ser: ${TIPOS_VALIDOS.join(', ')}.` });
  }
  if (fotoUrl !== undefined && fotoUrl !== null) {
    const prefixo = _prefixoFoto();
    const valida =
      typeof fotoUrl === 'string' &&
      prefixo !== null &&
      fotoUrl.startsWith(prefixo) &&
      fotoUrl.length <= 500 &&
      !/\s/.test(fotoUrl);
    if (!valida) {
      details.push({ campo: 'fotoUrl', mensagem: 'Envie a foto pelo app antes de sugerir o ponto.' });
    }
  }

  return {
    details,
    valores: {
      nome,
      descricao: descricao || null,
      latitude,
      longitude,
      cidade,
      estado,
      tipo,
      fotoUrl: fotoUrl ?? null,
    },
  };
}

async function criar(req, res) {
  const { details, valores } = _validar(req.body ?? {});
  if (details.length > 0) {
    return res.status(400).json({ error: 'VALIDATION_ERROR', message: 'Verifique os campos.', details });
  }

  try {
    const result = await pool.query(
      `INSERT INTO sugestoes_ponto
         (sugerido_por, nome, descricao, latitude, longitude, cidade, estado, tipo, foto_url)
       SELECT $1::uuid, $2, $3, $4::numeric, $5::numeric, $6, $7, $8, $9
       WHERE (
         SELECT COUNT(*) FROM sugestoes_ponto
         WHERE sugerido_por = $1::uuid AND status = 'pendente'
       ) < $10
       RETURNING ${COLUNAS}`,
      [
        req.usuario.id,
        valores.nome,
        valores.descricao,
        valores.latitude,
        valores.longitude,
        valores.cidade,
        valores.estado,
        valores.tipo,
        valores.fotoUrl,
        LIMITE_PENDENTES,
      ]
    );

    if (result.rows.length === 0) {
      return res.status(409).json({
        error: 'LIMITE_SUGESTOES_PENDENTES',
        message: 'Você já tem 5 sugestões em análise. Aguarde a resposta antes de enviar outra.',
      });
    }

    return res.status(201).json({ data: _format(result.rows[0]) });
  } catch (err) {
    console.error('Falha ao criar a sugestão de ponto:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function listarMinhas(req, res) {
  const usuarioId = req.usuario.id;
  const pagina = Math.max(1, parseInt(req.query.pagina) || 1);
  const porPagina = Math.min(100, Math.max(1, parseInt(req.query.porPagina) || 20));
  const offset = (pagina - 1) * porPagina;

  try {
    const [result, total] = await Promise.all([
      pool.query(
        `SELECT ${COLUNAS}
         FROM sugestoes_ponto
         WHERE sugerido_por = $1
         ORDER BY criado_em DESC, id DESC
         LIMIT $2 OFFSET $3`,
        [usuarioId, porPagina, offset]
      ),
      pool.query('SELECT COUNT(*) FROM sugestoes_ponto WHERE sugerido_por = $1', [usuarioId]),
    ]);

    return res.json({
      data: result.rows.map(_format),
      meta: { total: parseInt(total.rows[0].count), pagina, porPagina },
    });
  } catch (err) {
    console.error('Falha ao listar as sugestões de ponto:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function listarParaModeracao(req, res) {
  const status = req.query.status ?? 'pendente';
  if (!STATUS_VALIDOS.includes(status)) {
    return res.status(400).json({
      error: 'VALIDATION_ERROR',
      message: 'Verifique os campos.',
      details: [{ campo: 'status', mensagem: `Status deve ser: ${STATUS_VALIDOS.join(', ')}.` }],
    });
  }
  const pagina = Math.max(1, parseInt(req.query.pagina) || 1);
  const porPagina = Math.min(100, Math.max(1, parseInt(req.query.porPagina) || 20));
  const offset = (pagina - 1) * porPagina;
  const ordem = status === 'pendente' ? 's.criado_em ASC, s.id ASC' : 's.moderado_em DESC, s.id DESC';

  try {
    const [result, total] = await Promise.all([
      pool.query(
        `SELECT ${COLUNAS.replace(/(\w+)/g, 's.$1')},
                u.id AS autor_id, u.nome AS autor_nome, u.username AS autor_username,
                u.foto_perfil AS autor_foto_perfil
         FROM sugestoes_ponto s
         JOIN usuarios u ON u.id = s.sugerido_por
         WHERE s.status = $1
         ORDER BY ${ordem}
         LIMIT $2 OFFSET $3`,
        [status, porPagina, offset]
      ),
      pool.query('SELECT COUNT(*) FROM sugestoes_ponto WHERE status = $1', [status]),
    ]);

    return res.json({
      data: result.rows.map((s) => ({
        ..._format(s),
        sugeridoPor: {
          id: s.autor_id,
          nome: s.autor_nome,
          username: s.autor_username,
          fotoPerfil: s.autor_foto_perfil,
        },
      })),
      meta: { total: parseInt(total.rows[0].count), pagina, porPagina },
    });
  } catch (err) {
    console.error('Falha ao listar as sugestões para moderação:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function _respostaSemModeracao(res, id) {
  const atual = await pool.query('SELECT status FROM sugestoes_ponto WHERE id = $1', [id]);
  if (atual.rows.length === 0) {
    return res.status(404).json(NAO_ENCONTRADA);
  }
  return res.status(409).json(JA_MODERADA);
}

async function aprovar(req, res) {
  const { id } = req.params;

  try {
    const result = await pool.query(
      `WITH novo AS (
         SELECT gen_random_uuid() AS id
       ),
       sugestao AS (
         UPDATE sugestoes_ponto
         SET status = 'aprovada', moderado_por = $2, moderado_em = now(),
             ponto_id = (SELECT id FROM novo)
         WHERE id = $1 AND status = 'pendente'
         RETURNING ponto_id, nome, descricao, latitude, longitude, cidade, estado, tipo, foto_url
       )
       INSERT INTO pontos_de_pesca
         (id, nome, descricao, latitude, longitude, cidade, estado, tipo, foto_capa, criado_por)
       SELECT ponto_id, nome, descricao, latitude, longitude, cidade, estado, tipo, foto_url, $3
       FROM sugestao
       RETURNING *`,
      [id, req.usuario.id, CONTA_OFICIAL_ID]
    );

    if (result.rows.length === 0) {
      return await _respostaSemModeracao(res, id);
    }

    return res.status(201).json({ data: formatarPonto(result.rows[0]) });
  } catch (err) {
    if (err.code === '22P02') {
      return res.status(404).json(NAO_ENCONTRADA);
    }
    console.error('Falha ao aprovar a sugestão de ponto:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function rejeitar(req, res) {
  const { id } = req.params;
  const { motivo } = req.body ?? {};

  if (motivo !== undefined && motivo !== null && (typeof motivo !== 'string' || motivo.trim().length > MOTIVO_MAXIMO)) {
    return res.status(400).json({
      error: 'VALIDATION_ERROR',
      message: 'Verifique os campos.',
      details: [{ campo: 'motivo', mensagem: `Motivo deve ser um texto de até ${MOTIVO_MAXIMO} caracteres.` }],
    });
  }

  try {
    const result = await pool.query(
      `UPDATE sugestoes_ponto
       SET status = 'rejeitada', motivo_rejeicao = $3, moderado_por = $2, moderado_em = now()
       WHERE id = $1 AND status = 'pendente'
       RETURNING ${COLUNAS}`,
      [id, req.usuario.id, _texto(motivo) || null]
    );

    if (result.rows.length === 0) {
      return await _respostaSemModeracao(res, id);
    }

    return res.json({ data: _format(result.rows[0]) });
  } catch (err) {
    if (err.code === '22P02') {
      return res.status(404).json(NAO_ENCONTRADA);
    }
    console.error('Falha ao rejeitar a sugestão de ponto:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

function _format(s) {
  return {
    id: s.id,
    nome: s.nome,
    descricao: s.descricao,
    latitude: parseFloat(s.latitude),
    longitude: parseFloat(s.longitude),
    cidade: s.cidade,
    estado: s.estado,
    tipo: s.tipo,
    fotoUrl: s.foto_url,
    status: s.status,
    motivoRejeicao: s.motivo_rejeicao,
    pontoId: s.ponto_id,
    moderadoEm: s.moderado_em,
    criadoEm: s.criado_em,
  };
}

module.exports = { criar, listarMinhas, listarParaModeracao, aprovar, rejeitar };
