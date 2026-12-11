const pool = require('../../config/database');
const { emitToUser, emitToFeed } = require('../../config/socket-emitter');
const { prepararVideo, apagarVideo } = require('../videos/videos.service');

// Mesmo formato do feed: colunas da publicação + autor por JOIN. Só nome,
// username e foto do autor; o email nunca entra aqui.
const COLUNAS_PUBLICACAO = `p.id, p.autor_id, p.ponto_id, p.descricao, p.imagem_url, p.local_texto,
                p.avaliacao_nota, p.tags, p.curtidas_count, p.comentarios_count, p.criado_em, p.atualizado_em,
                to_jsonb(p) ->> 'video_url' AS video_url, to_jsonb(p) ->> 'video_duracao' AS video_duracao,
                to_jsonb(p) ->> 'video_largura' AS video_largura, to_jsonb(p) ->> 'video_altura' AS video_altura,
                u.nome AS autor_nome, u.username AS autor_username, u.foto_perfil AS autor_foto`;

const FROM_PUBLICACAO = 'FROM publicacoes p JOIN usuarios u ON u.id = p.autor_id';

// jaCurtiu na mesma query. Sem usuário logado, FALSE e nenhum parâmetro extra.
function _jaCurtiuSelect(usuarioId, indiceParam) {
  if (!usuarioId) return { sql: ', FALSE AS ja_curtiu', values: [] };
  return {
    sql: `, EXISTS (SELECT 1 FROM curtidas c WHERE c.publicacao_id = p.id AND c.usuario_id = $${indiceParam}) AS ja_curtiu`,
    values: [usuarioId],
  };
}

