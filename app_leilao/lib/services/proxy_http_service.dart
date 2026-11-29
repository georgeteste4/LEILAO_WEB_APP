import 'dart:convert';
import 'package:http/http.dart' as http;
import '../database/db_helper.dart';
import '../models/token_pool.dart';

class ProxyHttpService {
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36';

  static Future<String?> fetch(String targetUrl, {bool tryDirectFirst = false}) async {
    if (tryDirectFirst) {
      final direct = await _fetchDirect(targetUrl);
      if (direct != null && direct.length > 200) return direct;
    }

    await DBHelper.instance.ensureTokensSeeded();
    final tokens = await DBHelper.instance.getTokens();
    final operational = tokens.where((t) => t.isOperational).toList();

    // 1. Scrape.do Pool
    final scrapeDoList = operational.where((t) => t.provedor.toLowerCase().contains('scrape')).toList();
    for (final tok in scrapeDoList) {
      try {
        final proxyUrl = 'https://api.scrape.do?token=${Uri.encodeComponent(tok.token)}&url=${Uri.encodeComponent(targetUrl)}';
        final res = await http.get(Uri.parse(proxyUrl)).timeout(const Duration(seconds: 28));
        if (res.statusCode == 200 && res.body.length > 150) {
          if (tok.id != null) await DBHelper.instance.recordTokenSuccess(tok.id!);
          return res.body;
        } else if (tok.id != null) {
          final isQuota = res.statusCode == 401 || res.statusCode == 402 || res.statusCode == 403;
          await DBHelper.instance.recordTokenFailure(
            tok.id!,
            'HTTP ${res.statusCode}',
            disableOnQuota: isQuota,
            cooldownMinutes: 5,
          );
        }
      } catch (e) {
        if (tok.id != null) {
          await DBHelper.instance.recordTokenFailure(tok.id!, e.toString(), cooldownMinutes: 2);
        }
      }
    }

    // 2. Firecrawl Pool
    final firecrawlList = operational.where((t) => t.provedor.toLowerCase().contains('firecrawl')).toList();
    for (final tok in firecrawlList) {
      try {
        final res = await http
            .post(
              Uri.parse('https://api.firecrawl.dev/v1/scrape'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${tok.token}',
              },
              body: jsonEncode({
                'url': targetUrl,
                'formats': ['html'],
              }),
            )
            .timeout(const Duration(seconds: 32));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data['success'] == true && data['data'] != null) {
            final html = (data['data']['html'] ?? data['data']['markdown'] ?? '').toString();
            if (html.isNotEmpty) {
              if (tok.id != null) await DBHelper.instance.recordTokenSuccess(tok.id!);
              return html;
            }
          }
        } else if (tok.id != null) {
          final isQuota = res.statusCode == 401 || res.statusCode == 402 || res.statusCode == 403;
          await DBHelper.instance.recordTokenFailure(
            tok.id!,
            'HTTP ${res.statusCode}',
            disableOnQuota: isQuota,
            cooldownMinutes: 5,
          );
        }
      } catch (e) {
        if (tok.id != null) {
          await DBHelper.instance.recordTokenFailure(tok.id!, e.toString(), cooldownMinutes: 2);
        }
      }
    }

    // 3. Fallback Direto
    if (!tryDirectFirst) {
      return await _fetchDirect(targetUrl);
    }
    return null;
  }

  static Future<String?> _fetchDirect(String targetUrl) async {
    try {
      final res = await http
          .get(
            Uri.parse(targetUrl),
            headers: {
              'User-Agent': _ua,
              'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'Accept-Language': 'pt-BR,pt;q=0.9,en;q=0.8',
            },
          )
          .timeout(const Duration(seconds: 22));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        return res.body;
      }
    } catch (_) {}
    return null;
  }

  static Future<String?> postForm(
    String targetUrl,
    Map<String, String> bodyFields, {
    Map<String, String>? headers,
  }) async {
    await DBHelper.instance.ensureTokensSeeded();
    final tokens = await DBHelper.instance.getTokens();
    final scrapeDoList = tokens
        .where((t) => t.isOperational && t.provedor.toLowerCase().contains('scrape'))
        .toList();

    final reqHeaders = <String, String>{
      'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
      'User-Agent': _ua,
    };
    if (headers != null) reqHeaders.addAll(headers);

    for (final tok in scrapeDoList) {
      try {
        final proxyUrl = 'https://api.scrape.do?token=${Uri.encodeComponent(tok.token)}&url=${Uri.encodeComponent(targetUrl)}';
        final res = await http
            .post(Uri.parse(proxyUrl), headers: reqHeaders, body: bodyFields)
            .timeout(const Duration(seconds: 25));
        if (res.statusCode == 200 && res.body.isNotEmpty) {
          if (tok.id != null) await DBHelper.instance.recordTokenSuccess(tok.id!);
          return res.body;
        } else if (tok.id != null) {
          await DBHelper.instance.recordTokenFailure(
            tok.id!,
            'POST HTTP ${res.statusCode}',
            disableOnQuota: res.statusCode == 401 || res.statusCode == 402,
          );
        }
      } catch (e) {
        if (tok.id != null) {
          await DBHelper.instance.recordTokenFailure(tok.id!, e.toString(), cooldownMinutes: 2);
        }
      }
    }

    try {
      final res = await http
          .post(Uri.parse(targetUrl), headers: reqHeaders, body: bodyFields)
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200 && res.body.isNotEmpty) return res.body;
    } catch (_) {}

    return null;
  }

  /// Teste de Chave em Tempo Real
  static Future<Map<String, dynamic>> testarChave(String provedor, String token) async {
    final sw = Stopwatch()..start();
    final pLower = provedor.toLowerCase().trim();
    final cleanToken = token.trim();

    try {
      if (pLower.contains('scrape')) {
        final testUrl = 'https://api.scrape.do?token=${Uri.encodeComponent(cleanToken)}&url=https://httpbin.org/ip';
        final res = await http.get(Uri.parse(testUrl)).timeout(const Duration(seconds: 12));
        sw.stop();
        if (res.statusCode == 200) {
          return {
            'success': true,
            'message': 'Chave Scrape.do válida e operacional!',
            'latency_ms': sw.elapsedMilliseconds,
            'http_code': 200,
          };
        }
        return {
          'success': false,
          'message': 'Falha na validação Scrape.do (HTTP ${res.statusCode}).',
          'latency_ms': sw.elapsedMilliseconds,
          'http_code': res.statusCode,
        };
      } else if (pLower.contains('firecrawl')) {
        final res = await http
            .post(
              Uri.parse('https://api.firecrawl.dev/v1/scrape'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $cleanToken',
              },
              body: jsonEncode({
                'url': 'https://httpbin.org/ip',
                'formats': ['html'],
              }),
            )
            .timeout(const Duration(seconds: 15));
        sw.stop();
        if (res.statusCode == 200) {
          return {
            'success': true,
            'message': 'Chave Firecrawl validada com sucesso!',
            'latency_ms': sw.elapsedMilliseconds,
            'http_code': 200,
          };
        }
        return {
          'success': false,
          'message': 'Erro na API Firecrawl (HTTP ${res.statusCode}).',
          'latency_ms': sw.elapsedMilliseconds,
          'http_code': res.statusCode,
        };
      }
      return {'success': false, 'message': 'Provedor não suportado para teste automático.'};
    } catch (e) {
      sw.stop();
      return {
        'success': false,
        'message': 'Erro de conexão: $e',
        'latency_ms': sw.elapsedMilliseconds,
      };
    }
  }
}
