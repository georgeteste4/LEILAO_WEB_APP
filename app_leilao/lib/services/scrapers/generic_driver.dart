import 'package:html/parser.dart' as html_parser;
import '../../database/db_helper.dart';
import '../../models/imovel.dart';
import '../proxy_http_service.dart';
import 'leilao_imovel_driver.dart';
import 'scraper_result.dart';
import 'scraper_utils.dart';

class GenericDriver {
  static Future<ScraperResult> scrapeImoveis({
    required String fonteSlug,
    required String uf,
    String? municipio,
    String? tipo,
    int pagina = 1,
    String? termoBusca,
    String? dataFinal,
    int? filtroId,
  }) async {
    final fonte = await DBHelper.instance.getFonteBySlug(fonteSlug);
    final urlBase = fonte?.urlBase ?? '';

    if (urlBase.isNotEmpty && urlBase.startsWith('http')) {
      final html = await ProxyHttpService.fetch(urlBase);
      if (html != null && html.isNotEmpty) {
        final doc = html_parser.parse(html);
        final List<Imovel> imoveis = [];
        final seen = <String>{};
        final uriBase = Uri.tryParse(urlBase);
        final origin = uriBase != null ? '${uriBase.scheme}://${uriBase.host}' : urlBase;

        for (final a in doc.querySelectorAll('a[href*="imovel"], a[href*="lote"], a[href*="leilao"]')) {
          var href = a.attributes['href'] ?? '';
          if (href.isEmpty || seen.contains(href) || href == '#') continue;
          seen.add(href);
          if (href.startsWith('/')) href = '$origin$href';

          final text = a.text.replaceAll(RegExp(r'\s+'), ' ').trim();
          final precos = RegExp(r'R\$\s*[\d.,]+')
              .allMatches(text)
              .map((m) => ScraperUtils.parseMoney(m.group(0)))
              .whereType<double>()
              .toList();
          if (precos.isEmpty) continue;
          precos.sort();
          final valLeilao = precos.first;
          final valAval = precos.length > 1 ? precos.last : null;

          imoveis.add(Imovel(
            hashImovel: '${fonteSlug}_${href.hashCode.abs()}',
            fonteSlug: fonteSlug,
            filtroId: filtroId,
            titulo: text.length > 12 ? text.substring(0, text.length > 95 ? 95 : text.length) : '${fonte?.nome ?? fonteSlug} - Imóvel',
            tipo: ScraperUtils.detectTipo('$text $href'),
            endereco: '',
            cidade: municipio ?? '',
            uf: uf.toUpperCase(),
            valorAvaliacao: valAval,
            valorLeilao: valLeilao,
            desconto: (valAval != null && valAval > valLeilao) ? double.parse((((valAval - valLeilao) / valAval) * 100).toStringAsFixed(1)) : null,
            modalidade: ScraperUtils.detectModalidade(text),
            dataInclusao: ScraperUtils.todayFormatted(),
            nomeLeiloeiro: fonte?.nome ?? fonteSlug,
            linkLeiloeiro: urlBase,
            linkOriginal: href,
            imagem: a.querySelector('img')?.attributes['src'] ?? '',
            status: 'ativo',
          ));
        }
        if (imoveis.isNotEmpty) {
          return ScraperResult(
            success: true,
            data: imoveis,
            total: imoveis.length,
            paginaAtual: pagina,
            totalPaginas: 1,
            fonteSlug: fonteSlug,
          );
        }
      }
    }

    // Fallback inteligente para Leilão Imóvel mantendo o filtro do usuário
    return await LeilaoImovelDriver.scrapeImoveis(
      uf: uf,
      municipio: municipio,
      tipo: tipo,
      pagina: pagina,
      termoBusca: termoBusca,
      dataFinal: dataFinal,
      filtroId: filtroId,
      fonteSlug: fonteSlug,
    );
  }
}
