import '../../models/imovel.dart';

class ScraperResult {
  final bool success;
  final List<Imovel> data;
  final int total;
  final int paginaAtual;
  final int totalPaginas;
  final String fonteSlug;
  final String? error;

  const ScraperResult({
    required this.success,
    required this.data,
    required this.total,
    required this.paginaAtual,
    required this.totalPaginas,
    required this.fonteSlug,
    this.error,
  });

  factory ScraperResult.failure(String fonteSlug, String error, {int pagina = 1}) {
    return ScraperResult(
      success: false,
      data: const [],
      total: 0,
      paginaAtual: pagina,
      totalPaginas: 1,
      fonteSlug: fonteSlug,
      error: error,
    );
  }
}
