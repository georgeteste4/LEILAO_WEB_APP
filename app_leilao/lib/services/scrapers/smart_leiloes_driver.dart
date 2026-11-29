import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/imovel.dart';
import 'scraper_result.dart';
import 'scraper_utils.dart';

class SmartLeiloesDriver {
  static const String apiUrl = 'https://api-dot-site-smart-leiloes.rj.r.appspot.com/api/imovel/busca';

  static Future<ScraperResult> scrapeImoveis({
    required String uf,
    String? municipio,
    String? tipo,
    int pagina = 1,
    String? termoBusca,
    int? filtroId,
  }) async {
    try {
      final payload = jsonEncode({
        'page': pagina,
        'limit': 30,
        'uf': uf.toUpperCase(),
      });

      final res = await http
          .post(
            Uri.parse(apiUrl),
            headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 18));

      if (res.statusCode != 200) {
        return ScraperResult.failure('smartleiloescaixa', 'HTTP ${res.statusCode} na API Smart Leilões.', pagina: pagina);
      }

      final data = jsonDecode(res.body);
      final List<dynamic> records = data['records'] ?? data['data'] ?? [];
      final int totalApi = int.tryParse((data['total'] ?? records.length).toString()) ?? records.length;
      final List<Imovel> imoveis = [];

      for (final r in records) {
        final estado = (r['estado'] ?? '').toString().toUpperCase();
        if (estado.isNotEmpty && estado != uf.toUpperCase()) continue;

        final matricula = (r['hdnImovel'] ?? '').toString();
        final cidade = ScraperUtils.titleCase((r['cidade'] ?? '').toString());
        final bairro = ScraperUtils.titleCase((r['bairro'] ?? '').toString());
        final endereco = (r['endereco'] ?? '').toString();
        final tipoIm = (r['tipoImovel'] ?? 'Imóvel').toString();

        if (municipio != null && municipio.trim().isNotEmpty) {
          final munList = municipio.split(',').map((e) => e.trim().toLowerCase()).toList();
          if (!munList.any((m) => cidade.toLowerCase().contains(m))) continue;
        }
        if (tipo != null && tipo.trim().isNotEmpty && tipo != 'todos') {
          if (!tipoIm.toLowerCase().contains(tipo.toLowerCase())) continue;
        }
        if (termoBusca != null && termoBusca.trim().isNotEmpty) {
          final blob = '$cidade $bairro $endereco $tipoIm $matricula'.toLowerCase();
          if (!blob.contains(termoBusca.trim().toLowerCase())) continue;
        }

        final valAval = r['precoAvaliacao'] != null ? double.tryParse(r['precoAvaliacao'].toString()) : null;
        final valLeil = r['precoVenda'] != null ? double.tryParse(r['precoVenda'].toString()) : null;
        final desc = r['desconto'] != null ? double.tryParse(r['desconto'].toString()) : null;

        String img = '';
        if (r['imagens'] != null && (r['imagens'] as List).isNotEmpty) {
          final fRef = r['imagens'][0]['fileReference'] ?? r['imagens'][0]['filename'];
          if (fRef != null) img = 'https://storage.googleapis.com/imagens-imoveis-smart-leiloes/$fRef';
        }

        final link = 'https://venda-imoveis.caixa.gov.br/sistema/detalhe-imovel.asp?hdnimovel=$matricula';
        final titulo = '$tipoIm em $cidade/${uf.toUpperCase()}${bairro.isNotEmpty ? ' - $bairro' : ''}';

        imoveis.add(Imovel(
          hashImovel: 'smart_${matricula.isNotEmpty ? matricula : r['_id']}',
          fonteSlug: 'smartleiloescaixa',
          filtroId: filtroId,
          titulo: titulo,
          tipo: ScraperUtils.detectTipo(tipoIm),
          endereco: '$endereco${bairro.isNotEmpty ? ' - $bairro' : ''}, $cidade - ${uf.toUpperCase()}',
          cidade: cidade,
          uf: uf.toUpperCase(),
          valorAvaliacao: valAval,
          valorLeilao: valLeil,
          desconto: desc,
          modalidade: (r['modoVenda'] ?? 'Leilão Smart Caixa').toString(),
          dataInclusao: ScraperUtils.todayFormatted(),
          edital: 'https://venda-imoveis.caixa.gov.br/editais/regras-VOL/comocomprar.pdf',
          linkMatricula: matricula.isNotEmpty ? 'https://venda-imoveis.caixa.gov.br/editais/matricula/${uf.toUpperCase()}/$matricula.pdf' : null,
          numeroMatricula: matricula,
          nomeLeiloeiro: 'Smart Leilões Caixa',
          linkOriginal: link,
          imagem: img,
          status: 'ativo',
        ));
      }

      return ScraperResult(
        success: true,
        data: imoveis,
        total: totalApi,
        paginaAtual: pagina,
        totalPaginas: (totalApi / 30).ceil().clamp(1, 20),
        fonteSlug: 'smartleiloescaixa',
      );
    } catch (e) {
      return ScraperResult.failure('smartleiloescaixa', 'Erro na API Smart Leilões: $e', pagina: pagina);
    }
  }
}
