import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart';
import '../../models/imovel.dart';
import '../proxy_http_service.dart';
import 'scraper_result.dart';
import 'scraper_utils.dart';

class ZukermanDriver {
  static const String baseUrl = 'https://www.portalzuk.com.br';

  static Future<ScraperResult> scrapeImoveis({
    required String fonteSlug,
    required String leiloeiroNome,
    required String uf,
    int pagina = 1,
    String? termoBusca,
    int? filtroId,
  }) async {
    final cleanUf = uf.toLowerCase().trim();
    String targetUrl;

    switch (fonteSlug) {
      case 'santander':
        targetUrl = '$baseUrl/leilao-de-imoveis/v/banco-santander';
        break;
      case 'bradesco':
        targetUrl = '$baseUrl/leilao-de-imoveis/v/banco-bradesco';
        break;
      case 'itau':
        targetUrl = '$baseUrl/leilao-de-imoveis/v/banco-itau';
        break;
      case 'bancointer':
        targetUrl = '$baseUrl/leilao-de-imoveis/v/creditas';
        break;
      case 'sicredi':
        targetUrl = '$baseUrl/leilao-de-imoveis/v/banco-sicoob';
        break;
      default:
        targetUrl = '$baseUrl/leilao-de-imoveis/u/todos-imoveis/$cleanUf';
    }

    if (pagina > 1) targetUrl += '?pagina=$pagina';

    var list = await _parseZukUrl(
      targetUrl,
      uf: uf,
      fonteSlug: fonteSlug,
      leiloeiro: leiloeiroNome,
      termoBusca: termoBusca,
      filtroId: filtroId,
    );

    if (list.isEmpty && fonteSlug != 'zukerman') {
      var fallbackUrl = '$baseUrl/leilao-de-imoveis/u/todos-imoveis/$cleanUf';
      if (pagina > 1) fallbackUrl += '?pagina=$pagina';
      list = await _parseZukUrl(
        fallbackUrl,
        uf: uf,
        fonteSlug: fonteSlug,
        leiloeiro: leiloeiroNome,
        termoBusca: termoBusca,
        filtroId: filtroId,
      );
    }

    return ScraperResult(
      success: true,
      data: list,
      total: list.length,
      paginaAtual: pagina,
      totalPaginas: list.length >= 20 ? pagina + 1 : pagina,
      fonteSlug: fonteSlug,
    );
  }