async function listarPorUsuario(req, res) {
  const { id } = req.params;
  const pagina = Math.max(1, parseInt(req.query.pagina) || 1);
  const porPagina = Math.min(48, Math.max(1, parseInt(req.query.porPagina) || 12));
  const offset = (pagina - 1) * porPagina;
  const jaCurtiu = _jaCurtiuSelect(req.usuario?.id ?? null, 2);
  const i = 2 + jaCurtiu.values.length;

  try {
    const usuarioExiste = await pool.query('SELECT id FROM usuarios WHERE id = $1', [id]);
    if (usuarioExiste.rows.length === 0) {
      return res.status(404).json({ error: 'USUARIO_NAO_ENCONTRADO', message: 'Usuário não encontrado.' });
    }

    const [result, total] = await Promise.all([
      pool.query(
        `SELECT ${COLUNAS_PUBLICACAO}
                ${jaCurtiu.sql}
         ${FROM_PUBLICACAO}
         WHERE p.autor_id = $1
         ORDER BY p.criado_em DESC
         LIMIT $${i} OFFSET $${i + 1}`,
        [id, ...jaCurtiu.values, porPagina, offset]
      ),
      pool.query('SELECT COUNT(*) FROM publicacoes WHERE autor_id = $1', [id]),
    ]);

    return res.json({
      data: result.rows.map(_format),
      meta: {
        total: parseInt(total.rows[0].count),
        pagina,
        porPagina,
      },
    });
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function listar(req, res) {
  const pagina = Math.max(1, parseInt(req.query.pagina) || 1);
  const porPagina = Math.min(50, Math.max(1, parseInt(req.query.porPagina) || 20));
  const offset = (pagina - 1) * porPagina;
  const seguindo = req.query.seguindo === 'true';
  const usuarioId = req.usuario?.id ?? null;
  const { tipo } = req.query;

  if (tipo !== undefined && tipo !== 'video') {
    return res.status(400).json({
      error: 'VALIDATION_ERROR',
      message: 'Dados inválidos.',
      details: [{ field: 'tipo', message: 'Use tipo=video ou não envie o filtro.' }],
    });
  }

  if (seguindo && !usuarioId) {
    return res.status(401).json({ error: 'TOKEN_INVALIDO', message: 'Faça login para ver publicações de quem você segue.' });
  }

  const conditions = [];
  const whereValues = [];
  let i = 1;

  if (seguindo) {
    conditions.push(`p.autor_id IN (SELECT seguido_id FROM usuario_seguidores WHERE seguidor_id = $${i++})`);
    whereValues.push(usuarioId);
  }

  if (tipo === 'video') {
    conditions.push('p.video_url IS NOT NULL');
  }

  const where = conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';

  const jaCurtiu = _jaCurtiuSelect(usuarioId, i);
  i += jaCurtiu.values.length;
  const values = [...whereValues, ...jaCurtiu.values];

  try {
    const [result, total] = await Promise.all([
      pool.query(
        `SELECT ${COLUNAS_PUBLICACAO}
                ${jaCurtiu.sql}
         ${FROM_PUBLICACAO}
         ${where}
         ORDER BY p.criado_em DESC
         LIMIT $${i++} OFFSET $${i++}`,
        [...values, porPagina, offset]
      ),
      pool.query(`SELECT COUNT(*) FROM publicacoes p ${where}`, whereValues),
    ]);

    return res.json({
      data: result.rows.map(_format),
      meta: { total: parseInt(total.rows[0].count), pagina, porPagina },
    });
  } catch (err) {
    if (tipo === 'video' && err.code === '42703') {
      return res.status(503).json({ error: 'VIDEOS_INDISPONIVEIS', message: 'Os vídeos ainda não estão disponíveis.' });
    }
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function criar(req, res) {
  const autorId = req.usuario.id;
  const { descricao, imagemUrl, videoUrl, localTexto, avaliacaoNota, pontoId, tags } = req.body;

  if (videoUrl != null) {
    return _criarVideo(req, res);
  }

  let publicacao;
  try {
    const result = await pool.query(
      `WITH nova AS (
         INSERT INTO publicacoes (autor_id, ponto_id, descricao, imagem_url, local_texto, avaliacao_nota, tags)
         VALUES ($1, $2, $3, $4, $5, $6, $7)
         RETURNING *
       )
       SELECT nova.*, u.nome AS autor_nome, u.username AS autor_username, u.foto_perfil AS autor_foto
       FROM nova
       JOIN usuarios u ON u.id = nova.autor_id`,
      [autorId, pontoId ?? null, descricao ?? null, imagemUrl ?? null, localTexto ?? null, avaliacaoNota ?? null, tags ?? []]
    );
    publicacao = result.rows[0];
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }

  return _aposCriar(res, autorId, publicacao);
}

async function _criarVideo(req, res) {
  const autorId = req.usuario.id;
  const { descricao, imagemUrl, videoUrl, localTexto, avaliacaoNota, pontoId, tags } = req.body;

  if (imagemUrl != null) {
    return res.status(400).json({
      error: 'VALIDATION_ERROR',
      message: 'Dados inválidos.',
      details: [{ field: 'videoUrl', message: 'Envie uma foto ou um vídeo, não os dois.' }],
    });
  }

  let video;
  try {
    const preparado = await prepararVideo(autorId, videoUrl);
    if (preparado.erro) return res.status(preparado.erro.status).json(preparado.erro.body);
    video = preparado.video;
  } catch (err) {
    console.error('Falha ao conferir o vídeo da publicação:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }

  let publicacao;
  try {
    const result = await pool.query(
      `WITH nova AS (
         INSERT INTO publicacoes (autor_id, ponto_id, descricao, imagem_url, local_texto, avaliacao_nota, tags,
                                  video_url, video_public_id, video_duracao, video_largura, video_altura)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
         RETURNING *
       )
       SELECT nova.*, u.nome AS autor_nome, u.username AS autor_username, u.foto_perfil AS autor_foto
       FROM nova
       JOIN usuarios u ON u.id = nova.autor_id`,
      [
        autorId, pontoId ?? null, descricao ?? null, video.capaUrl, localTexto ?? null, avaliacaoNota ?? null, tags ?? [],
        video.videoUrl, video.publicId, video.duracao, video.largura, video.altura,
      ]
    );
    publicacao = result.rows[0];
  } catch (err) {
    if (err.code === '23505') {
      return res.status(409).json({ error: 'VIDEO_JA_PUBLICADO', message: 'Este vídeo já foi publicado.' });
    }
    if (err.code === '42703') {
      return res.status(503).json({ error: 'VIDEOS_INDISPONIVEIS', message: 'Os vídeos ainda não estão disponíveis.' });
    }
    console.error('Falha ao gravar a publicação de vídeo:', err.code, err.message);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }

  return _aposCriar(res, autorId, publicacao);
}

async function _aposCriar(res, autorId, publicacao) {

  // A partir daqui a publicação já está no banco. Falha nos emits é só log.
  try {
    emitToFeed('publicacao_criada', {
      publicacaoId: publicacao.id,
      autorId,
      timestamp: publicacao.criado_em,
    });
  } catch (err) {
    console.error('[publicacoes] erro ao emitir publicacao_criada:', err);
  }

  // Ninguém segue a si mesmo, então o autor não recebe o próprio emit — o app
  // dele já insere a publicação no topo via adicionarPublicacao.
  try {
    const seguidores = await pool.query(
      'SELECT seguidor_id FROM usuario_seguidores WHERE seguido_id = $1',
      [autorId]
    );
    const payload = {
      publicacaoId: publicacao.id,
      autorId,
      timestamp: publicacao.criado_em,
    };
    for (const row of seguidores.rows) {
      emitToUser(row.seguidor_id, 'nova_publicacao_feed', payload);
    }
  } catch (err) {
    console.error('[publicacoes] erro ao emitir nova_publicacao_feed:', err);
  }

  return res.status(201).json({ data: _format(publicacao) });
}

async function buscarPorId(req, res) {
  const { id } = req.params;
  const jaCurtiu = _jaCurtiuSelect(req.usuario?.id ?? null, 2);

  try {
    const result = await pool.query(
      `SELECT ${COLUNAS_PUBLICACAO}
              ${jaCurtiu.sql}
       ${FROM_PUBLICACAO}
       WHERE p.id = $1`,
      [id, ...jaCurtiu.values]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'PUBLICACAO_NAO_ENCONTRADA', message: 'Publicação não encontrada.' });
    }
    return res.json({ data: _format(result.rows[0]) });
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }
}

async function deletar(req, res) {
  const { id } = req.params;
  const usuarioId = req.usuario.id;

  let videoPublicId = null;
  try {
    const existe = await pool.query('SELECT autor_id FROM publicacoes WHERE id = $1', [id]);
    if (existe.rows.length === 0) {
      return res.status(404).json({ error: 'PUBLICACAO_NAO_ENCONTRADA', message: 'Publicação não encontrada.' });
    }
    if (existe.rows[0].autor_id !== usuarioId) {
      return res.status(403).json({ error: 'FORBIDDEN', message: 'Você não tem permissão para deletar esta publicação.' });
    }

    const apagada = await pool.query(
      "DELETE FROM publicacoes p WHERE p.id = $1 RETURNING to_jsonb(p) ->> 'video_public_id' AS video_public_id",
      [id]
    );
    videoPublicId = apagada.rows[0]?.video_public_id ?? null;
  } catch (err) {
    console.error(err);
    return res.status(500).json({ error: 'INTERNAL_ERROR', message: 'Erro interno no servidor.' });
  }

  try {
    emitToFeed('publicacao_removida', { publicacaoId: id, autorId: usuarioId });
  } catch (err) {
    console.error('[publicacoes] erro ao emitir publicacao_removida:', err);
  }

  if (videoPublicId) {
    await apagarVideo(videoPublicId);
  }

  return res.status(204).send();
}

function _format(p) {
  return {
    id: p.id,
    autorId: p.autor_id,
    autorNome: p.autor_nome ?? undefined,
    autorUsername: p.autor_username ?? undefined,
    autorFoto: p.autor_foto ?? undefined,
    pontoId: p.ponto_id,
    descricao: p.descricao,
    imagemUrl: p.imagem_url,
    localTexto: p.local_texto,
    avaliacaoNota: p.avaliacao_nota ? parseFloat(p.avaliacao_nota) : null,
    tags: p.tags ?? [],
    curtidasCount: p.curtidas_count,
    comentariosCount: p.comentarios_count,
    jaCurtiu: p.ja_curtiu ?? false,
    videoUrl: p.video_url ?? null,
    videoDuracao: p.video_duracao != null ? parseFloat(p.video_duracao) : null,
    videoLargura: p.video_largura != null ? parseInt(p.video_largura, 10) : null,
    videoAltura: p.video_altura != null ? parseInt(p.video_altura, 10) : null,
    criadoEm: p.criado_em,
    atualizadoEm: p.atualizado_em,
  };
}

module.exports = { listarPorUsuario, listar, criar, buscarPorId, deletar };