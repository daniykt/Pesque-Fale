import 'dart:convert';

String jwtQueExpiraEm(DateTime expiraEm, {String sufixo = ''}) {
  String parte(Map<String, Object> dados) =>
      base64Url.encode(utf8.encode(jsonEncode(dados))).replaceAll('=', '');

  final exp = expiraEm.toUtc().millisecondsSinceEpoch ~/ 1000;
  return '${parte({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${parte({'id': 'u1', 'exp': exp})}.assinatura$sufixo';
}
