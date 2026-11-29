import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;
import '../../models/imovel.dart';
import '../proxy_http_service.dart';
import 'scraper_result.dart';
import 'scraper_utils.dart';

class CaixaDriver {
  static const String baseUrl = 'https://venda-imoveis.caixa.gov.br';

  static Future<ScraperResult> scrapeImoveis({
    required String uf,
    String? municipio,
    String? tipo,
    int pagina = 1,
    String? termoBusca,
    String? dataFinal,
    int? filtroId,
  }) async {
    final cleanUf = uf.toUpperCase().trim();
    final urlCsv = '$baseUrl/listaweb/Lista_imoveis_$cleanUf.csv';

    String? csvText;
    // 1. Tentativa direta (rápida e decodificação Latin-1 fiel)
    try {
      final res = await http.get(
        Uri.parse(urlCsv),
        headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
      ).timeout(const Duration(seconds: 22));
      if (res.statusCode == 200 && res.bodyBytes.length > 100) {
        csvText = latin1.decode(res.bodyBytes, allowInvalid: true);
      }
    } catch (_) {}

    // 2. Fallback via Proxy Pool caso a rede mobile/IP bloqueie
    if (csvText == null || csvText.length < 100) {
      csvText = await ProxyHttpService.fetch(urlCsv);
    }

    if (csvText == null || csvText.length < 100) {
      return ScraperResult.failure('caixa', 'Não foi possível baixar o CSV oficial da Caixa para $cleanUf.');
    }

    final List<Imovel> todos = [];
    final lines = csvText.split(RegExp(r'\r?\n'));
    final munFilters = (municipio != null && municipio.trim().isNotEmpty)
        ? municipio.split(',').map((m) => m.trim().toLowerCase()).where((m) => m.isNotEmpty).toList()
        : <String>[];

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final cols = _parseCsvLine(line);
      if (cols.length < 8) continue;

      final numImovel = cols[0].trim();
      if (numImovel.isEmpty || int.tryParse(numImovel) == null) continue;

      final itemUf = cols[1].trim().toUpperCase();
      final itemCidade = ScraperUtils.titleCase(cols[2].trim());
      final itemBairro = ScraperUtils.titleCase(cols[3].trim());
      final itemEndereco = cols[4].trim();
      final valLeilao = ScraperUtils.parseMoney(cols[5]);
      final valAvaliacao = ScraperUtils.parseMoney(cols[6]);
      final desc = double.tryParse(cols[7].replaceAll(',', '.').trim());
      final itemDescricao = cols.length > 9 ? cols[9].trim() : '';
      final itemModalidade = cols.length > 10 ? cols[10].trim() : 'Venda Direta Caixa';
      final itemLink = cols.length > 11 && cols[11].trim().isNotEmpty
          ? cols[11].trim()
          : '$baseUrl/sistema/detalhe-imovel.asp?hdnimovel=$numImovel';

      if (munFilters.isNotEmpty) {
        final cLow = itemCidade.toLowerCase();
        final matched = munFilters.any((m) => cLow.contains(m) || m.contains(cLow));
        if (!matched) continue;
      }

      final imTipo = ScraperUtils.detectTipo(itemDescricao);
      if (tipo != null && tipo.trim().isNotEmpty && tipo != 'todos') {
        final tLow = tipo.trim().toLowerCase();
        if (!imTipo.toLowerCase().contains(tLow) && !itemDescricao.toLowerCase().contains(tLow)) {
          continue;
        }
      }

      if (termoBusca != null && termoBusca.trim().isNotEmpty) {
        final q = termoBusca.trim().toLowerCase();
        final blob = '$itemCidade $itemBairro $itemEndereco $itemDescricao $numImovel'.toLowerCase();
        if (!blob.contains(q)) continue;
      }

      final fullAddr = '$itemEndereco${itemBairro.isNotEmpty ? ' - $itemBairro' : ''}, $itemCidade - $itemUf';
      final fotoUrl = '$baseUrl/fotos/F${numImovel}21.jpg';
      final editalUrl = '$baseUrl/editais/regras-VOL/comocomprar.pdf';
      final matriculaUrl = '$baseUrl/editais/matricula/$itemUf/$numImovel.pdf';

      todos.add(Imovel(
        hashImovel: 'caixa_$numImovel',
        fonteSlug: 'caixa',
        filtroId: filtroId,
        titulo: '$imTipo Caixa em $itemCidade / $itemUf - $numImovel',
        tipo: imTipo,
        endereco: fullAddr,
        cidade: itemCidade,
        uf: itemUf,
        valorAvaliacao: valAvaliacao,
        valorLeilao: valLeilao,
        desconto: desc,
        modalidade: itemModalidade.isNotEmpty ? itemModalidade : 'Leilão Caixa',
        dataEncerramento: dataFinal,
        dataInclusao: ScraperUtils.todayFormatted(),
        edital: editalUrl,
        linkMatricula: matriculaUrl,
        numeroMatricula: numImovel,
        nomeLeiloeiro: 'Caixa Econômica Federal',
        linkLeiloeiro: baseUrl,
        descricao: itemDescricao.isNotEmpty ? itemDescricao : null,
        linkOriginal: itemLink,
        imagem: fotoUrl,
        status: 'ativo',
      ));
    }

    const pageSize = 30;
    final total = todos.length;
    final totalPaginas = (total / pageSize).ceil().clamp(1, 50);
    final start = ((pagina - 1) * pageSize).clamp(0, total);
    final end = (start + pageSize).clamp(0, total);

    return ScraperResult(
      success: true,
      data: todos.sublist(start, end),
      total: total,
      paginaAtual: pagina,
      totalPaginas: totalPaginas,
      fonteSlug: 'caixa',
    );
  }

  static Future<Map<String, String?>> scrapeDetalhes(String url) async {
    final html = await ProxyHttpService.fetch(url, tryDirectFirst: true);
    if (html == null || html.isEmpty) return {};
    final doc = html_parser.parse(html);
    final text = doc.body?.text.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
    String? dataEnc;
    final mEnc = RegExp(r'(\d{2}/\d{2}/\d{4}(?:\s*[àa]s?\s*\d{2}[h:]\d{2})?)', caseSensitive: false).firstMatch(text);
    if (mEnc != null) dataEnc = mEnc.group(1);

    String? descricao;
    final descEl = doc.querySelector('.related-box, .content-section, #dados-imovel');
    if (descEl != null && descEl.text.trim().length > 20) {
      descricao = descEl.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    return {
      'data_encerramento': dataEnc,
      'descricao': descricao,
      'nome_leiloeiro': 'Caixa Econômica Federal',
      'link_leiloeiro': baseUrl,
    };
  }

  static List<String> _parseCsvLine(String line) {
    final List<String> cols = [];
    final sb = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ';' && !inQuotes) {
        cols.add(sb.toString());
        sb.clear();
      } else {
        sb.write(ch);
      }
    }
    cols.add(sb.toString());
    return cols;
  }
}
