import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';
import 'package:pesque_fale_app/features/chat/providers/compartilhar_no_chat_provider.dart';

import '../support/fakes_compartilhar.dart';

void main() {
  late FakeCompartilharRepository repo;
  late CompartilharNoChatProvider provider;

  setUp(() {
    repo = FakeCompartilharRepository();
    provider = CompartilharNoChatProvider(repository: repo);
  });

  test('envia para a pessoa escolhida', () async {
    final enviou = await provider.enviar(
      outroId: 'user-2',
      publicacaoId: 'pub-1',
    );

    expect(enviou, isTrue);
    expect(repo.envios, [('user-2', 'pub-1')]);
    expect(provider.enviando, isFalse);
  });

  test('marca a pessoa enquanto envia e ignora um segundo envio', () async {
    repo.pendente = Completer<void>();

    final primeiro = provider.enviar(outroId: 'user-2', publicacaoId: 'pub-1');
    expect(provider.enviandoPara, 'user-2');

    final segundo = await provider.enviar(
      outroId: 'user-2',
      publicacaoId: 'pub-1',
    );
    expect(segundo, isFalse);

    repo.pendente!.complete();
    expect(await primeiro, isTrue);
    expect(repo.envios, hasLength(1));
    expect(provider.enviandoPara, isNull);
  });

  test('erro do repositório sobe e libera um novo envio', () async {
    repo.erro = const SemMutualFollowException();

    await expectLater(
      provider.enviar(outroId: 'user-2', publicacaoId: 'pub-1'),
      throwsA(isA<SemMutualFollowException>()),
    );
    expect(provider.enviando, isFalse);
  });

  test('terminar o envio depois do dispose não quebra', () async {
    repo.pendente = Completer<void>();
    final envio = provider.enviar(outroId: 'user-2', publicacaoId: 'pub-1');

    provider.dispose();
    repo.pendente!.complete();

    expect(await envio, isTrue);
  });
}
