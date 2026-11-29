import 'dart:convert';
import 'package:html/parser.dart' as html_parser;
import '../../models/imovel.dart';
import '../proxy_http_service.dart';
import 'scraper_result.dart';
import 'scraper_utils.dart';

class BancoDoBrasilDriver {
  static const String baseUrl = 'https://seuimovelbb.com.br';

  static Future<ScraperResult> scrapeImoveis({
    required String uf,
    String? municipio,
    String? tipo,
    int pagina = 1,
    String? termoBusca,
    int? filtroId,
  }) async {
    final rawJson = await ProxyHttpService.postForm(
      '$baseUrl/catalogo',
      {
        'pagina': pagina.toString(),
        'contento': '40',
        'ordem': '1',
        'categorias': 'todas',
        'tipoVenda': 'todas',
        'localidade': uf.toUpperCase(),
        'texto': termoBusca ?? '',
      },
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': '$baseUrl/imoveis',
      },
    );

    if (rawJson == null || rawJson.isEmpty) {
      return ScraperResult.failure('bancodobrasil', 'Falha ao consultar catálogo do Banco do Brasil.', pagina: pagina);
    }

    try {
      final decoded = jsonDecode(rawJson);
      final html = (decoded['lista'] ?? '').toString();
      if (html.isEmpty) {
        return ScraperResult(success: true, data: const [], total: 0, paginaAtual: pagina, totalPaginas: 1, fonteSlug: 'bancodobrasil');
      }

      final doc = html_parser.parse(html);
      final List<Imovel> imoveis = [];
      final seen = <String>{};

      for (final a in doc.querySelectorAll('a[href*="/imovel"]')) {
        final href = a.attributes['href'] ?? '';
        if (href.isEmpty || seen.contains(href)) continue;
        seen.add(href);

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

        double? desconto;
        final mDesc = RegExp(r'(\d+)%').firstMatch(text);
        if (mDesc != null) {
          desconto = double.tryParse(mDesc.group(1)!);
        } else if (valAval != null && valAval > valLeilao) {
          desconto = double.parse((((valAval - valLeilao) / valAval) * 100).toStringAsFixed(1));
        }

        final imgEl = a.querySelector('img');
        var img = imgEl?.attributes['data-src'] ?? imgEl?.attributes['src'] ?? '';
        if (img.isNotEmpty && !img.startsWith('http')) img = '$baseUrl/$img';

        final fullLink = href.startsWith('http') ? href : '$baseUrl$href';
        final digits = href.replaceAll(RegExp(r'[^0-9]'), '');
        final hash = digits.isNotEmpty ? 'bb_$digits' : 'bb_${href.hashCode.abs()}';

        final titleText = a.querySelector('h2, h3, h4, .titulo, .title')?.text.trim() ?? '';
        final titulo = titleText.isNotEmpty ? titleText : 'Imóvel Banco do Brasil - ${uf.toUpperCase()}';

        final cityMatch = RegExp(r'([A-Za-zÀ-ÿ\s]+)\s*[-/]\s*' + uf.toUpperCase()).firstMatch(text);
        final cidade = cityMatch != null ? ScraperUtils.titleCase(cityMatch.group(1)!) : (municipio ?? '');

        imoveis.add(Imovel(
          hashImovel: hash,
          fonteSlug: 'bancodobrasil',
          filtroId: filtroId,
          titulo: titulo,
          tipo: tipo != null && tipo != 'todos' ? ScraperUtils.titleCase(tipo) : ScraperUtils.detectTipo('$titulo $text'),
          endereco: text.length > 140 ? text.substring(0, 140) : text,
          cidade: cidade,
          uf: uf.toUpperCase(),
          valorAvaliacao: valAval,
          valorLeilao: valLeilao,
          desconto: desconto,
          modalidade: 'Venda Direta Banco do Brasil',
          dataInclusao: ScraperUtils.todayFormatted(),
          nomeLeiloeiro: 'Banco do Brasil',
          linkLeiloeiro: baseUrl,
          linkOriginal: fullLink,
          imagem: img,
          status: 'ativo',
        ));
      }

      return ScraperResult(
        success: true,
        data: imoveis,
        total: imoveis.length,
        paginaAtual: pagina,
        totalPaginas: imoveis.length >= 30 ? pagina + 1 : pagina,
        fonteSlug: 'bancodobrasil',
      );
    } catch (e) {
      return ScraperResult.failure('bancodobrasil', 'Erro ao processar resposta do Banco do Brasil: $e', pagina: pagina);
    }
  }
}
