const pool = require('../../config/database');
const cloudinary = require('../../config/cloudinary');

const TIPOS_VALIDOS = ['pesqueiro', 'rio', 'lago', 'represa', 'mar'];
const LIMITE_PENDENTES = 5;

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

module.exports = { criar, listarMinhas };
