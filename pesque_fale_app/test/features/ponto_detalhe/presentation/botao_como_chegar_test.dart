import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/ponto.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/ponto_detalhe/presentation/widgets/botao_como_chegar.dart';
import 'package:pesque_fale_app/features/ponto_detalhe/presentation/widgets/ponto_acoes_row.dart';

const _ponto = Ponto(
  id: 'ponto-1',
  nome: 'Represa do Matão',
  latitude: -21.603612,
  longitude: -48.365871,
  cidade: 'Matão',
  estado: 'SP',
  tipo: TipoPonto.pesqueiro,
  criadoPor: 'ana',
);

class _AbridorFalso {
  _AbridorFalso({this.resultado = true});

  final bool resultado;
  final abertos = <Uri>[];

  Future<bool> call(Uri uri) async {
    abertos.add(uri);
    return resultado;
  }
}

Widget _app(Widget filho, {ThemeData? tema}) {
  return MaterialApp(
    theme: tema ?? AppTheme.light,
    home: Scaffold(body: Center(child: filho)),
  );
}

Future<void> _abrirSheet(WidgetTester tester) async {
  await tester.tap(find.text('Como chegar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('o botão tem pelo menos 48 dp de altura', (tester) async {
    await tester.pumpWidget(
      _app(BotaoComoChegar(ponto: _ponto, abrir: _AbridorFalso().call)),
    );

    final tamanho = tester.getSize(
      find.byKey(const ValueKey('botao-como-chegar')),
    );
    expect(tamanho.height, greaterThanOrEqualTo(48));
  });

  testWidgets('tocar abre a sheet com Google Maps e Waze', (tester) async {
    await tester.pumpWidget(
      _app(BotaoComoChegar(ponto: _ponto, abrir: _AbridorFalso().call)),
    );

    await _abrirSheet(tester);

    expect(find.text('Abrir a rota no aplicativo'), findsOneWidget);
    expect(find.text('Google Maps'), findsOneWidget);
    expect(find.text('Waze'), findsOneWidget);
    for (final chave in ['como-chegar-googleMaps', 'como-chegar-waze']) {
      expect(
        tester.getSize(find.byKey(ValueKey(chave))).height,
        greaterThanOrEqualTo(48),
      );
    }
  });

  testWidgets('Google Maps abre a rota até o ponto e fecha a sheet', (
    tester,
  ) async {
    final abridor = _AbridorFalso();
    await tester.pumpWidget(
      _app(BotaoComoChegar(ponto: _ponto, abrir: abridor.call)),
    );

    await _abrirSheet(tester);
    await tester.tap(find.text('Google Maps'));
    await tester.pumpAndSettle();

    expect(abridor.abertos, [
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=-21.603612,-48.365871',
      ),
    ]);
    expect(find.text('Abrir a rota no aplicativo'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Waze abre a navegação até o ponto', (tester) async {
    final abridor = _AbridorFalso();
    await tester.pumpWidget(
      _app(BotaoComoChegar(ponto: _ponto, abrir: abridor.call)),
    );

    await _abrirSheet(tester);
    await tester.tap(find.text('Waze'));
    await tester.pumpAndSettle();

    expect(abridor.abertos, [
      Uri.parse('https://waze.com/ul?ll=-21.603612,-48.365871&navigate=yes'),
    ]);
  });

  testWidgets('fechar a sheet sem escolher não abre nada', (tester) async {
    final abridor = _AbridorFalso();
    await tester.pumpWidget(
      _app(BotaoComoChegar(ponto: _ponto, abrir: abridor.call)),
    );

    await _abrirSheet(tester);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('Abrir a rota no aplicativo'), findsNothing);
    expect(abridor.abertos, isEmpty);
  });

  testWidgets('se o link não abrir, mostra o aviso com o nome do app', (
    tester,
  ) async {
    final abridor = _AbridorFalso(resultado: false);
    await tester.pumpWidget(
      _app(BotaoComoChegar(ponto: _ponto, abrir: abridor.call)),
    );

    await _abrirSheet(tester);
    await tester.tap(find.text('Waze'));
    await tester.pump();

    expect(
      find.text(
        'Não foi possível abrir o Waze. Tente de novo ou use outro aplicativo.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('funciona no tema escuro', (tester) async {
    final abridor = _AbridorFalso();
    await tester.pumpWidget(
      _app(
        BotaoComoChegar(ponto: _ponto, abrir: abridor.call),
        tema: AppTheme.dark,
      ),
    );

    await _abrirSheet(tester);
    await tester.tap(find.text('Google Maps'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(abridor.abertos, hasLength(1));
  });

  testWidgets(
    'no detalhe, "Como chegar" fica abaixo de Avaliar e Ver no mapa',
    (tester) async {
      await tester.pumpWidget(_app(const PontoAcoesRow(ponto: _ponto)));

      final comoChegar = tester.getRect(find.text('Como chegar'));
      final avaliar = tester.getRect(find.text('Avaliar'));
      final botao = tester.getRect(
        find.byKey(const ValueKey('botao-como-chegar')),
      );
      final linha = tester.getRect(find.byType(PontoAcoesRow));

      expect(comoChegar.top, greaterThan(avaliar.bottom));
      expect(botao.width, closeTo(linha.width - 32, 0.5));
    },
  );

  testWidgets('sem coordenada (0, 0), o detalhe não mostra "Como chegar"', (
    tester,
  ) async {
    const semCoordenada = Ponto(
      id: 'ponto-2',
      nome: 'Ponto sem coordenada',
      latitude: 0,
      longitude: 0,
      cidade: 'Matão',
      estado: 'SP',
      tipo: TipoPonto.pesqueiro,
      criadoPor: 'ana',
    );

    await tester.pumpWidget(_app(const PontoAcoesRow(ponto: semCoordenada)));

    expect(find.text('Avaliar'), findsOneWidget);
    expect(find.text('Ver no mapa'), findsOneWidget);
    expect(find.byType(BotaoComoChegar), findsNothing);
  });

  testWidgets('com só uma das coordenadas em 0, o botão aparece', (
    tester,
  ) async {
    const naLinhaDoEquador = Ponto(
      id: 'ponto-3',
      nome: 'Ponto no equador',
      latitude: 0,
      longitude: -48.365871,
      cidade: 'Macapá',
      estado: 'AP',
      tipo: TipoPonto.pesqueiro,
      criadoPor: 'ana',
    );

    await tester.pumpWidget(_app(const PontoAcoesRow(ponto: naLinhaDoEquador)));

    expect(find.byType(BotaoComoChegar), findsOneWidget);
  });
}
