import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/escolher_foto_chat.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/previa_foto_page.dart';

class _FakeImagePicker {
  _FakeImagePicker() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canal, _responder);
  }

  static const _canal = MethodChannel('plugins.flutter.io/image_picker');

  final List<Map<Object?, Object?>> chamadas = [];
  String? proximoCaminho;

  Future<dynamic> _responder(MethodCall call) async {
    if (call.method != 'pickImage') return null;
    chamadas.add(call.arguments as Map<Object?, Object?>);
    return proximoCaminho;
  }

  void desligar() => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .setMockMethodCallHandler(_canal, null);
}

Future<String> _criarArquivo(String nome, int tamanho) async {
  final pasta = await Directory.systemTemp.createTemp('foto_chat_test_');
  final arquivo = File('${pasta.path}${Platform.pathSeparator}$nome');
  await arquivo.writeAsBytes(List.filled(tamanho, 7));
  return arquivo.path;
}

Future<void> _esperar(WidgetTester tester, bool Function() condicao) async {
  for (var tentativa = 0; !condicao(); tentativa++) {
    if (tentativa == 200) throw TimeoutException('condição não atingida');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late _FakeImagePicker picker;
  late List<FotoEscolhida?> resultados;

  setUp(() {
    picker = _FakeImagePicker();
    resultados = [];
  });

  tearDown(() => picker.desligar());

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  resultados.add(await EscolherFotoChat.escolher(context)),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> escolherDaGaleria(WidgetTester tester) async {
    await tester.tap(find.text('Escolher da galeria'));
    await _esperar(
      tester,
      () =>
          find.byType(PreviaFotoPage).evaluate().isNotEmpty ||
          resultados.isNotEmpty,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('pergunta a origem com câmera e galeria', (tester) async {
    await abrir(tester);

    expect(find.text('Tirar foto'), findsOneWidget);
    expect(find.text('Escolher da galeria'), findsOneWidget);
  });

  testWidgets('pede ao picker qualidade 85 e lado máximo 1600', (tester) async {
    picker.proximoCaminho = await tester.runAsync(
      () => _criarArquivo('foto.jpg', 10),
    );
    await abrir(tester);

    await escolherDaGaleria(tester);

    final chamada = picker.chamadas.single;
    expect(chamada['source'], ImageSource.gallery.index);
    expect(chamada['imageQuality'], 85);
    expect(chamada['maxWidth'], 1600.0);
    expect(chamada['maxHeight'], 1600.0);
  });

  testWidgets('Enviar na prévia devolve os bytes e o nome do arquivo', (
    tester,
  ) async {
    picker.proximoCaminho = await tester.runAsync(
      () => _criarArquivo('foto.jpg', 10),
    );
    await abrir(tester);
    await escolherDaGaleria(tester);

    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();

    final foto = resultados.single!;
    expect(foto.nomeArquivo, 'foto.jpg');
    expect(foto.bytes, List.filled(10, 7));
  });

  testWidgets('Cancelar na prévia não devolve nada', (tester) async {
    picker.proximoCaminho = await tester.runAsync(
      () => _criarArquivo('foto.jpg', 10),
    );
    await abrir(tester);
    await escolherDaGaleria(tester);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(resultados, [null]);
  });

  testWidgets('fechar a escolha de origem não abre o picker', (tester) async {
    await abrir(tester);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(resultados, [null]);
    expect(picker.chamadas, isEmpty);
  });

  testWidgets('cancelar no picker não abre a prévia', (tester) async {
    await abrir(tester);

    await escolherDaGaleria(tester);

    expect(resultados, [null]);
    expect(find.byType(PreviaFotoPage), findsNothing);
  });

  testWidgets('formato não aceito avisa e não abre a prévia', (tester) async {
    picker.proximoCaminho = await tester.runAsync(
      () => _criarArquivo('foto.gif', 10),
    );
    await abrir(tester);

    await escolherDaGaleria(tester);

    expect(resultados, [null]);
    expect(find.byType(PreviaFotoPage), findsNothing);
    expect(
      find.text('Formato não suportado. Use JPG, PNG ou WebP.'),
      findsOneWidget,
    );
  });

  testWidgets('foto acima de 5 MB avisa e não abre a prévia', (tester) async {
    picker.proximoCaminho = await tester.runAsync(
      () => _criarArquivo('foto.jpg', 5 * 1024 * 1024 + 1),
    );
    await abrir(tester);

    await escolherDaGaleria(tester);

    expect(resultados, [null]);
    expect(find.byType(PreviaFotoPage), findsNothing);
    expect(find.text('A foto deve ter no máximo 5 MB.'), findsOneWidget);
  });
}
