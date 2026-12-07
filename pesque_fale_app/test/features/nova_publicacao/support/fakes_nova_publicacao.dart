import 'dart:typed_data';

import 'package:pesque_fale_app/core/data/paged_result.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/feed/data/curtidas_repository.dart';
import 'package:pesque_fale_app/features/feed/data/eventos_repository.dart';
import 'package:pesque_fale_app/features/feed/data/publicacoes_repository.dart';
import 'package:pesque_fale_app/features/feed/data/upload_publicacao_imagem_repository.dart';
import 'package:pesque_fale_app/features/feed/domain/dados_evento.dart';
import 'package:pesque_fale_app/features/feed/domain/evento.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/feed/providers/feed_provider.dart';
import 'package:pesque_fale_app/features/feed/providers/publicacoes_store.dart';
import 'package:pesque_fale_app/features/nova_publicacao/providers/nova_publicacao_provider.dart';
import 'package:pesque_fale_app/features/pesquisa/data/pontos_repository.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/filtros_locais.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/ponto.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';

import '../../chat/support/fake_realtime_manager.dart';

const usuarioTeste = Usuario(
  id: 'ana',
  nome: 'Ana Pescadora',
  email: 'ana@teste.com',
  username: 'ana_pesca',
  fotoPerfil: 'https://res.cloudinary.com/demo/image/upload/ana.jpg',
  onboardingConcluido: true,
);

const pontoTeste = Ponto(
  id: 'ponto-1',
  nome: 'Rio das Pratas',
  latitude: -21.6,
  longitude: -48.3,
  cidade: 'Matão',
  estado: 'SP',
  tipo: TipoPonto.rio,
  criadoPor: 'conta-oficial',
);

class FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) => throw UnimplementedError();

  @override
  Future<AuthResult> login({
    required String email,
    required String senha,
  }) async => const AuthResult(accessToken: 'token', usuario: usuarioTeste);

  @override
  Future<void> logout() async {}
}

class FakePublicacoesRepository implements PublicacoesRepository {
  FakePublicacoesRepository({this.resposta});

  final Publicacao? resposta;

  @override
  Future<Publicacao> criar({
    String? descricao,
    String? imagemUrl,
    String? localTexto,
    double? avaliacaoNota,
    String? pontoId,
    List<String> tags = const [],
  }) async => resposta ?? (throw UnimplementedError());

  @override
  Future<PagedResult<Publicacao>> listar({
    int pagina = 1,
    int porPagina = 20,
    bool seguindo = false,
  }) async => const PagedResult(items: [], total: 0, pagina: 1, porPagina: 20);

  @override
  Future<Publicacao> buscarPorId(String id) => throw UnimplementedError();

  @override
  Future<void> deletar(String id) async {}
}

class FakeUploadRepository implements UploadPublicacaoImagemRepository {
  @override
  Future<String> upload(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  }) async => 'https://res.cloudinary.com/demo/image/upload/post.jpg';
}

class FakeCurtidasRepository implements CurtidasRepository {
  @override
  Future<void> curtir(String publicacaoId) async {}

  @override
  Future<void> descurtir(String publicacaoId) async {}
}

class FakeEventosRepository implements EventosRepository {
  @override
  Future<List<Evento>> listar({bool futuros = true, int limite = 10}) async =>
      const [];

  @override
  Future<Evento> buscarPorId(String id) => throw UnimplementedError();

  @override
  Future<Evento> criar(DadosEvento dados) => throw UnimplementedError();

  @override
  Future<Evento> editar(String id, DadosEvento dados) =>
      throw UnimplementedError();

  @override
  Future<void> excluir(String id) => throw UnimplementedError();
}

class FakePontosRepository implements PontosRepository {
  @override
  Future<List<Ponto>> buscar({
    required FiltrosLocais filtros,
    double? lat,
    double? lng,
    bool incluirDistancia = false,
    String? ordem,
  }) async => const [];

  @override
  Future<Ponto> buscarPorId(String id) => throw UnimplementedError();
}

Future<AuthProvider> authLogado() async {
  final auth = AuthProvider(repository: FakeAuthRepository());
  await auth.login(email: 'ana@teste.com', senha: '123456');
  return auth;
}

NovaPublicacaoProvider novaPublicacaoProvider({
  required AuthProvider auth,
  PublicacoesStore? store,
  Publicacao? resposta,
}) {
  final publicacoesRepo = FakePublicacoesRepository(resposta: resposta);
  return NovaPublicacaoProvider(
    publicacoesRepository: publicacoesRepo,
    uploadRepository: FakeUploadRepository(),
    feedProvider: FeedProvider(
      publicacoesRepo: publicacoesRepo,
      curtidasRepo: FakeCurtidasRepository(),
      eventosRepo: FakeEventosRepository(),
      pontosRepo: FakePontosRepository(),
      authProvider: auth,
      realtime: FakeRealtimeManager(),
      store: store ?? PublicacoesStore(),
    ),
    authProvider: auth,
  );
}
