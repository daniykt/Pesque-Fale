class DispositivoPushException implements Exception {
  const DispositivoPushException(this.statusCode);

  final int? statusCode;

  @override
  String toString() => 'Falha ao atualizar o dispositivo de push.';
}
