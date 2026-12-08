import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/domain/mensagem.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/card_publicacao_compartilhada.dart';
import 'package:pesque_fale_app/shared/widgets/imagem_placeholder.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const publicacao = PublicacaoCompartilhada(
    id: 'pub-1',
    autorNome: 'Carlos',
    descricao: 'Tucunaré de 3 kg na represa, logo cedo, com isca artificial',
  );

  late List<RouteSettings> rotasAbertas;

  setUp(() => rotasAbertas = []);

  Future<void> montar(
    WidgetTester tester, {
    PublicacaoCompartilhada? publicacao,
    ThemeData? tema,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        onGenerateRoute: (settings) {
          rotasAbertas.add(settings);
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('detalhe')),
          );
        },
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: CardPublicacaoCompartilhada(publicacao: publicacao),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('mostra o autor, a descrição em até 2 linhas e o convite', (
    tester,
  ) async {
    await montar(tester, publicacao: publicacao);

    expect(find.text('Carlos'), findsOneWidget);
    final descricao = tester.widget<Text>(find.text(publicacao.descricao!));
    expect(descricao.maxLines, 2);
    expect(descricao.overflow, TextOverflow.ellipsis);
    expect(find.text('Ver publicação'), findsOneWidget);
  });

  testWidgets('tocar abre o detalhe da publicação pelo id', (tester) async {
    await montar(tester, publicacao: publicacao);

    await tester.tap(find.byType(CardPublicacaoCompartilhada));
    await tester.pumpAndSettle();

    expect(rotasAbertas.single.name, '/publicacao/detalhe');
    expect(rotasAbertas.single.arguments, 'pub-1');
    expect(find.text('detalhe'), findsOneWidget);
  });

  testWidgets('é um botão para o leitor de tela', (tester) async {
    await montar(tester, publicacao: publicacao);

    expect(
      tester.getSemantics(find.byType(InkWell)),
      matchesSemantics(
        label: 'Publicação de Carlos. Ver publicação',
        isButton: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('alvo de toque tem pelo menos 48 de altura', (tester) async {
    await montar(
      tester,
      publicacao: const PublicacaoCompartilhada(
        id: 'pub-1',
        autorNome: 'Carlos',
      ),
    );

    expect(
      tester.getSize(find.byType(InkWell)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('sem foto, não mostra área de imagem', (tester) async {
    await montar(tester, publicacao: publicacao);

    expect(find.byType(Image), findsNothing);
  });

  testWidgets('foto que falha ao carregar mostra o fallback', (tester) async {
    await montar(
      tester,
      publicacao: const PublicacaoCompartilhada(
        id: 'pub-1',
        autorNome: 'Carlos',
        imagemUrl: 'https://res.cloudinary.com/demo/image/upload/pub.jpg',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ImagemIndisponivel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'publicação excluída mostra "Publicação indisponível" sem toque',
    (tester) async {
      await montar(tester);

      expect(find.text('Publicação indisponível'), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);

      await tester.tap(find.text('Publicação indisponível'));
      await tester.pumpAndSettle();
      expect(rotasAbertas, isEmpty);
    },
  );

  testWidgets('funciona no tema escuro', (tester) async {
    await montar(tester, publicacao: publicacao, tema: AppTheme.dark);

    expect(find.text('Carlos'), findsOneWidget);
    expect(find.text('Ver publicação'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
