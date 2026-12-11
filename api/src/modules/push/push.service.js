const pool = require('../../config/database');

const NOME_APP = 'pesque-fale-push';
const CODIGOS_TOKEN_INVALIDO = [
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
];

let mensageiro;

function lerCredencial() {
  const valor = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!valor) {
    console.warn('[push] FIREBASE_SERVICE_ACCOUNT não configurada: notificações push desligadas.');
    return null;
  }
  try {
    return JSON.parse(Buffer.from(valor, 'base64').toString('utf8'));
  } catch {
    console.error('[push] FIREBASE_SERVICE_ACCOUNT não é um JSON em base64 válido: notificações push desligadas.');
    return null;
  }
}

function obterMensageiro() {
  if (mensageiro !== undefined) return mensageiro;
  mensageiro = null;
  const credencial = lerCredencial();
  if (!credencial) return null;
  try {
    const { initializeApp, getApps, cert } = require('firebase-admin/app');
    const { getMessaging } = require('firebase-admin/messaging');
    const app =
      getApps().find((a) => a.name === NOME_APP) ??
      initializeApp({ credential: cert(credencial) }, NOME_APP);
    mensageiro = getMessaging(app);
  } catch (err) {
    console.error('[push] falha ao iniciar o Firebase: notificações push desligadas.', err.code ?? 'SEM_CODIGO');
  }
  return mensageiro;
}

async function buscarTokens(usuarioId) {
  try {
    const result = await pool.query('SELECT token FROM dispositivos_push WHERE usuario_id = $1', [usuarioId]);
    return result.rows.map((r) => r.token);
  } catch (err) {
    if (err.code !== '42P01') {
      console.error('[push] falha ao buscar os dispositivos:', err.code, err.message);
    }
    return [];
  }
}

async function apagarTokensInvalidos(tokens) {
  if (tokens.length === 0) return;
  try {
    await pool.query('DELETE FROM dispositivos_push WHERE token = ANY($1)', [tokens]);
  } catch (err) {
    console.error('[push] falha ao apagar tokens recusados:', err.code, err.message);
  }
}

function paraTexto(dados) {
  return Object.fromEntries(
    Object.entries(dados)
      .filter(([, v]) => v !== undefined && v !== null)
      .map(([k, v]) => [k, String(v)])
  );
}

async function enviarPush(usuarioId, { corpo, dados = {}, tag }) {
  try {
    const m = obterMensageiro();
    if (!m) return;
    const tokens = await buscarTokens(usuarioId);
    if (tokens.length === 0) return;

    const resposta = await m.sendEachForMulticast({
      tokens,
      notification: { body: corpo },
      data: paraTexto({ ...dados, para: usuarioId }),
      android: {
        priority: 'high',
        notification: tag ? { tag } : {},
      },
    });

    const recusados = [];
    resposta.responses.forEach((r, i) => {
      if (r.success) return;
      const codigo = r.error?.code ?? 'SEM_CODIGO';
      if (CODIGOS_TOKEN_INVALIDO.includes(codigo)) {
        recusados.push(tokens[i]);
      } else {
        console.error('[push] falha ao enviar:', codigo);
      }
    });
    await apagarTokensInvalidos(recusados);
  } catch (err) {
    console.error('[push] falha ao enviar:', err.code ?? 'SEM_CODIGO');
  }
}

function dispararPush(usuarioId, mensagem) {
  enviarPush(usuarioId, mensagem);
}

function pushDeNotificacao(n) {
  const nome = n.de ?? 'Alguém';
  const dados = {
    tipo: n.tipo,
    deId: n.de_id,
    de: n.de,
    deUsername: n.de_username,
    deFoto: n.de_foto,
    postId: n.post_id,
  };
  if (n.tipo === 'comentario') {
    return { corpo: `${nome} comentou na sua publicação`, dados, tag: n.post_id ? `comentario_${n.post_id}` : undefined };
  }
  if (n.tipo === 'seguindo') {
    return { corpo: n.de_volta ? `${nome} seguiu você de volta` : `${nome} começou a seguir você`, dados };
  }
  return null;
}

async function enviarPushDeMensagem(destinatarioId, mensagem) {
  try {
    if (!obterMensageiro()) return;
    const result = await pool.query(
      'SELECT nome, username, foto_perfil FROM usuarios WHERE id = $1',
      [mensagem.userId]
    );
    await enviarPush(destinatarioId, pushDeMensagem(mensagem, result.rows[0]));
  } catch (err) {
    console.error('[push] falha ao preparar o push da mensagem:', err.code ?? 'SEM_CODIGO');
  }
}

function dispararPushDeMensagem(destinatarioId, mensagem) {
  enviarPushDeMensagem(destinatarioId, mensagem);
}

function pushDeMensagem(mensagem, remetente) {
  const nome = remetente?.nome ?? mensagem.nome ?? 'Alguém';
  const corpos = {
    imagem: `${nome} enviou uma foto`,
    publicacao: `${nome} compartilhou uma publicação`,
  };
  return {
    corpo: corpos[mensagem.tipo] ?? `${nome} enviou uma mensagem`,
    dados: {
      tipo: 'mensagem',
      chatId: mensagem.chatId,
      deId: mensagem.userId,
      de: nome,
      deUsername: remetente?.username,
      deFoto: remetente?.foto_perfil,
    },
    tag: mensagem.chatId,
  };
}

module.exports = {
  enviarPush,
  dispararPush,
  enviarPushDeMensagem,
  dispararPushDeMensagem,
  pushDeNotificacao,
  pushDeMensagem,
};
