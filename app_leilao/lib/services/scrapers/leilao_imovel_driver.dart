import 'dart:convert';
import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart';
import '../../database/db_helper.dart';
import '../../models/imovel.dart';
import '../proxy_http_service.dart';
import 'scraper_result.dart';
import 'scraper_utils.dart';

class LeilaoImovelDriver {
  static const String baseUrl = 'https://www.leilaoimovel.com.br';
  static const String leilaoPath = '/leilao-de-imoveis';

  static Future<List<Map<String, dynamic>>> getMunicipios(String uf) async {
    final cleanUf = uf.toLowerCase().trim();
    if (cleanUf.length != 2) return [];

    final cacheKey = 'municipios_v4_$cleanUf';
    final cached = await DBHelper.instance.getCache(cacheKey);
    if (cached != null) {
      try {
        final List<dynamic> list = jsonDecode(cached);
        return list.cast<Map<String, dynamic>>();
      } catch (_) {}
    }

    final raw = await ProxyHttpService.fetch('$baseUrl/getAllCities', tryDirectFirst: true);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      final List<dynamic> locations = (decoded is Map ? decoded['locations'] : decoded) ?? [];
      final ufUpper = cleanUf.toUpperCase();
      final List<Map<String, dynamic>> result = [];

      for (final item in locations) {
        if (item is! Map) continue;
        final cidadeUf = (item['state'] ?? item['uf'] ?? '').toString().toUpperCase();
        if (cidadeUf != ufUpper) continue;

        final rawName = (item['name'] ?? '').toString();
        var nomeLimpo = rawName.replaceAll(RegExp(r'/[A-Z]{2}\s*\(\d+\)$', caseSensitive: false), '');
        nomeLimpo = nomeLimpo.replaceAll(RegExp(r'\s*\(\d+\)$'), '').trim();
        if (nomeLimpo.isEmpty) continue;

        final qty = int.tryParse((item['qty'] ?? '0').toString()) ?? 0;
        result.add({
          'nome': nomeLimpo,
          'slug': ScraperUtils.slugify(nomeLimpo),
          'qty': qty,
          'uf': ufUpper,
        });
      }

      result.sort((a, b) => (a['nome'] as String).compareTo(b['nome'] as String));
      if (result.isNotEmpty) {
        await DBHelper.instance.setCache(cacheKey, jsonEncode(result), ttl: const Duration(hours: 12));
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  static Future<ScraperResult> scrapeImoveis({
    required String uf,
    String? municipio,
    String? tipo,
    int pagina = 1,
    String? termoBusca,
    String? dataFinal,
    int? filtroId,
    String fonteSlug = 'leilaoimovel',
  }) async {
    final cleanUf = uf.toLowerCase().trim();
    if (cleanUf.length != 2) {
      return ScraperResult.failure(fonteSlug, 'UF inválida: $uf');
    }

    String path = '$leilaoPath/$cleanUf';
    if (municipio != null && municipio.trim().isNotEmpty && !municipio.contains(',')) {
      path = '$leilaoPath/${ScraperUtils.slugify(municipio)}/$cleanUf';
    }

    final params = <String>[];
    if (termoBusca != null && termoBusca.trim().isNotEmpty) {
      params.add('s=${Uri.encodeQueryComponent(termoBusca.trim())}');
    }
    if (dataFinal != null && dataFinal.trim().isNotEmpty) {
      var fmtDate = dataFinal.trim();
      final dm = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(fmtDate);
      if (dm != null) fmtDate = '${dm.group(3)}-${dm.group(2)}-${dm.group(1)}';
      params.add('data_final_leilao=${Uri.encodeQueryComponent(fmtDate)}');
    }
    if (pagina > 1) params.add('pag=$pagina');
    if (tipo != null && tipo.trim().isNotEmpty && tipo != 'todos') {
      params.add('tipo=${Uri.encodeQueryComponent(tipo.toLowerCase().trim())}');
    }

    final targetUrl = '$baseUrl$path${params.isNotEmpty ? '?${params.join('&')}' : ''}';
    final html = await ProxyHttpService.fetch(targetUrl);
    if (html == null || html.isEmpty) {
      return ScraperResult.failure(fonteSlug, 'Não foi possível carregar $targetUrl via proxy.', pagina: pagina);
    }

    final doc = html_parser.parse(html);
    final boxes = doc.querySelectorAll('div.place-box');
    final List<Imovel> imoveis = [];
    final seen = <String>{};

    if (boxes.isNotEmpty) {
      for (final box in boxes) {
        final linkEl = box.querySelector('a[href*="/imovel/"]');
        if (linkEl == null) continue;
        var link = linkEl.attributes['href'] ?? '';
        if (link.isEmpty || seen.contains(link)) continue;
        seen.add(link);
        if (link.startsWith('/')) link = '$baseUrl$link';

        final imgEl = box.querySelector('.image img');
        final imagem = imgEl?.attributes['src'] ?? imgEl?.attributes['data-src'] ?? '';

        final valLeilao = ScraperUtils.parseMoney(box.querySelector('.discount-price')?.text);
        final valAvaliacao = ScraperUtils.parseMoney(box.querySelector('.last-price')?.text);

        double? desconto;
        final descText = box.querySelector('.down b')?.text.trim() ?? '';
        final dm = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(descText);
        if (dm != null) {
          desconto = double.tryParse(dm.group(1)!.replaceAll(',', '.'));
        } else if (valAvaliacao != null && valLeilao != null && valAvaliacao > valLeilao) {
          desconto = double.parse((((valAvaliacao - valLeilao) / valAvaliacao) * 100).toStringAsFixed(1));
        }

        final addrP = box.querySelector('.address p');
        String titulo = addrP?.querySelector('b')?.text.trim() ?? '';
        String endereco = addrP?.querySelector('span')?.text.trim() ?? '';
        if (titulo.isEmpty) {
          final slugPart = Uri.tryParse(link)?.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => 'Imóvel') ?? 'Imóvel';
          titulo = ScraperUtils.titleCase(slugPart.replaceAll(RegExp(r'-\d+$'), '').replaceAll('-', ' '));
        }

        final modList = box
            .querySelectorAll('.categories a')
            .map((e) => e.text.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        final modalidade = modList.isNotEmpty ? modList.join(' / ') : ScraperUtils.detectModalidade('$titulo $link');

        String? dataEnc;
        for (final span in box.querySelectorAll('.infos span, .tag span')) {
          final dtMatch = RegExp(r'(\d{2}/\d{2}/\d{2,4}(?:\s+\d{2}:\d{2})?)').firstMatch(span.text);
          if (dtMatch != null) {
            dataEnc = dtMatch.group(1);
            break;
          }
        }

        final loc = _extractCidadeUf(link, endereco, uf);
        String? caixaId;
        final cm1 = RegExp(r'-(\d{13,14})-').firstMatch(link);
        final cm2 = RegExp(r'(?:imovel-caixa|cef)\D*(\d{7,14})', caseSensitive: false).firstMatch(link);
        caixaId = cm1?.group(1) ?? cm2?.group(1);

        final hash = 'li_${link.hashCode.abs()}';
        imoveis.add(Imovel(
          hashImovel: hash,
          fonteSlug: fonteSlug,
          filtroId: filtroId,
          titulo: titulo,
          tipo: ScraperUtils.detectTipo('$titulo $link'),
          endereco: endereco,
          cidade: loc['cidade']!.isNotEmpty ? loc['cidade']! : (municipio ?? ''),
          uf: loc['uf']!,
          valorAvaliacao: valAvaliacao,
          valorLeilao: valLeilao,
          desconto: desconto,
          modalidade: modalidade,
          dataEncerramento: dataEnc ?? dataFinal,
          dataInclusao: ScraperUtils.todayFormatted(),
          edital: (caixaId != null && caixaId.length >= 12)
              ? 'https://venda-imoveis.caixa.gov.br/editais/regras-VOL/comocomprar.pdf?v=01'
              : null,
          linkMatricula: (caixaId != null && caixaId.length >= 12)
              ? 'https://venda-imoveis.caixa.gov.br/editais/matricula/${loc['uf']}/$caixaId.pdf'
              : null,
          numeroMatricula: caixaId,
          linkOriginal: link,
          imagem: imagem,
          status: 'ativo',
        ));
      }
    }

    // Fallback se a estrutura da página mudar
    if (imoveis.isEmpty) {
      for (final a in doc.querySelectorAll('a[href*="/imovel/"]')) {
        var href = a.attributes['href'] ?? '';
        if (href.isEmpty || seen.contains(href)) continue;
        seen.add(href);
        if (href.startsWith('/')) href = '$baseUrl$href';
        final text = a.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final precos = RegExp(r'R\$\s*[\d.,]+').allMatches(text).map((m) => ScraperUtils.parseMoney(m.group(0))).whereType<double>().toList();
        if (precos.isEmpty) continue;
        precos.sort();
        final valLeilao = precos.first;
        final valAval = precos.length > 1 ? precos.last : null;
        final loc = _extractCidadeUf(href, text, uf);
        imoveis.add(Imovel(
          hashImovel: 'li_${href.hashCode.abs()}',
          fonteSlug: fonteSlug,
          filtroId: filtroId,
          titulo: text.length > 10 ? text.substring(0, text.length > 90 ? 90 : text.length) : 'Imóvel em Leilão',
          tipo: ScraperUtils.detectTipo('$text $href'),
          endereco: '',
          cidade: loc['cidade']!,
          uf: loc['uf']!,
          valorAvaliacao: valAval,
          valorLeilao: valLeilao,
          desconto: (valAval != null && valAval > valLeilao) ? double.parse((((valAval - valLeilao) / valAval) * 100).toStringAsFixed(1)) : null,
          modalidade: ScraperUtils.detectModalidade(text),
          dataEncerramento: dataFinal,
          dataInclusao: ScraperUtils.todayFormatted(),
          linkOriginal: href,
          imagem: a.querySelector('img')?.attributes['src'] ?? '',
          status: 'ativo',
        ));
      }
    }

    int total = imoveis.length;
    final mItens = RegExp(r'''['"]itens_returned['"]\s*:\s*(\d+)''').firstMatch(html);
    final mEnc = RegExp(r'(\d+)\s*(?:imóveis|imoveis|resultados)\s*encontrados?', caseSensitive: false).firstMatch(html);
    if (mItens != null) {
      total = int.tryParse(mItens.group(1)!) ?? total;
    } else if (mEnc != null) {
      total = int.tryParse(mEnc.group(1)!) ?? total;
    }
    final totalPaginas = (total / 20).ceil().clamp(1, 30);

    return ScraperResult(
      success: true,
      data: imoveis,
      total: total,
      paginaAtual: pagina,
      totalPaginas: totalPaginas,
      fonteSlug: fonteSlug,
    );
  }

  static Future<Map<String, String?>> scrapeDetalhes(String url) async {
    final fullUrl = url.startsWith('http') ? url : '$baseUrl${url.startsWith('/') ? '' : '/'}$url';
    final html = await ProxyHttpService.fetch(fullUrl);
    if (html == null || html.isEmpty) return {};

    final doc = html_parser.parse(html);
    String? dataInclusao;
    final mInc = RegExp(r'(?:Data de\s+)?Inclus[aã]o:?(?:</[^>]+>)?\s*([0-9]{1,2}/[0-9]{1,2}/[0-9]{2,4})', caseSensitive: false).firstMatch(html);
    if (mInc != null) dataInclusao = mInc.group(1);

    String? dataEncerramento;
    final mEnc = RegExp(r'(?:Encerramento|Data\s+(?:do\s+)?Leil[aã]o|2[ºo]\s*Leil[aã]o):?(?:</[^>]+>)?\s*([0-9]{1,2}/[0-9]{1,2}/[0-9]{2,4}(?:\s+[0-9]{2}:[0-9]{2})?)', caseSensitive: false).firstMatch(html);
    if (mEnc != null) dataEncerramento = mEnc.group(1);

    String? edital;
    for (final a in doc.querySelectorAll('a')) {
      final href = a.attributes['href'] ?? '';
      final txt = a.text.toLowerCase();
      if ((txt.contains('edital') || href.toLowerCase().contains('edital') || href.toLowerCase().contains('regras')) &&
          href.isNotEmpty &&
          href != '#' &&
          !href.startsWith('javascript')) {
        edital = href.startsWith('/') ? '$baseUrl$href' : href;
        break;
      }
    }

    String? linkMatricula;
    for (final a in doc.querySelectorAll('a')) {
      final href = a.attributes['href'] ?? '';
      final txt = a.text.toLowerCase();
      if ((txt.contains('matrícula') || txt.contains('matricula') || href.toLowerCase().contains('matricula')) &&
          href.isNotEmpty &&
          href != '#' &&
          !href.startsWith('javascript')) {
        linkMatricula = href.startsWith('/') ? '$baseUrl$href' : href;
        break;
      }
    }

    String? numMatricula;
    final mMat = RegExp(r'Matr[ií]cula:\s*([^\n\r<.,]+)', caseSensitive: false).firstMatch(html);
    if (mMat != null) numMatricula = mMat.group(1)?.trim();

    String? linkLeiloeiro;
    String? nomeLeiloeiro;
    final leiloeiroEl = doc.querySelector('a.tmFooter[href*="/leiloeiro/"], a#linkAuctioneerRedirect, a[href*="/leiloeiro/"]');
    if (leiloeiroEl != null) {
      final href = leiloeiroEl.attributes['href'] ?? '';
      if (href.isNotEmpty && href != '#') {
        linkLeiloeiro = href.startsWith('/') ? '$baseUrl$href' : href;
        nomeLeiloeiro = leiloeiroEl.text.trim().isNotEmpty ? leiloeiroEl.text.trim() : null;
      }
    }

    String? descricao;
    for (final sel in ['.description', '.property-description', '.detalhes-imovel', '#descricao', '.infos-imovel']) {
      final el = doc.querySelector(sel);
      if (el != null && el.text.trim().length > 25) {
        descricao = el.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        break;
      }
    }

    return {
      'data_inclusao': dataInclusao,
      'data_encerramento': dataEncerramento,
      'edital': edital,
      'link_matricula': linkMatricula,
      'numero_matricula': numMatricula,
      'link_leiloeiro': linkLeiloeiro,
      'nome_leiloeiro': nomeLeiloeiro,
      'descricao': descricao,
    };
  }

  static Map<String, String> _extractCidadeUf(String link, String endereco, String defaultUf) {
    var cidade = '';
    var uf = defaultUf.toUpperCase();
    final mLink = RegExp(r'/imovel/([a-z]{2})/([^/]+)/', caseSensitive: false).firstMatch(link);
    if (mLink != null) {
      uf = mLink.group(1)!.toUpperCase();
      cidade = ScraperUtils.titleCase(mLink.group(2)!.replaceAll('-', ' '));
    } else if (endereco.isNotEmpty) {
      final mEnd = RegExp(r',\s*([^,-]+)\s*-\s*([A-Z]{2})\b').firstMatch(endereco);
      if (mEnd != null) {
        cidade = mEnd.group(1)!.trim();
        uf = mEnd.group(2)!.toUpperCase();
      }
    }
    return {'cidade': cidade, 'uf': uf};
  }
}
