import '../models/imovel.dart';
import 'proxy_http_service.dart';
import 'scrapers/leilao_imovel_driver.dart';
import 'scrapers/scraper_dispatcher.dart';
import 'scrapers/scraper_result.dart';

/// Fachada unificada de scraping mantendo compatibilidade com os drivers específicos
class ScraperService {
  static Future<Map<String, dynamic>> testarChave(String provedor, String token) {
    return ProxyHttpService.testarChave(provedor, token);
  }

  static Future<List<Map<String, dynamic>>> getMunicipiosOnline(String uf) {
    return LeilaoImovelDriver.getMunicipios(uf);
  }

  static Future<ScraperResult> scrapeOnline({
    required String fonteSlug,
    required String uf,
    String? municipio,
    String? tipo,
    int pagina = 1,
    String? termoBusca,
    String? dataFinal,
  }) {
    return ScraperDispatcher.scrape(
      fonteSlug: fonteSlug,
      uf: uf,
      municipio: municipio,
      tipo: tipo,
      pagina: pagina,
      termoBusca: termoBusca,
      dataFinal: dataFinal,
    );
  }

  static Future<Map<String, String?>> fetchDetalhes(Imovel imovel) {
    return ScraperDispatcher.scrapeDetalhes(imovel);
  }
}
