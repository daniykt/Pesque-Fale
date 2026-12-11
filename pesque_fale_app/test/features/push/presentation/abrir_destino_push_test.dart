import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/chat/domain/conversa.dart';
import 'package:pesque_fale_app/features/push/domain/destino_push.dart';
import 'package:pesque_fale_app/features/push/presentation/abrir_destino_push.dart';

void main() {
  late GlobalKey<NavigatorState> navigatorKey;
  late List<RouteSettings> abertas;

  Future<void> montar(WidgetTester tester) async {
    navigatorKey = GlobalKey<NavigatorState>();
    abertas = [];
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        initialRoute: '/home',
        onGenerateRoute: (settings) {
          abertas.add(settings);
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => Scaffold(body: Text('rota ${settings.name}')),
          );
        },
      ),
    );
    navigatorKey.currentState!.pushNamed('/configuracoes');
    await tester.pumpAndSettle();
    abertas.clear();
  }

  Future<void> abrir(WidgetTester tester, DestinoPush destino) async {
    abrirDestinoPush(navigatorKey.currentState!, destino);
    await tester.pumpAndSettle();
  }

  testWidgets('conversa volta para a home e abre o chat', (tester) async {
    await montar(tester);
    final conversa = Conversa(
      id: 'chat-1',
      outroId: 'ana',
      outroNome: 'Ana',
      outroUsername: 'ana',
      naoLidas: 0,
      criadoEm: DateTime(2026),
    );

    await abrir(tester, DestinoConversa(para: 'eu', conversa: conversa));

    expect(abertas.single.name, '/chat/conversa');
    expect(abertas.single.arguments, same(conversa));
    expect(find.text('rota /configuracoes', skipOffstage: false), findsNothing);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('rota /home'), findsOneWidget);
  });

  testWidgets('comentário abre o detalhe da publicação pelo id', (
    tester,
  ) async {
    await montar(tester);

    await abrir(tester, const DestinoPublicacao(para: 'eu', postId: 'post-1'));

    expect(abertas.single.name, '/publicacao/detalhe');
    expect(abertas.single.arguments, 'post-1');
  });

  testWidgets('novo seguidor abre o perfil de quem seguiu', (tester) async {
    await montar(tester);

    await abrir(tester, const DestinoPerfil(para: 'eu', usuarioId: 'ana'));

    expect(abertas.single.name, '/perfil');
    expect(abertas.single.arguments, 'ana');
  });
}
