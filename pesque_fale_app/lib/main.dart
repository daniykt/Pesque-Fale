import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/config/app_config.dart';
import 'core/realtime/realtime_manager.dart';
import 'core/router/main_shell.dart';
import 'core/router/rota_detalhe_publicacao.dart';
import 'core/router/rota_videos.dart';
import 'core/servidor/health_api_client.dart';
import 'core/servidor/servidor_status_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/assistente/data/assistente_api_client.dart';
import 'features/assistente/data/assistente_repository.dart';
import 'features/assistente/data/assistente_repository_http.dart';
import 'features/assistente/data/assistente_repository_mock.dart';
import 'features/assistente/presentation/assistente_page.dart';
import 'features/assistente/providers/assistente_provider.dart';
import 'features/auth/data/auth_api_client.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/auth_repository_http.dart';
import 'features/auth/data/auth_repository_mock.dart';
import 'features/auth/data/cliente_autenticado.dart';
import 'features/auth/data/renovador_sessao.dart';
import 'features/auth/data/sessao_repository.dart';
import 'features/auth/data/sessao_repository_http.dart';
import 'features/auth/data/sessao_repository_mock.dart';
import 'features/auth/data/token_storage.dart';
import 'features/auth/presentation/abrindo/abrindo_page.dart';
import 'features/auth/presentation/cadastro/cadastro_page.dart';
import 'features/auth/presentation/entrando/entrando_page.dart';
import 'features/auth/presentation/login/login_page.dart';
import 'features/auth/presentation/widgets/ouvinte_sessao_expirada.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/chat/data/compartilhar_repository.dart';
import 'features/chat/data/compartilhar_repository_http.dart';
import 'features/chat/data/compartilhar_repository_mock.dart';
import 'features/chat/data/conversas_api_client.dart';
import 'features/chat/data/conversas_repository.dart';
import 'features/chat/data/conversas_repository_http.dart';
import 'features/chat/data/conversas_repository_mock.dart';
import 'features/chat/data/imagem_chat_repository.dart';
import 'features/chat/data/imagem_chat_repository_http.dart';
import 'features/chat/data/imagem_chat_repository_mock.dart';
import 'features/chat/data/mutuos_repository.dart';
import 'features/chat/data/mutuos_repository_http.dart';
import 'features/chat/data/mutuos_repository_mock.dart';
import 'features/chat/domain/conversa.dart';
import 'features/chat/presentation/chat_page.dart';
import 'features/chat/presentation/inbox_page.dart';
import 'features/chat/providers/badge_mensagens_provider.dart';
import 'features/chat/providers/inbox_provider.dart';
import 'features/clima/data/clima_api_client.dart';
import 'features/clima/data/clima_repository.dart';
import 'features/clima/data/clima_repository_http.dart';
import 'features/clima/data/clima_repository_mock.dart';
import 'features/clima/data/localizacao_service.dart';
import 'features/clima/providers/clima_provider.dart';
import 'features/configuracoes/presentation/configuracoes_page.dart';
import 'features/configuracoes/providers/preferencias_provider.dart';
import 'features/evento_detalhe/presentation/evento_detalhe_page.dart';
import 'features/evento_detalhe/providers/evento_detalhe_provider.dart';
import 'features/feed/data/comentarios_api_client.dart';
import 'features/feed/data/comentarios_repository.dart';
import 'features/feed/data/comentarios_repository_http.dart';
import 'features/feed/data/comentarios_repository_mock.dart';
import 'features/feed/data/curtidas_api_client.dart';
import 'features/feed/data/curtidas_repository.dart';
import 'features/feed/data/curtidas_repository_http.dart';
import 'features/feed/data/curtidas_repository_mock.dart';
import 'features/feed/data/eventos_api_client.dart';
import 'features/feed/data/eventos_repository.dart';
import 'features/feed/data/eventos_repository_http.dart';
import 'features/feed/data/eventos_repository_mock.dart';
import 'features/feed/data/publicacoes_api_client.dart';
import 'features/feed/data/publicacoes_repository.dart';
import 'features/feed/data/publicacoes_repository_http.dart';
import 'features/feed/data/publicacoes_repository_mock.dart';
import 'features/feed/data/upload_publicacao_imagem_api_client.dart';
import 'features/feed/data/upload_publicacao_imagem_repository.dart';
import 'features/feed/data/upload_publicacao_imagem_repository_http.dart';
import 'features/feed/data/upload_publicacao_imagem_repository_mock.dart';
import 'features/feed/domain/aba_feed.dart';
import 'features/feed/domain/evento.dart';
import 'features/feed/providers/feed_provider.dart';
import 'features/feed/providers/publicacoes_store.dart';
import 'features/onboarding/presentation/onboarding_wizard_page.dart';
import 'features/onboarding/providers/onboarding_provider.dart';
import 'features/perfil/data/perfil_api_client.dart';
import 'features/perfil/data/perfil_repository.dart';
import 'features/perfil/data/perfil_repository_http.dart';
import 'features/perfil/data/perfil_repository_mock.dart';
import 'features/perfil/presentation/editar_perfil/editar_perfil_page.dart';
import 'features/perfil/presentation/perfil_de_outro_page.dart';
import 'features/perfil/providers/perfil_provider.dart';
import 'features/pesquisa/data/pontos_api_client.dart';
import 'features/pesquisa/data/pontos_repository.dart';
import 'features/pesquisa/data/pontos_repository_http.dart';
import 'features/pesquisa/data/pontos_repository_mock.dart';
import 'features/pesquisa/providers/pesquisa_locais_provider.dart';
import 'features/ponto_detalhe/data/avaliacoes_api_client.dart';
import 'features/ponto_detalhe/data/avaliacoes_repository.dart';
import 'features/ponto_detalhe/data/avaliacoes_repository_http.dart';
import 'features/ponto_detalhe/data/avaliacoes_repository_mock.dart';
import 'features/nova_publicacao/data/sugestao_ponto_service.dart';
import 'features/nova_publicacao/presentation/nova_publicacao_page.dart';
import 'features/nova_publicacao/providers/nova_publicacao_provider.dart';
import 'features/novo_evento/presentation/novo_evento_page.dart';
import 'features/novo_evento/providers/novo_evento_provider.dart';
import 'features/notificacoes/data/notificacoes_api_client.dart';
import 'features/notificacoes/data/notificacoes_repository.dart';
import 'features/notificacoes/data/notificacoes_repository_http.dart';
import 'features/notificacoes/data/notificacoes_repository_mock.dart';
import 'features/notificacoes/providers/badge_notificacoes_provider.dart';
import 'features/notificacoes/providers/notificacoes_provider.dart';
import 'features/ponto_detalhe/presentation/ponto_detalhe_page.dart';
import 'features/push/data/dispositivos_api_client.dart';
import 'features/push/data/dispositivos_repository.dart';
import 'features/push/data/dispositivos_repository_http.dart';
import 'features/push/data/dispositivos_repository_mock.dart';
import 'features/push/data/push_service.dart';
import 'features/push/data/push_service_firebase.dart';
import 'features/push/data/push_service_nulo.dart';
import 'features/push/providers/push_provider.dart';
import 'features/ponto_detalhe/providers/ponto_detalhe_provider.dart';
import 'features/sobre/presentation/sobre_page.dart';
import 'features/sugerir_ponto/data/sugestoes_ponto_api_client.dart';
import 'features/sugerir_ponto/data/sugestoes_ponto_repository.dart';
import 'features/sugerir_ponto/data/sugestoes_ponto_repository_http.dart';
import 'features/sugerir_ponto/data/sugestoes_ponto_repository_mock.dart';
import 'features/sugerir_ponto/presentation/minhas_sugestoes_page.dart';
import 'features/sugerir_ponto/presentation/moderacao_sugestoes_page.dart';
import 'features/sugerir_ponto/presentation/sugerir_ponto_page.dart';
import 'features/sugerir_ponto/providers/minhas_sugestoes_provider.dart';
import 'features/sugerir_ponto/providers/moderacao_sugestoes_provider.dart';
import 'features/sugerir_ponto/providers/sugerir_ponto_provider.dart';
import 'features/tour/domain/tour_status_storage.dart';
import 'features/tour/providers/tour_provider.dart';
import 'features/videos/data/envio_video_cloudinary_client.dart';
import 'features/videos/data/videos_api_client.dart';
import 'features/videos/data/videos_repository.dart';
import 'features/videos/data/videos_repository_http.dart';
import 'features/videos/data/videos_repository_mock.dart';

