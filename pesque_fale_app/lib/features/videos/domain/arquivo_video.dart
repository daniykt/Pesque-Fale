class ArquivoVideo {
  const ArquivoVideo({
    required this.nome,
    required this.tamanho,
    required this.abrir,
  });

  final String nome;
  final int tamanho;
  final Stream<List<int>> Function() abrir;
}
