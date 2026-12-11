const crypto = require('crypto');
const pool = require('../../config/database');
const cloudinary = require('../../config/cloudinary');

const MB = 1024 * 1024;
const TAMANHO_MAXIMO = 100 * MB;
const TAMANHO_REDUCAO_NO_UPLOAD = 40 * MB;
const DURACAO_MAXIMA = 30;
const VIDEOS_POR_DIA = 3;
const VIDEOS_POR_MES_PADRAO = 50;
const VALIDADE_ASSINATURA_SEGUNDOS = 3600;
const FORMATOS = 'mp4,mov,webm';
const TRANSFORMACAO_ENTRADA = 'c_limit,w_1280,h_1280,q_auto';

const SQL_RESERVAR = `
  WITH contagem AS (
    SELECT
      (SELECT COUNT(*)::int FROM uploads_video
        WHERE usuario_id = $1 AND criado_em > now() - interval '24 hours') AS do_usuario,
      (SELECT COUNT(*)::int FROM uploads_video
        WHERE criado_em > now() - interval '30 days') AS do_mes
  ),
  nova AS (
    INSERT INTO uploads_video (usuario_id, public_id)
    SELECT $1, $2 FROM contagem
    WHERE contagem.do_usuario < $3 AND contagem.do_mes < $4
    RETURNING id
  )
  SELECT contagem.do_usuario, contagem.do_mes, (SELECT COUNT(*)::int FROM nova) AS reservado
  FROM contagem`;

function videosPorMes() {
  const valor = process.env.VIDEOS_POR_MES;
  if (valor === undefined || !/^\d+$/.test(valor.trim())) return VIDEOS_POR_MES_PADRAO;
  return parseInt(valor, 10);
}

function credenciais() {
  const { cloud_name: cloudName, api_key: apiKey, api_secret: apiSecret } = cloudinary.config();
  if (!cloudName || !apiKey || !apiSecret) return null;
  return { cloudName, apiKey, apiSecret };
}

function indisponivel(res) {
  return res.status(503).json({
    error: 'VIDEOS_INDISPONIVEIS',
    message: 'Os vídeos ainda não estão disponíveis.',
  });
}

async function assinarUpload(req, res) {
  const { tamanho } = req.body ?? {};
  if (!Number.isInteger(tamanho) || tamanho <= 0) {
    return res.status(400).json({
      error: 'VALIDATION_ERROR',
      message: 'Dados inválidos.',
      details: [{ field: 'tamanho', message: 'Informe o tamanho do vídeo em bytes.' }],
    });
  }
  if (tamanho > TAMANHO_MAXIMO) {
    return res.status(413).json({
      error: 'VIDEO_MUITO_GRANDE',
      message: 'O vídeo deve ter no máximo 100 MB.',
    });
  }

  const cred = credenciais();
  if (!cred) return indisponivel(res);

  const publicId = `videos/${req.usuario.id}/${crypto.randomUUID()}`;
  const tetoMensal = videosPorMes();

  let reserva;
  try {
    const result = await pool.query(SQL_RESERVAR, [req.usuario.id, publicId, VIDEOS_POR_DIA, tetoMensal]);
    reserva = result.rows[0];
  } catch (err) {
    if (err.code === '42P01') return indisponivel(res);
    console.error('Falha ao reservar o upload de vídeo:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }

  if (reserva.reservado !== 1) {
    if (reserva.do_mes >= tetoMensal) {
      return res.status(409).json({
        error: 'LIMITE_VIDEOS_MENSAL',
        message: 'Os vídeos estão temporariamente indisponíveis. Tente de novo mais tarde.',
      });
    }
    return res.status(409).json({
      error: 'LIMITE_VIDEOS_DIARIO',
      message: 'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
    });
  }

  const timestamp = Math.floor(Date.now() / 1000);
  const assinados = {
    allowed_formats: FORMATOS,
    overwrite: 'false',
    public_id: publicId,
    timestamp,
  };
  if (tamanho <= TAMANHO_REDUCAO_NO_UPLOAD) {
    assinados.transformation = TRANSFORMACAO_ENTRADA;
    assinados.format = 'mp4';
  }
  const signature = cloudinary.utils.api_sign_request(assinados, cred.apiSecret);

  return res.status(201).json({
    data: {
      uploadUrl: `https://api.cloudinary.com/v1_1/${cred.cloudName}/video/upload`,
      campos: { ...assinados, timestamp: String(timestamp), api_key: cred.apiKey, signature },
      publicId,
      expiraEm: new Date((timestamp + VALIDADE_ASSINATURA_SEGUNDOS) * 1000).toISOString(),
      reduzidoNoUpload: tamanho <= TAMANHO_REDUCAO_NO_UPLOAD,
      duracaoMaxima: DURACAO_MAXIMA,
      tamanhoMaximo: TAMANHO_MAXIMO,
    },
  });
}

module.exports = {
  assinarUpload,
  TAMANHO_MAXIMO,
  TAMANHO_REDUCAO_NO_UPLOAD,
  DURACAO_MAXIMA,
  TRANSFORMACAO_ENTRADA,
};