void main() {
  final tokenStorage = TokenStorage();
  final authApiClient = AuthApiClient(baseUrl: AppConfig.apiBaseUrl);
  final AuthRepository authRepository = AppConfig.useMock
      ? AuthRepositoryMock(tokenStorage: tokenStorage)
      : AuthRepositoryHttp(
          apiClient: authApiClient,
          tokenStorage: tokenStorage,
        );

  final RenovadorSessao? renovador = AppConfig.useMock
      ? null
      : RenovadorSessao(apiClient: authApiClient, tokenStorage: tokenStorage);

  final ClienteAutenticado? clienteAutenticado = renovador == null
      ? null
      : ClienteAutenticado(renovador: renovador);

  final SessaoRepository sessaoRepository = renovador == null
      ? SessaoRepositoryMock(tokenStorage: tokenStorage)
      : SessaoRepositoryHttp(
          apiClient: authApiClient,
          tokenStorage: tokenStorage,
          renovador: renovador,
        );

  final PerfilRepository perfilRepository = AppConfig.useMock
      ? PerfilRepositoryMock()
      : PerfilRepositoryHttp(
          apiClient: PerfilApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final PontosRepository pontosRepository = AppConfig.useMock
      ? PontosRepositoryMock()
      : PontosRepositoryHttp(
          apiClient: PontosApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final AvaliacoesRepository avaliacoesRepository = AppConfig.useMock
      ? AvaliacoesRepositoryMock()
      : AvaliacoesRepositoryHttp(
          apiClient: AvaliacoesApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final SugestoesPontoRepository sugestoesPontoRepository = AppConfig.useMock
      ? SugestoesPontoRepositoryMock()
      : SugestoesPontoRepositoryHttp(
          apiClient: SugestoesPontoApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final PublicacoesRepository publicacoesRepository = AppConfig.useMock
      ? PublicacoesRepositoryMock()
      : PublicacoesRepositoryHttp(
          apiClient: PublicacoesApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final CurtidasRepository curtidasRepository = AppConfig.useMock
      ? CurtidasRepositoryMock()
      : CurtidasRepositoryHttp(
          apiClient: CurtidasApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final ComentariosRepository comentariosRepository = AppConfig.useMock
      ? ComentariosRepositoryMock()
      : ComentariosRepositoryHttp(
          apiClient: ComentariosApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final EventosRepository eventosRepository = AppConfig.useMock
      ? EventosRepositoryMock()
      : EventosRepositoryHttp(
          apiClient: EventosApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final ConversasRepository conversasRepository = AppConfig.useMock
      ? ConversasRepositoryMock()
      : ConversasRepositoryHttp(
          apiClient: ConversasApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final CompartilharRepository compartilharRepository = AppConfig.useMock
      ? CompartilharRepositoryMock()
      : CompartilharRepositoryHttp(
          apiClient: ConversasApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final ImagemChatRepository imagemChatRepository = AppConfig.useMock
      ? ImagemChatRepositoryMock()
      : ImagemChatRepositoryHttp(
          apiClient: ConversasApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final MutuosRepository mutuosRepository = AppConfig.useMock
      ? MutuosRepositoryMock()
      : MutuosRepositoryHttp(
          apiClient: ConversasApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final NotificacoesRepository notificacoesRepository = AppConfig.useMock
      ? NotificacoesRepositoryMock()
      : NotificacoesRepositoryHttp(
          apiClient: NotificacoesApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final UploadPublicacaoImagemRepository uploadPublicacaoImagemRepository =
      AppConfig.useMock
      ? UploadPublicacaoImagemRepositoryMock()
      : UploadPublicacaoImagemRepositoryHttp(
          apiClient: UploadPublicacaoImagemApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final VideosRepository videosRepository = AppConfig.useMock
      ? VideosRepositoryMock()
      : VideosRepositoryHttp(
          apiClient: VideosApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
          envioClient: EnvioVideoCloudinaryClient(),
        );

  final AssistenteRepository assistenteRepository = AppConfig.useMock
      ? AssistenteRepositoryMock()
      : AssistenteRepositoryHttp(
          apiClient: AssistenteApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final DispositivosRepository dispositivosRepository = AppConfig.useMock
      ? DispositivosRepositoryMock()
      : DispositivosRepositoryHttp(
          apiClient: DispositivosApiClient(
            baseUrl: AppConfig.apiBaseUrl,
            tokenStorage: tokenStorage,
            clienteAutenticado: clienteAutenticado,
          ),
        );

  final PushService pushService =
      AppConfig.useMock ||
          kIsWeb ||
          defaultTargetPlatform != TargetPlatform.android
      ? const PushServiceNulo()
      : PushServiceFirebase();

  final ClimaRepository climaRepository = AppConfig.useMock
      ? ClimaRepositoryMock()
      : ClimaRepositoryHttp(apiClient: ClimaApiClient());

  final publicacoesStore = PublicacoesStore();
  final localizacaoService = LocalizacaoServiceGeolocator();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => PreferenciasProvider()),
        ChangeNotifierProvider<ServidorStatusProvider>(
          // Sem lazy: false a checagem só começaria quando a tela de login ou
          // de cadastro lesse o provider; a ideia é aquecer a API já na abertura.
          lazy: false,
          create: (_) =>
              (AppConfig.useMock
                    ? ServidorStatusProvider.pronto()
                    : ServidorStatusProvider(
                        client: HealthApiClient(
                          apiBaseUrl: AppConfig.apiBaseUrl,
                        ),
                      ))
                ..iniciar(),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(
            repository: authRepository,
            sessaoRepository: sessaoRepository,
            renovador: renovador,
          ),
        ),
        ChangeNotifierProxyProvider<AuthProvider, RealtimeManager>(
          // Ninguém lê o manager ainda; sem lazy: false ele nunca seria
          // criado e o socket não conectaria no login.
          lazy: false,
          create: (_) => RealtimeManager(
            renovarToken: renovador == null
                ? null
                : (recusado) => renovador.renovar(tokenRejeitado: recusado),
          ),
          update: (context, auth, previous) => previous!..reagirAuth(auth),
        ),
        ChangeNotifierProvider<PublicacoesStore>.value(value: publicacoesStore),
        Provider<PerfilRepository>.value(value: perfilRepository),
        ChangeNotifierProxyProvider2<
          AuthProvider,
          RealtimeManager,
          PerfilProvider
        >(
          // Precisa estar vivo pra receber eventos de seguidor mesmo quando o
          // usuário está em outra aba (abriu Chat, mas alguém o seguiu).
          lazy: false,
          create: (ctx) => PerfilProvider(
            repository: perfilRepository,
            authProvider: ctx.read<AuthProvider>(),
            store: publicacoesStore,
            realtime: ctx.read<RealtimeManager>(),
          ),
          update: (ctx, auth, realtime, previous) =>
              previous!..rebindAuth(auth),
        ),
        Provider<ClienteAutenticado?>.value(value: clienteAutenticado),
        Provider<PontosRepository>.value(value: pontosRepository),
        ChangeNotifierProvider<ClimaProvider>(
          create: (_) => ClimaProvider(
            repository: climaRepository,
            localizacao: localizacaoService,
          ),
        ),
        Provider<SugestaoPontoService>(
          create: (_) => SugestaoPontoService(
            localizacao: localizacaoService,
            pontosRepository: pontosRepository,
          ),
        ),
        Provider<AvaliacoesRepository>.value(value: avaliacoesRepository),
        Provider<SugestoesPontoRepository>.value(
          value: sugestoesPontoRepository,
        ),
        Provider<LocalizacaoService>.value(value: localizacaoService),
        ChangeNotifierProvider(
          create: (_) =>
              PesquisaLocaisProvider(repository: pontosRepository)
                ..inicializar(),
        ),
        Provider<PublicacoesRepository>.value(value: publicacoesRepository),
        Provider<CurtidasRepository>.value(value: curtidasRepository),
        Provider<ComentariosRepository>.value(value: comentariosRepository),
        Provider<EventosRepository>.value(value: eventosRepository),
        Provider<ConversasRepository>.value(value: conversasRepository),
        Provider<CompartilharRepository>.value(value: compartilharRepository),
        Provider<ImagemChatRepository>.value(value: imagemChatRepository),
        Provider<MutuosRepository>.value(value: mutuosRepository),
        Provider<NotificacoesRepository>.value(value: notificacoesRepository),
        ChangeNotifierProxyProvider2<
          AuthProvider,
          RealtimeManager,
          NotificacoesProvider
        >(
          // Precisa estar vivo pra receber eventos mesmo sem a aba Alertas
          // aberta — é dele que o badge de notificações deriva.
          lazy: false,
          create: (ctx) => NotificacoesProvider(
            repository: ctx.read<NotificacoesRepository>(),
            perfilRepository: ctx.read<PerfilRepository>(),
            realtime: ctx.read<RealtimeManager>(),
          ),
          update: (ctx, auth, realtime, previous) =>
              previous!..reagirAuth(auth),
        ),
        ChangeNotifierProxyProvider<
          NotificacoesProvider,
          BadgeNotificacoesProvider
        >(
          create: (ctx) => BadgeNotificacoesProvider(
            notificacoes: ctx.read<NotificacoesProvider>(),
          ),
          update: (ctx, notificacoes, previous) =>
              previous ?? BadgeNotificacoesProvider(notificacoes: notificacoes),
        ),
        ChangeNotifierProxyProvider2<
          AuthProvider,
          RealtimeManager,
          InboxProvider
        >(
          // Precisa estar vivo pra receber eventos mesmo sem a aba Chat
          // aberta — é dele que o badge de mensagens deriva.
          lazy: false,
          create: (ctx) => InboxProvider(
            repository: ctx.read<ConversasRepository>(),
            realtime: ctx.read<RealtimeManager>(),
          ),
          update: (ctx, auth, realtime, previous) =>
              previous!..reagirAuth(auth),
        ),
        ChangeNotifierProxyProvider<InboxProvider, BadgeMensagensProvider>(
          create: (ctx) =>
              BadgeMensagensProvider(inbox: ctx.read<InboxProvider>()),
          update: (ctx, inbox, previous) =>
              previous ?? BadgeMensagensProvider(inbox: inbox),
        ),
        Provider<UploadPublicacaoImagemRepository>.value(
          value: uploadPublicacaoImagemRepository,
        ),
        Provider<VideosRepository>.value(value: videosRepository),
        Provider<AssistenteRepository>.value(value: assistenteRepository),
        ChangeNotifierProxyProvider2<
          AuthProvider,
          RealtimeManager,
          FeedProvider
        >(
          // Precisa receber eventos mesmo com a aba Feed fora da tela (usuário
          // está no Chat, alguém que ele segue publica, ele volta e vê o chip).
          lazy: false,
          create: (context) => FeedProvider(
            publicacoesRepo: publicacoesRepository,
            curtidasRepo: curtidasRepository,
            eventosRepo: eventosRepository,
            pontosRepo: pontosRepository,
            authProvider: context.read<AuthProvider>(),
            realtime: context.read<RealtimeManager>(),
            store: publicacoesStore,
          ),
          update: (context, auth, realtime, previous) =>
              previous!..reagirAuth(auth),
        ),
        Provider<PushProvider>(
          create: (ctx) => PushProvider(
            service: pushService,
            repository: dispositivosRepository,
            authProvider: ctx.read<AuthProvider>(),
          ),
          dispose: (_, push) => push.dispose(),
        ),
        Provider<TourStatusStorage>(create: (_) => TourStatusStorage()),
        ChangeNotifierProvider<TourProvider>(
          create: (ctx) => TourProvider(
            storage: ctx.read<TourStatusStorage>(),
            authProvider: ctx.read<AuthProvider>(),
          ),
        ),
      ],
      child: const PesqueFaleApp(),
    ),
  );
}

class PesqueFaleApp extends StatelessWidget {
  const PesqueFaleApp({super.key});

  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeProvider>().themeMode;
    return MaterialApp(
      title: 'Pesque & Fale',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      navigatorKey: navigatorKey,
      builder: (context, child) => OuvinteSessaoExpirada(
        navigatorKey: navigatorKey,
        child: child ?? const SizedBox.shrink(),
      ),
      initialRoute: '/abrindo',
      routes: {
        '/abrindo': (_) => const AbrindoPage(),
        '/cadastro': (_) => const CadastroPage(),
        '/login': (_) => const LoginPage(),
        '/onboarding': (context) => ChangeNotifierProvider<OnboardingProvider>(
          create: (ctx) => OnboardingProvider(
            perfilRepository: ctx.read<PerfilRepository>(),
            authProvider: ctx.read<AuthProvider>(),
          ),
          child: const OnboardingWizardPage(),
        ),
        '/entrando': (context) => EntrandoPage(
          preparar: () =>
              context.read<FeedProvider>().trocarAba(AbaFeed.paraVoce),
        ),
        '/perfil/editar': (_) => const EditarPerfilPage(),
        '/configuracoes': (_) => const ConfiguracoesPage(),
        '/publicacao/nova': (context) =>
            ChangeNotifierProvider<NovaPublicacaoProvider>(
              create: (ctx) => NovaPublicacaoProvider(
                publicacoesRepository: ctx.read<PublicacoesRepository>(),
                uploadRepository: ctx.read<UploadPublicacaoImagemRepository>(),
                feedProvider: ctx.read<FeedProvider>(),
                authProvider: ctx.read<AuthProvider>(),
                sugestaoPontoService: ctx.read<SugestaoPontoService>(),
                videosRepository: ctx.read<VideosRepository>(),
              )..carregarSugestao(),
              child: const NovaPublicacaoPage(),
            ),
        '/chat': (_) => const InboxPage(),
        '/sobre': (_) => const SobrePage(),
        '/assistente': (context) => ChangeNotifierProvider<AssistenteProvider>(
          create: (ctx) =>
              AssistenteProvider(repository: ctx.read<AssistenteRepository>()),
          child: const AssistentePage(),
        ),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/home') {
          return PageRouteBuilder<void>(
            settings: settings,
            transitionDuration: const Duration(milliseconds: 300),
            pageBuilder: (_, _, _) => MainShell(key: MainShell.shellKey),
            transitionsBuilder: (_, animacao, _, child) =>
                FadeTransition(opacity: animacao, child: child),
          );
        }
        if (settings.name == '/chat/conversa') {
          final conversa = settings.arguments as Conversa;
          return MaterialPageRoute(
            builder: (_) => ChatPage(conversa: conversa),
          );
        }
        if (settings.name == '/perfil') {
          final usuarioId = settings.arguments as String;
          return MaterialPageRoute(
            builder: (context) => ChangeNotifierProvider<PerfilProvider>(
              create: (ctx) => PerfilProvider(
                repository: ctx.read<PerfilProvider>().repository,
                authProvider: ctx.read<AuthProvider>(),
                store: ctx.read<PublicacoesStore>(),
              ),
              child: PerfilDeOutroPage(usuarioId: usuarioId),
            ),
          );
        }
        if (settings.name == '/evento/detalhe') {
          final args = settings.arguments;
          return MaterialPageRoute<Object>(
            settings: settings,
            builder: (context) => ChangeNotifierProvider<EventoDetalheProvider>(
              create: (ctx) => EventoDetalheProvider(
                repository: ctx.read<EventosRepository>(),
                eventoInicial: args is Evento ? args : null,
                eventoId: args is String ? args : null,
              ),
              child: const EventoDetalhePage(),
            ),
          );
        }
        if (settings.name == '/evento/novo' ||
            settings.name == '/evento/editar') {
          final evento = settings.name == '/evento/editar'
              ? settings.arguments as Evento
              : null;
          return MaterialPageRoute<Evento>(
            settings: settings,
            builder: (context) => ChangeNotifierProvider<NovoEventoProvider>(
              create: (ctx) => NovoEventoProvider(
                repository: ctx.read<EventosRepository>(),
                uploadRepository: ctx.read<UploadPublicacaoImagemRepository>(),
                evento: evento,
              ),
              child: const NovoEventoPage(),
            ),
          );
        }
        if (settings.name == MinhasSugestoesPage.rota) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (context) =>
                ChangeNotifierProvider<MinhasSugestoesProvider>(
                  create: (ctx) => MinhasSugestoesProvider(
                    repository: ctx.read<SugestoesPontoRepository>(),
                  )..carregarInicial(),
                  child: const MinhasSugestoesPage(),
                ),
          );
        }
        if (settings.name == ModeracaoSugestoesPage.rota) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (context) =>
                ChangeNotifierProvider<ModeracaoSugestoesProvider>(
                  create: (ctx) => ModeracaoSugestoesProvider(
                    repository: ctx.read<SugestoesPontoRepository>(),
                  )..carregarInicial(),
                  child: const ModeracaoSugestoesPage(),
                ),
          );
        }
        if (settings.name == '/pontos/sugerir') {
          return MaterialPageRoute<Object>(
            settings: settings,
            builder: (context) => ChangeNotifierProvider<SugerirPontoProvider>(
              create: (ctx) => SugerirPontoProvider(
                repository: ctx.read<SugestoesPontoRepository>(),
                uploadRepository: ctx.read<UploadPublicacaoImagemRepository>(),
                localizacao: ctx.read<LocalizacaoService>(),
              ),
              child: const SugerirPontoPage(),
            ),
          );
        }
        if (settings.name == '/pontos') {
          final pontoId = settings.arguments as String;
          return MaterialPageRoute(
            builder: (context) => ChangeNotifierProvider<PontoDetalheProvider>(
              create: (ctx) => PontoDetalheProvider(
                pontosRepository: ctx.read<PontosRepository>(),
                avaliacoesRepository: ctx.read<AvaliacoesRepository>(),
                authProvider: ctx.read<AuthProvider>(),
              ),
              child: PontoDetalhePage(pontoId: pontoId),
            ),
          );
        }
        if (settings.name == rotaDetalhePublicacaoNome) {
          return rotaDetalhePublicacao(settings);
        }
        if (settings.name == rotaVideosNome) {
          return rotaVideos(settings);
        }
        return null;
      },
    );
  }
}
