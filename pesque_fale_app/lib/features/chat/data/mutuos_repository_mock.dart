import '../domain/contato_mutuo.dart';
import 'mutuos_repository.dart';

class MutuosRepositoryMock implements MutuosRepository {
  static const _delay = Duration(milliseconds: 400);

  static const _nomes = [
    'Adriana Souza',
    'Alexandre Lima',
    'Amanda Ribeiro',
    'Antônio Carlos',
    'Bruno Pescador',
    'Camila Duarte',
    'Carlos Eduardo',
    'Cláudia Martins',
    'Daniel Rocha',
    'Débora Nunes',
    'Eduardo Prado',
    'Fernanda Alves',
    'Gabriel Moreira',
    'Helena Castro',
    'Igor Batista',
    'Juliana Freitas',
    'Lucas Teixeira',
    'Marina Lopes',
    'Otávio Mendes',
    'Patrícia Gomes',
    'Rafael Barros',
    'Sandra Pires',
    'Tiago Cardoso',
    'Vanessa Rezende',
    'Wagner Fonseca',
  ];

  static final List<ContatoMutuo> _todos = [
    for (var i = 0; i < _nomes.length; i++)
      ContatoMutuo(
        id: 'mutuo_${i + 1}',
        nome: _nomes[i],
        username: _nomes[i].split(' ').first.toLowerCase(),
      ),
  ];

  @override
  Future<PaginaMutuos> listarSemConversa({
    required int pagina,
    required int porPagina,
  }) async {
    await Future.delayed(_delay);
    final inicio = (pagina - 1) * porPagina;
    final itens = _todos.skip(inicio).take(porPagina).toList();
    return PaginaMutuos(itens: itens, total: _todos.length);
  }
}
