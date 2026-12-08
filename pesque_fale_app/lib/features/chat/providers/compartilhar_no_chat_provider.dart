import 'package:flutter/foundation.dart';

import '../data/compartilhar_repository.dart';
import '../domain/conversa.dart';

class CompartilharNoChatProvider extends ChangeNotifier {
  CompartilharNoChatProvider({required this.repository});

  final CompartilharRepository repository;

  String? _enviandoPara;
  bool _descartado = false;

  String? get enviandoPara => _enviandoPara;
  bool get enviando => _enviandoPara != null;

  Future<bool> enviar({
    required Conversa conversa,
    required String publicacaoId,
  }) async {
    if (enviando) return false;
    _enviandoPara = conversa.id;
    notifyListeners();
    try {
      await repository.enviarPublicacao(
        outroId: conversa.outroId,
        publicacaoId: publicacaoId,
      );
      return true;
    } finally {
      _enviandoPara = null;
      if (!_descartado) notifyListeners();
    }
  }

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }
}
