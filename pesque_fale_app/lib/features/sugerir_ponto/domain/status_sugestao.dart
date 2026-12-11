enum StatusSugestao {
  pendente('pendente', 'Em análise'),
  aprovada('aprovada', 'Aprovada'),
  rejeitada('rejeitada', 'Não aprovada');

  const StatusSugestao(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static StatusSugestao fromApi(String? v) {
    for (final status in StatusSugestao.values) {
      if (status.apiValue == v) return status;
    }
    return StatusSugestao.pendente;
  }
}
