const pool = require('../../config/database');
const cloudinary = require('../../config/cloudinary');

const MB = 1024 * 1024;
const TAMANHO_MAXIMO = 100 * MB;
const TAMANHO_REDUZIDO = 40 * MB;
const DURACAO_TOLERADA = 30.5;
const LADO_MAXIMO = 1280;
const FORMATOS = ['mp4', 'mov', 'webm'];
const TRANSFORMACAO_ENTREGA = 'c_limit,w_1280,h_1280,q_auto,f_mp4';
const UUID = '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}';
const CAMINHO = new RegExp(`^(?:v\\d+/)?(videos/(${UUID})/${UUID})\\.(?:mp4|mov|webm)$`, 'i');

const erro = (status, error, message, details) => ({
  erro: { status, body: details ? { error, message, details } : { error, message } },
});

const naoConferido = () =>
  erro(503, 'VIDEO_NAO_CONFERIDO', 'Não foi possível conferir o vídeo agora. Tente de novo em instantes.');

function _prefixo(cloudName) {
  return `https://res.cloudinary.com/${cloudName}/video/upload/`;
}

function _caminho(videoUrl, cloudName) {
  if (typeof videoUrl !== 'string') return null;
  const prefixo = _prefixo(cloudName);
  if (!videoUrl.startsWith(prefixo)) return null;
  const m = videoUrl.slice(prefixo.length).match(CAMINHO);
  return m ? { publicId: m[1], dono: m[2].toLowerCase() } : null;
}

function _duracao(recurso) {
  const valor = recurso.duration ?? recurso.video_metadata?.format?.duration;
  const numero = Number(valor);
  return Number.isFinite(numero) && numero > 0 ? numero : null;
}

function _codigoCloudinary(err) {
  return err?.error?.http_code ?? err?.http_code;
}

function _mensagemCloudinary(err) {
  return err?.error?.message ?? err?.message;
}

async function apagarVideo(publicId) {
  try {
    await cloudinary.uploader.destroy(publicId, { resource_type: 'video', invalidate: true });
  } catch (err) {
    console.error('Falha ao apagar o vídeo no Cloudinary:', _codigoCloudinary(err), _mensagemCloudinary(err));
  }
}

async function prepararVideo(usuarioId, videoUrl) {
  const cloudName = cloudinary.config().cloud_name;
  if (!cloudName) {
    return erro(503, 'VIDEOS_INDISPONIVEIS', 'Os vídeos ainda não estão disponíveis.');
  }

  const caminho = _caminho(videoUrl, cloudName);
  if (!caminho) {
    return erro(400, 'VALIDATION_ERROR', 'Dados inválidos.', [
      { field: 'videoUrl', message: 'Envie o endereço do vídeo devolvido pelo Cloudinary.' },
    ]);
  }
  if (caminho.dono !== String(usuarioId).toLowerCase()) {
    return erro(403, 'FORBIDDEN', 'Este vídeo pertence a outra pessoa.');
  }
  const { publicId } = caminho;

  try {
    const reserva = await pool.query(
      'SELECT 1 FROM uploads_video WHERE public_id = $1 AND usuario_id = $2',
      [publicId, usuarioId]
    );
    if (reserva.rows.length === 0) {
      return erro(422, 'VIDEO_INVALIDO', 'Vídeo não encontrado. Envie o vídeo de novo.');
    }
  } catch (err) {
    if (err.code === '42P01') {
      return erro(503, 'VIDEOS_INDISPONIVEIS', 'Os vídeos ainda não estão disponíveis.');
    }
    throw err;
  }

  let recurso;
  try {
    recurso = await cloudinary.api.resource(publicId, { resource_type: 'video', media_metadata: true });
  } catch (err) {
    if (_codigoCloudinary(err) === 404) {
      return erro(422, 'VIDEO_INVALIDO', 'O envio do vídeo não terminou. Envie o vídeo de novo.');
    }
    console.error('Falha ao conferir o vídeo no Cloudinary:', _codigoCloudinary(err), _mensagemCloudinary(err));
    return naoConferido();
  }

  const largura = Number(recurso.width);
  const altura = Number(recurso.height);
  const formato = String(recurso.format ?? '').toLowerCase();
  const valido =
    recurso.resource_type === 'video' &&
    FORMATOS.includes(formato) &&
    Number.isInteger(largura) && largura > 0 &&
    Number.isInteger(altura) && altura > 0;
  if (!valido) {
    await apagarVideo(publicId);
    return erro(422, 'VIDEO_INVALIDO', 'O arquivo enviado não é um vídeo válido.');
  }

  const duracaoReal = _duracao(recurso);
  if (duracaoReal === null) {
    console.error('Falha ao conferir o vídeo no Cloudinary:', 'SEM_DURACAO', 'a resposta não trouxe a duração');
    return naoConferido();
  }
  const duracao = Math.round(duracaoReal * 10) / 10;
  if (duracao > DURACAO_TOLERADA) {
    await apagarVideo(publicId);
    return erro(422, 'VIDEO_MUITO_LONGO', 'O vídeo deve ter no máximo 30 segundos.');
  }

  const bytes = Number(recurso.bytes);
  if (!Number.isFinite(bytes) || bytes > TAMANHO_MAXIMO) {
    await apagarVideo(publicId);
    return erro(422, 'VIDEO_MUITO_GRANDE', 'O vídeo deve ter no máximo 100 MB.');
  }

  const versao = Number.isInteger(Number(recurso.version)) ? `v${recurso.version}/` : '';
  const ladoMaior = Math.max(largura, altura);
  const reduzido = formato === 'mp4' && bytes <= TAMANHO_REDUZIDO && ladoMaior <= LADO_MAXIMO;
  const escala = Math.min(1, LADO_MAXIMO / ladoMaior);
  const base = _prefixo(cloudName);

  return {
    video: {
      publicId,
      videoUrl: reduzido
        ? `${base}${versao}${publicId}.mp4`
        : `${base}${TRANSFORMACAO_ENTREGA}/${versao}${publicId}.mp4`,
      capaUrl: `${base}so_0/${versao}${publicId}.jpg`,
      duracao,
      largura: Math.max(1, Math.round(largura * escala)),
      altura: Math.max(1, Math.round(altura * escala)),
    },
  };
}

module.exports = { prepararVideo, apagarVideo };
