import '../../models/imovel.dart';
import 'banco_do_brasil_driver.dart';
import 'caixa_driver.dart';
import 'generic_driver.dart';
import 'leilao_imovel_driver.dart';
import 'scraper_result.dart';
import 'smart_leiloes_driver.dart';
import 'zukerman_driver.dart';

class ScraperDispatcher {
  static Future<ScraperResult> scrape({
    required String fonteSlug,
    required String uf,
    String? municipio,
    String? tipo,
    int pagina = 1,
    String? termoBusca,
    String? dataFinal,
    int? filtroId,
  }) async {
    final slug = fonteSlug.toLowerCase().trim();
    switch (slug) {
      case 'caixa':
        return await CaixaDriver.scrapeImoveis(
          uf: uf,
          municipio: municipio,
          tipo: tipo,
          pagina: pagina,
          termoBusca: termoBusca,
          dataFinal: dataFinal,
          filtroId: filtroId,
        );
      case 'leilaoimovel':
        return await LeilaoImovelDriver.scrapeImoveis(
          uf: uf,
          municipio: municipio,
          tipo: tipo,
          pagina: pagina,
          termoBusca: termoBusca,
          dataFinal: dataFinal,
          filtroId: filtroId,
        );
      case 'bancodobrasil':
        return await BancoDoBrasilDriver.scrapeImoveis(
          uf: uf,
          municipio: municipio,
          tipo: tipo,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      case 'zukerman':
        return await ZukermanDriver.scrapeImoveis(
          fonteSlug: 'zukerman',
          leiloeiroNome: 'Zukerman Leilões',
          uf: uf,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      case 'santander':
        return await ZukermanDriver.scrapeImoveis(
          fonteSlug: 'santander',
          leiloeiroNome: 'Banco Santander',
          uf: uf,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      case 'bradesco':
        return await ZukermanDriver.scrapeImoveis(
          fonteSlug: 'bradesco',
          leiloeiroNome: 'Banco Bradesco',
          uf: uf,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      case 'itau':
        return await ZukermanDriver.scrapeImoveis(
          fonteSlug: 'itau',
          leiloeiroNome: 'Banco Itaú',
          uf: uf,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      case 'bancointer':
        return await ZukermanDriver.scrapeImoveis(
          fonteSlug: 'bancointer',
          leiloeiroNome: 'Banco Inter',
          uf: uf,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      case 'sicredi':
        return await ZukermanDriver.scrapeImoveis(
          fonteSlug: 'sicredi',
          leiloeiroNome: 'Sicredi',
          uf: uf,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      case 'smartleiloescaixa':
        return await SmartLeiloesDriver.scrapeImoveis(
          uf: uf,
          municipio: municipio,
          tipo: tipo,
          pagina: pagina,
          termoBusca: termoBusca,
          filtroId: filtroId,
        );
      default:
        return await GenericDriver.scrapeImoveis(
          fonteSlug: slug,
          uf: uf,
          municipio: municipio,
          tipo: tipo,
          pagina: pagina,
          termoBusca: termoBusca,
          dataFinal: dataFinal,
          filtroId: filtroId,
        );
    }
  }

  static Future<Map<String, String?>> scrapeDetalhes(Imovel imovel) async {
    final slug = imovel.fonteSlug.toLowerCase();
    if (slug == 'caixa') {
      return await CaixaDriver.scrapeDetalhes(imovel.linkOriginal);
    }
    if (['zukerman', 'santander', 'bradesco', 'itau', 'bancointer', 'sicredi'].contains(slug)) {
      return await ZukermanDriver.scrapeDetalhes(
        imovel.linkOriginal,
        leiloeiro: imovel.nomeLeiloeiro ?? 'Portal Zuk',
      );
    }
    return await LeilaoImovelDriver.scrapeDetalhes(imovel.linkOriginal);
  }
}