  static Future<List<Imovel>> _parseZukUrl(
    String targetUrl, {
    required String uf,
    required String fonteSlug,
    required String leiloeiro,
    String? termoBusca,
    int? filtroId,
  }) async {
    final html = await ProxyHttpService.fetch(targetUrl);
    if (html == null || html.isEmpty) return [];

    final doc = html_parser.parse(html);
    final List<Imovel> imoveis = [];
    final seen = <String>{};

    for (final a in doc.querySelectorAll('a[href*="/imovel/"]')) {
      var href = a.attributes['href'] ?? '';
      if (href.isEmpty || seen.contains(href)) continue;
      seen.add(href);
      if (!href.startsWith('http')) href = '$baseUrl$href';

      // Subir até o card pai para extrair imagem, preços, datas e título completos
      Element? parent = a;
      for (int k = 0; k < 6; k++) {
        if (parent?.parent == null) break;
        parent = parent!.parent;
        final cls = parent?.className ?? '';
        if (cls.contains('card') || cls.contains('item') || cls.contains('col-')) break;
      }

      final container = parent ?? a;
      final cardText = container.text.replaceAll(RegExp(r'\s+'), ' ').trim();

      if (termoBusca != null && termoBusca.trim().isNotEmpty) {
        if (!cardText.toLowerCase().contains(termoBusca.trim().toLowerCase())) continue;
      }

      final urlMatch = RegExp(r'/imovel/([a-zA-Z]{2})/([^/]+)/([^/]+)/([^/]+)/').firstMatch(href);
      String cardUf = uf.toUpperCase();
      String cidade = '';
      String bairro = '';
      String rua = '';

      if (urlMatch != null) {
        cardUf = urlMatch.group(1)!.toUpperCase();
        if (fonteSlug == 'zukerman' && cardUf != uf.toUpperCase()) continue;
        cidade = ScraperUtils.titleCase(urlMatch.group(2)!.replaceAll('-', ' '));
        bairro = ScraperUtils.titleCase(urlMatch.group(3)!.replaceAll('-', ' '));
        rua = ScraperUtils.titleCase(urlMatch.group(4)!.replaceAll('-', ' '));
      }

      final titleNode = container.querySelector('h2, h3, h4, p.title');
      String titulo = titleNode?.text.trim() ?? '';
      if (titulo.length < 5) {
        titulo = '${ScraperUtils.detectTipo('$cardText $href')} em ${cidade.isNotEmpty ? cidade : cardUf}';
        if (rua.isNotEmpty) titulo += ' - $rua';
      }

      final imgNode = container.querySelector('img[src], img[data-src]');
      final imagem = imgNode?.attributes['data-src'] ?? imgNode?.attributes['src'] ?? '';

      // Extrair preços reais do card
      double? valLeilao;
      double? valAvaliacao;
      double? desconto;
      final prices = RegExp(r'R\$\s*([\d.,]+)')
          .allMatches(cardText)
          .map((m) => ScraperUtils.parseMoney(m.group(0)))
          .where((v) => v != null && v > 1000)
          .cast<double>()
          .toList();
      if (prices.isNotEmpty) {
        prices.sort();
        valLeilao = prices.first;
        if (prices.length > 1) {
          valAvaliacao = prices.last;
          if (valAvaliacao > valLeilao) {
            desconto = double.parse((((valAvaliacao - valLeilao) / valAvaliacao) * 100).toStringAsFixed(1));
          }
        }
      }

      final mDate = RegExp(r'(\d{2}/\d{2}/\d{4})').firstMatch(cardText);
      final dataEnc = mDate?.group(1);

      final endereco = rua.isNotEmpty
          ? '$rua - $bairro, $cidade/$cardUf'
          : (bairro.isNotEmpty ? '$bairro, $cidade/$cardUf' : '$cidade/$cardUf');

      imoveis.add(Imovel(
        hashImovel: 'zuk_${href.hashCode.abs()}',
        fonteSlug: fonteSlug,
        filtroId: filtroId,
        titulo: titulo,
        tipo: ScraperUtils.detectTipo('$cardText $href'),
        endereco: endereco,
        cidade: cidade,
        uf: cardUf,
        valorAvaliacao: valAvaliacao,
        valorLeilao: valLeilao,
        desconto: desconto,
        modalidade: 'Leilão $leiloeiro',
        dataEncerramento: dataEnc,
        dataInclusao: ScraperUtils.todayFormatted(),
        edital: href,
        nomeLeiloeiro: leiloeiro,
        linkLeiloeiro: baseUrl,
        linkOriginal: href,
        imagem: imagem,
        status: 'ativo',
      ));
    }

    return imoveis;
  }

  static Future<Map<String, String?>> scrapeDetalhes(String url, {String leiloeiro = 'Zukerman Leilões'}) async {
    final html = await ProxyHttpService.fetch(url);
    if (html == null || html.isEmpty) return {};
    final doc = html_parser.parse(html);

    String? edital;
    String? linkMatricula;
    for (final a in doc.querySelectorAll('a')) {
      final href = a.attributes['href'] ?? '';
      final txt = a.text.toLowerCase();
      if (edital == null && (txt.contains('edital') || href.toLowerCase().contains('edital'))) {
        edital = href.startsWith('http') ? href : '$baseUrl/${href.replaceFirst(RegExp(r'^/'), '')}';
      }
      if (linkMatricula == null && (txt.contains('matrícula') || txt.contains('matricula') || href.toLowerCase().contains('matricula'))) {
        linkMatricula = href.startsWith('http') ? href : '$baseUrl/${href.replaceFirst(RegExp(r'^/'), '')}';
      }
    }

    String? descricao;
    for (final sel in ['.description', '.property-description', '#descricao', '.card-description']) {
      final el = doc.querySelector(sel);
      if (el != null && el.text.trim().length > 20) {
        descricao = el.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        break;
      }
    }

    return {
      'edital': edital ?? url,
      'link_matricula': linkMatricula,
      'nome_leiloeiro': leiloeiro,
      'link_leiloeiro': baseUrl,
      'descricao': descricao,
    };
  }
}
