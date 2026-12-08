import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/realtime/realtime_manager.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/chat/data/imagem_chat_repository.dart';
import 'package:pesque_fale_app/features/chat/domain/conversa.dart';
import 'package:pesque_fale_app/features/chat/presentation/chat_page.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/bolha_foto_pendente.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/chat_app_bar.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/foto_mensagem.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/input_mensagem.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/skeleton_mensagens.dart';

import '../support/fake_realtime_manager.dart';
import '../support/fakes_imagem_chat.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) async => throw UnimplementedError();

  @override
  Future<AuthResult> login({
    required String email,
    required String senha,
  }) async => AuthResult(
    accessToken: 'token-u1',
    usuario: Usuario(
      id: 'u1',
      nome: 'Pescador',
      email: email,
      onboardingConcluido: true,
    ),
  );

  @override
  Future<void> logout() async {}
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  final conversa = Conversa(
    id: 'u1_u2',
    outroId: 'u2',
    outroNome: 'Guilherme Souza',
    outroUsername: 'guilhermino',
    naoLidas: 0,
    criadoEm: DateTime(2026, 9, 1),
  );

  late FakeRealtimeManager realtime;
  late AuthProvider auth;
  late FakeImagemChatRepository imagens;

  setUp(() async {
    realtime = FakeRealtimeManager(conectado: true);
    imagens = FakeImagemChatRepository();
    auth = AuthProvider(repository: _FakeAuthRepository());
    await auth.login(email: 'u1@teste.com', senha: '123456');
  });

  Future<void> montar(WidgetTester tester) => tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<RealtimeManager>.value(value: realtime),
        Provider<ImagemChatRepository>.value(value: imagens),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: ChatPage(conversa: conversa),
      ),
    ),
  );

  testWidgets(
    'sem histórico carregado mostra a estrutura da conversa com skeleton',
    (tester) async {
      await montar(tester);
      await tester.pump();

      expect(find.byType(SkeletonMensagens), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(ChatAppBar), findsOneWidget);
      expect(find.byType(InputMensagem), findsOneWidget);
    },
  );

  group('ressincronização (CHAT_FORA_DE_SINCRONIA)', () {
    const banner = 'Sem conexão. Tentando reconectar...';

    void historico() => realtime.emitir('historico', {
      'chatId': 'u1_u2',
      'mensagens': [
        {
          'id': 'm1',
          'chatId': 'u1_u2',
          'userId': 'u2',
          'nome': 'Guilherme Souza',
          'texto': 'bom dia',
          'status': 'enviado',
          'criadoEm': '2026-09-01T09:00:00Z',
        },
      ],
    });

    bool inputHabilitado(WidgetTester tester) =>
        tester.widget<InputMensagem>(find.byType(InputMensagem)).habilitado;

    testWidgets('load inicial não mostra o banner', (tester) async {
      await montar(tester);
      await tester.pump();

      expect(find.text(banner), findsNothing);
      expect(inputHabilitado(tester), isFalse);
    });

    testWidgets('mostra o banner, mantém a lista e desabilita o envio até o '
        'próximo historico', (tester) async {
      await montar(tester);
      historico();
      await tester.pump();
      expect(find.text(banner), findsNothing);
      expect(inputHabilitado(tester), isTrue);

      realtime.emitir('erro', {'code': 'CHAT_FORA_DE_SINCRONIA'});
      await tester.pump();

      expect(find.text(banner), findsOneWidget);
      expect(find.text('bom dia'), findsOneWidget);
      expect(find.byType(SkeletonMensagens), findsNothing);
      expect(inputHabilitado(tester), isFalse);

      historico();
      await tester.pump();

      expect(find.text(banner), findsNothing);
      expect(inputHabilitado(tester), isTrue);
    });
  });

  testWidgets('entra no chat pelo socket global e sai limpando as assinaturas', (
    tester,
  ) async {
    await montar(tester);

    expect(realtime.emitidos.single.key, 'entrar_chat');
    expect(realtime.emitidos.single.value, {'outroId': 'u2'});
    expect(realtime.assinantes['historico'], hasLength(1));

    await tester.pumpWidget(const SizedBox());

    expect(realtime.assinantes['historico'], isEmpty);
    expect(realtime.temOuvintes, isFalse);
  });

  group('foto', () {
    const canalPicker = MethodChannel('plugins.flutter.io/image_picker');
    String? caminhoEscolhido;

    setUp(() {
      caminhoEscolhido = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            canalPicker,
            (chamada) async =>
                chamada.method == 'pickImage' ? caminhoEscolhido : null,
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canalPicker, null);
    });

    final botaoFoto = find.byTooltip('Enviar foto');

    void historico() =>
        realtime.emitir('historico', {'chatId': 'u1_u2', 'mensagens': []});

    Future<void> esperar(WidgetTester tester, bool Function() condicao) async {
      for (var tentativa = 0; !condicao(); tentativa++) {
        if (tentativa == 200) throw TimeoutException('condição não atingida');
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> escolherEEnviar(WidgetTester tester) async {
      caminhoEscolhido = await tester.runAsync(() async {
        final pasta = await Directory.systemTemp.createTemp('chat_page_test_');
        final arquivo = File('${pasta.path}${Platform.pathSeparator}foto.jpg');
        await arquivo.writeAsBytes([1, 2, 3]);
        return arquivo.path;
      });
      await tester.tap(botaoFoto);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escolher da galeria'));
      await esperar(tester, () => find.text('Enviar').evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('antes do histórico o botão de foto fica desabilitado', (
      tester,
    ) async {
      await montar(tester);
      await tester.pump();

      expect(
        tester
            .widget<IconButton>(
              find.ancestor(of: botaoFoto, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('enviar mostra a foto pendente e depois a enviada, sem '
        'duplicar com o socket', (tester) async {
      imagens.segurar = true;
      await montar(tester);
      historico();
      await tester.pump();

      await escolherEEnviar(tester);

      expect(find.byType(BolhaFotoPendente), findsOneWidget);
      expect(find.text('Diga oi para Guilherme!'), findsNothing);
      expect(imagens.envios.single.outroId, 'u2');
      expect(imagens.envios.single.nomeArquivo, 'foto.jpg');

      imagens.pendentes.single.complete(mensagemDeFoto());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(BolhaFotoPendente), findsNothing);
      expect(find.byType(FotoMensagem), findsOneWidget);

      realtime.emitir('nova_mensagem', {
        'id': 'm-foto',
        'chatId': 'u1_u2',
        'userId': 'u1',
        'nome': 'Pescador',
        'texto': 'Enviou uma foto',
        'status': 'enviado',
        'tipo': 'imagem',
        'imagem': {
          'url': 'https://res.cloudinary.com/demo/image/upload/chat/abc.jpg',
        },
        'criadoEm': '2026-12-07T10:00:00Z',
      });
      await tester.pump();

      expect(find.byType(FotoMensagem), findsOneWidget);
    });

    testWidgets('fechar a tela durante o envio não quebra', (tester) async {
      imagens.segurar = true;
      await montar(tester);
      historico();
      await tester.pump();
      await escolherEEnviar(tester);

      await tester.pumpWidget(const SizedBox());
      imagens.pendentes.single.complete(mensagemDeFoto());
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets('falha no envio mostra o aviso na bolha pendente', (
      tester,
    ) async {
      imagens.erro = Exception('boom');
      await montar(tester);
      historico();
      await tester.pump();

      await escolherEEnviar(tester);

      expect(
        find.text('Não enviada. Toque para tentar de novo'),
        findsOneWidget,
      );
    });
  });
}
