import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/domain/mensagem.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/bolha_mensagem.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/card_publicacao_compartilhada.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/foto_mensagem.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Mensagem mensagem({
    required String userId,
    required StatusMensagem status,
  }) => Mensagem(
    id: 'm1',
    chatId: 'u1_u2',
    userId: userId,
    nome: 'Ana',
    texto: 'Oi',
    status: status,
    criadoEm: DateTime(2026, 5, 28, 9, 5),
  );

  Future<void> montar(
    WidgetTester tester, {
    required Mensagem mensagem,
    required bool ehMinha,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BolhaMensagem(mensagem: mensagem, ehMinha: ehMinha),
        ),
      ),
    );
  }

  testWidgets('mostra done quando propria e enviada', (tester) async {
    await montar(
      tester,
      mensagem: mensagem(userId: 'eu', status: StatusMensagem.enviado),
      ehMinha: true,
    );

    expect(find.byIcon(Icons.done), findsOneWidget);
    expect(find.byIcon(Icons.done_all), findsNothing);
  });

  testWidgets('mostra done_all quando propria e vista', (tester) async {
    await montar(
      tester,
      mensagem: mensagem(userId: 'eu', status: StatusMensagem.visto),
      ehMinha: true,
    );

    expect(find.byIcon(Icons.done_all), findsOneWidget);
  });

  testWidgets('nao mostra icone de status quando nao e propria', (
    tester,
  ) async {
    await montar(
      tester,
      mensagem: mensagem(userId: 'outro', status: StatusMensagem.visto),
      ehMinha: false,
    );

    expect(find.byIcon(Icons.done), findsNothing);
    expect(find.byIcon(Icons.done_all), findsNothing);
  });

  testWidgets('mostra a hora formatada', (tester) async {
    await montar(
      tester,
      mensagem: mensagem(userId: 'eu', status: StatusMensagem.enviado),
      ehMinha: true,
    );

    expect(find.text('09:05'), findsOneWidget);
  });

  Mensagem compartilhada({PublicacaoCompartilhada? publicacao}) => Mensagem(
    id: 'm2',
    chatId: 'u1_u2',
    userId: 'eu',
    nome: 'Ana',
    texto: 'Compartilhou uma publicação',
    status: StatusMensagem.visto,
    criadoEm: DateTime(2026, 12, 7, 9, 5),
    tipo: TipoMensagem.publicacao,
    publicacao: publicacao,
  );

  testWidgets('mensagem de publicação mostra o card no lugar do texto', (
    tester,
  ) async {
    await montar(
      tester,
      mensagem: compartilhada(
        publicacao: const PublicacaoCompartilhada(
          id: 'pub-1',
          autorNome: 'Carlos',
          descricao: 'Tucunaré na represa',
        ),
      ),
      ehMinha: true,
    );

    expect(find.byType(CardPublicacaoCompartilhada), findsOneWidget);
    expect(find.text('Carlos'), findsOneWidget);
    expect(find.text('Compartilhou uma publicação'), findsNothing);
    expect(find.text('09:05'), findsOneWidget);
    expect(find.byIcon(Icons.done_all), findsOneWidget);
  });

  testWidgets('publicação excluída mostra o card indisponível', (tester) async {
    await montar(tester, mensagem: compartilhada(), ehMinha: false);

    expect(find.text('Publicação indisponível'), findsOneWidget);
    expect(find.text('Compartilhou uma publicação'), findsNothing);
  });

  testWidgets('mensagem de foto mostra a foto no lugar do texto', (
    tester,
  ) async {
    await montar(
      tester,
      mensagem: Mensagem(
        id: 'm3',
        chatId: 'u1_u2',
        userId: 'eu',
        nome: 'Ana',
        texto: 'Enviou uma foto',
        status: StatusMensagem.visto,
        criadoEm: DateTime(2026, 12, 8, 9, 5),
        tipo: TipoMensagem.imagem,
        imagem: const ImagemMensagem(
          url: 'https://res.cloudinary.com/demo/image/upload/chat/abc.jpg',
          largura: 1200,
          altura: 900,
        ),
      ),
      ehMinha: true,
    );

    expect(find.byType(FotoMensagem), findsOneWidget);
    expect(find.text('Enviou uma foto'), findsNothing);
    expect(find.text('09:05'), findsOneWidget);
    expect(find.byIcon(Icons.done_all), findsOneWidget);
  });
}
