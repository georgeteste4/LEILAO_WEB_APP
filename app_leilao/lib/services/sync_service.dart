import 'dart:convert';
import 'package:http/http.dart' as http;
import '../database/db_helper.dart';
import '../models/filtro.dart';
import '../models/fonte_dados.dart';
import '../models/imovel.dart';
import '../models/log_cron.dart';
import 'scrapers/scraper_dispatcher.dart';

class SyncService {
  static const String githubSeedUrl =
      'https://raw.githubusercontent.com/georgeteste4/LEILAO_WEB_APP/main/data/seed_imoveis.json';

  static Future<Map<String, int>> syncFromGitHub({Function(int, int)? onProgress}) async {
    final response = await http.get(Uri.parse(githubSeedUrl)).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('Falha ao baixar dados do GitHub: HTTP ${response.statusCode}');
    }

    final List<dynamic> list = jsonDecode(response.body);
    int novos = 0;
    int atualizados = 0;

    for (int i = 0; i < list.length; i++) {
      final imovel = Imovel.fromMap(list[i]);
      final res = await DBHelper.instance.upsertImovel(imovel);
      if (res == 'inserted') novos++;
      if (res == 'updated') atualizados++;
      if (onProgress != null && i % 10 == 0) {
        onProgress(i + 1, list.length);
      }
    }

    return {'total': list.length, 'novos': novos, 'atualizados': atualizados};
  }

  /// Executa a rotina com paginação completa (paridade com api/cron.php)
  static Future<Map<String, dynamic>> executeRoutine(
    FiltroSalvo f, {
    Function(String status, int novos)? onProgress,
  }) async {
    final stopwatch = Stopwatch()..start();
    int novos = 0;
    int atualizados = 0;
    int totalProcessados = 0;
    int totalPaginasExecutadas = 0;
    final List<String> erros = [];

    List<String> fontes = f.fontesList;
    if (fontes.isEmpty) {
      fontes = ['caixa', 'leilaoimovel'];
    }

    for (final fonteSlug in fontes) {
      int pagina = 1;
      int maxPaginas = f.maxPaginas.clamp(1, 20);
      int fonteTotal = 0;

      do {
        if (onProgress != null) {
          onProgress('[$fonteSlug] Baixando página $pagina de $maxPaginas...', novos);
        }

        final res = await ScraperDispatcher.scrape(
          fonteSlug: fonteSlug,
          uf: f.uf,
          municipio: f.municipio,
          tipo: f.tipo,
          pagina: pagina,
          termoBusca: f.termoBusca,
          dataFinal: f.dataFinalLeilao,
          filtroId: f.id,
        );

        totalPaginasExecutadas++;

        if (!res.success) {
          erros.add('$fonteSlug (pág $pagina): ${res.error ?? 'Falha na extração'}');
          break;
        }

        final serverMax = res.totalPaginas.clamp(1, f.maxPaginas.clamp(1, 20));
        maxPaginas = serverMax;

        if (res.data.isEmpty) break;

        for (final im in res.data) {
          final up = await DBHelper.instance.upsertImovel(im, filtroId: f.id);
          if (up == 'inserted') novos++;
          if (up == 'updated') atualizados++;
          totalProcessados++;
          fonteTotal++;
        }

        pagina++;
        if (pagina <= maxPaginas) {
          await Future.delayed(const Duration(milliseconds: 250));
        }
      } while (pagina <= maxPaginas);

      if (fonteTotal > 0) {
        await DBHelper.instance.recordFonteScrape(fonteSlug, fonteTotal);
      }

      if (onProgress != null) {
        onProgress('${fonteSlug.toUpperCase()}: $fonteTotal imóveis processados', novos);
      }
    }

    stopwatch.stop();
    final tempo = stopwatch.elapsed.inSeconds;
    final statusFinal = erros.isEmpty
        ? 'sucesso'
        : (totalProcessados > 0 ? 'parcial' : 'erro');

    await DBHelper.instance.insertLog(LogCron(
      filtroId: f.id,
      filtroNome: f.nome,
      status: statusFinal,
      totalPaginas: totalPaginasExecutadas,
      totalImoveis: totalProcessados,
      novos: novos,
      atualizados: atualizados,
      tempoSegundos: tempo,
      detalhes: erros.isNotEmpty ? erros.join(' | ') : 'Extração concluída sem erros.',
      executadoEm: DateTime.now().toIso8601String(),
    ));

    return {
      'novos': novos,
      'atualizados': atualizados,
      'total': totalProcessados,
      'paginas': totalPaginasExecutadas,
      'tempo': tempo,
      'status': statusFinal,
      'erros': erros,
    };
  }

  /// Testa um driver específico ao vivo (1 página)
  static Future<Map<String, dynamic>> testFonteDriver(FonteDados fonte, {String uf = 'MA'}) async {
    final sw = Stopwatch()..start();
    final res = await ScraperDispatcher.scrape(
      fonteSlug: fonte.slug,
      uf: uf,
      pagina: 1,
    );
    sw.stop();

    if (res.success && res.data.isNotEmpty) {
      int novos = 0;
      for (final im in res.data) {
        final up = await DBHelper.instance.upsertImovel(im);
        if (up == 'inserted') novos++;
      }
      await DBHelper.instance.recordFonteScrape(fonte.slug, res.data.length);
      return {
        'success': true,
        'count': res.data.length,
        'novos': novos,
        'latency_ms': sw.elapsedMilliseconds,
        'sample': res.data.first.titulo,
      };
    }

    return {
      'success': res.success,
      'count': res.data.length,
      'novos': 0,
      'latency_ms': sw.elapsedMilliseconds,
      'error': res.error ?? 'Nenhum imóvel retornado para $uf na página 1.',
    };
  }
}
