import 'auth_result.dart';

sealed class ResultadoSessao {
  const ResultadoSessao();
}

class SessaoRestaurada extends ResultadoSessao {
  const SessaoRestaurada(this.authResult);

  final AuthResult authResult;
}

class SessaoAusente extends ResultadoSessao {
  const SessaoAusente();
}

class SessaoExpirada extends ResultadoSessao {
  const SessaoExpirada();
}

class SessaoSemConexao extends ResultadoSessao {
  const SessaoSemConexao();
}
