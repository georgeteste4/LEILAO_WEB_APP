import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/imovel.dart';
import '../models/filtro.dart';
import '../models/fonte_dados.dart';
import '../models/token_pool.dart';
import '../models/log_cron.dart';
import '../models/alerta_imovel.dart';
import '../services/scrapers/scraper_utils.dart';

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;

  DBHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('leilao_app.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 5,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS imoveis (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        hash_imovel TEXT UNIQUE,
        fonte_slug TEXT NOT NULL,
        filtro_id INTEGER,
        titulo TEXT NOT NULL,
        tipo TEXT NOT NULL,
        endereco TEXT,
        cidade TEXT,
        uf TEXT NOT NULL,
        valor_avaliacao REAL,
        valor_leilao REAL,
        desconto REAL,
        modalidade TEXT,
        data_encerramento TEXT,
        data_inclusao TEXT,
        edital TEXT,
        link_matricula TEXT,
        numero_matricula TEXT,
        link_leiloeiro TEXT,
        nome_leiloeiro TEXT,
        descricao TEXT,
        link_original TEXT NOT NULL,
        imagem TEXT,
        status TEXT DEFAULT 'ativo',
        criado_em TEXT DEFAULT CURRENT_TIMESTAMP,
        atualizado_em TEXT DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS filtros_salvos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        uf TEXT NOT NULL,
        municipio TEXT,
        tipo TEXT,
        data_final TEXT,
        termo_busca TEXT,
        fontes_slugs TEXT,
        max_paginas INTEGER DEFAULT 5,
        ativo INTEGER DEFAULT 1,
        criado_em TEXT DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS fontes_dados (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        slug TEXT UNIQUE NOT NULL,
        driver TEXT NOT NULL,
        url_base TEXT NOT NULL,
        descricao TEXT,
        ativo INTEGER DEFAULT 1,
        total_coletados INTEGER DEFAULT 0,
        ultima_coleta TEXT,
        criado_em TEXT DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS tokens_pool (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        provedor TEXT NOT NULL,
        token TEXT NOT NULL,
        limite_mensal INTEGER DEFAULT 1000,
        requisicoes_usadas INTEGER DEFAULT 0,
        ativo INTEGER DEFAULT 1,
        estado_manual TEXT DEFAULT 'ativo',
        falhas_consecutivas INTEGER DEFAULT 0,
        ultimo_erro TEXT,
        cooldown_ate TEXT,
        criado_em TEXT DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS logs_cron (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        filtro_id INTEGER,
        status TEXT DEFAULT 'sucesso',
        total_paginas INTEGER DEFAULT 0,
        total_imoveis INTEGER DEFAULT 0,
        novos INTEGER DEFAULT 0,
        atualizados INTEGER DEFAULT 0,
        tempo_segundos INTEGER DEFAULT 0,
        detalhes TEXT,
        executado_em TEXT DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS favoritos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        hash_imovel TEXT UNIQUE NOT NULL,
        criado_em TEXT DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS alertas_imoveis (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        hash_imovel TEXT NOT NULL,
        titulo_imovel TEXT NOT NULL,
        tipo_alerta TEXT NOT NULL,
        antecedencia_horas INTEGER DEFAULT 24,
        recorrencia_horas INTEGER DEFAULT 24,
        anotacao TEXT,
        ativo INTEGER DEFAULT 1,
        ultimo_disparo TEXT,
        criado_em TEXT DEFAULT CURRENT_TIMESTAMP
      );
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cache_kv (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        expires_at INTEGER NOT NULL
      );
    ''');

    await _seedInitialData(db);
    await _updateSpecificDrivers(db);
  }

  Future _updateSpecificDrivers(Database db) async {
    try {
      await db.execute("UPDATE fontes_dados SET driver = 'CaixaSource' WHERE slug = 'caixa'");
      await db.execute("UPDATE fontes_dados SET driver = 'LeilaoImovelSource' WHERE slug = 'leilaoimovel'");
      await db.execute("UPDATE fontes_dados SET driver = 'BancoDoBrasilSource' WHERE slug = 'bancodobrasil'");
      await db.execute("UPDATE fontes_dados SET driver = 'ZukermanSource' WHERE slug = 'zukerman'");
      await db.execute("UPDATE fontes_dados SET driver = 'SantanderSource' WHERE slug = 'santander'");
      await db.execute("UPDATE fontes_dados SET driver = 'BradescoSource' WHERE slug = 'bradesco'");
      await db.execute("UPDATE fontes_dados SET driver = 'BankSource' WHERE slug IN ('itau', 'bancointer', 'sicredi')");
      await db.execute("UPDATE fontes_dados SET driver = 'SmartLeiloesCaixaSource' WHERE slug = 'smartleiloescaixa'");
      await db.execute("UPDATE fontes_dados SET driver = 'GenericSource' WHERE slug IN ('megaleiloes', 'sodresantoro')");
    } catch (_) {}
  }

  Future _safeAlter(Database db, String sql) async {
    try {
      await db.execute(sql);
    } catch (_) {}
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS fontes_dados (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          nome TEXT NOT NULL,
          slug TEXT UNIQUE NOT NULL,
          driver TEXT NOT NULL,
          url_base TEXT NOT NULL,
          descricao TEXT,
          ativo INTEGER DEFAULT 1,
          total_coletados INTEGER DEFAULT 0,
          ultima_coleta TEXT,
          criado_em TEXT DEFAULT CURRENT_TIMESTAMP
        );
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS tokens_pool (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          provedor TEXT NOT NULL,
          token TEXT NOT NULL,
          limite_mensal INTEGER DEFAULT 1000,
          requisicoes_usadas INTEGER DEFAULT 0,
          ativo INTEGER DEFAULT 1,
          criado_em TEXT DEFAULT CURRENT_TIMESTAMP
        );
      ''');
    }
    if (oldVersion < 4) {
      await _safeAlter(db, "ALTER TABLE imoveis ADD COLUMN descricao TEXT");
      await _safeAlter(db, "ALTER TABLE filtros_salvos ADD COLUMN max_paginas INTEGER DEFAULT 5");
      await _safeAlter(db, "ALTER TABLE tokens_pool ADD COLUMN estado_manual TEXT DEFAULT 'ativo'");
      await _safeAlter(db, "ALTER TABLE tokens_pool ADD COLUMN falhas_consecutivas INTEGER DEFAULT 0");
      await _safeAlter(db, "ALTER TABLE tokens_pool ADD COLUMN ultimo_erro TEXT");
      await _safeAlter(db, "ALTER TABLE tokens_pool ADD COLUMN cooldown_ate TEXT");
      await _safeAlter(db, "ALTER TABLE logs_cron ADD COLUMN detalhes TEXT");
      await db.execute('''
        CREATE TABLE IF NOT EXISTS cache_kv (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL,
          expires_at INTEGER NOT NULL
        );
      ''');
      await _updateSpecificDrivers(db);
    }
    if (oldVersion < 5) {
      await _deduplicateDatabase(db);
    }
  }

  Future<void> _deduplicateDatabase(Database db) async {
    try {
      final rows = await db.query('imoveis', orderBy: 'id DESC');
      final seen = <String>{};
      final idsToDelete = <int>[];
      for (final r in rows) {
        final mat = (r['numero_matricula'] ?? '').toString().trim();
        final link = (r['link_original'] ?? '').toString().trim().toLowerCase();
        final key = mat.isNotEmpty
            ? 'mat_${r['uf']}_$mat'
            : (link.isNotEmpty
                ? 'lnk_$link'
                : 'txt_${ScraperUtils.normalizeText('${r['titulo']}_${r['cidade']}_${r['uf']}')}');
        if (seen.contains(key)) {
          idsToDelete.add(r['id'] as int);
        } else {
          seen.add(key);
        }
      }
      if (idsToDelete.isNotEmpty) {
        final batch = db.batch();
        for (final id in idsToDelete) {
          batch.delete('imoveis', where: 'id = ?', whereArgs: [id]);
        }
        await batch.commit(noResult: true);
      }
    } catch (_) {}
  }

  Future _seedInitialData(Database db) async {
    try {
      final String seedJson = await rootBundle.loadString('assets/seed_imoveis.json');
      final List<dynamic> list = jsonDecode(seedJson);
      final batch = db.batch();
      for (var item in list) {
        final imovel = Imovel.fromMap(item as Map<String, dynamic>);
        batch.insert('imoveis', imovel.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await batch.commit(noResult: true);

      final String fJson = await rootBundle.loadString('assets/seed_fontes.json');
      final List<dynamic> fontesList = jsonDecode(fJson);
      final fBatch = db.batch();
      for (var f in fontesList) {
        fBatch.insert('fontes_dados', {
          'nome': f['nome'],
          'slug': f['slug'],
          'driver': f['driver_class'] ?? f['driver'] ?? 'GenericSource',
          'url_base': f['url_base'] ?? '',
          'descricao': f['descricao'] ?? '',
          'ativo': 1,
          'total_coletados': f['total_coletados'] ?? 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await fBatch.commit(noResult: true);

      final String filtrosJson = await rootBundle.loadString('assets/seed_filtros.json');
      final List<dynamic> filList = jsonDecode(filtrosJson);
      final filBatch = db.batch();
      for (var f in filList) {
        filBatch.insert('filtros_salvos', {
          'nome': f['nome'],
          'uf': f['uf'],
          'municipio': f['municipio'],
          'tipo': f['tipo'],
          'termo_busca': f['termo_busca'],
          'max_paginas': 5,
          'ativo': 1,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await filBatch.commit(noResult: true);

      await ensureTokensSeeded(dbOverride: db);
    } catch (_) {}
  }

  // ==========================================
  // CACHE KV (PARIDADE COM CACHE.PHP)
  // ==========================================
  Future<String?> getCache(String key) async {
    final db = await instance.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final res = await db.query('cache_kv', where: 'key = ? AND expires_at > ?', whereArgs: [key, now], limit: 1);
    if (res.isNotEmpty) return res.first['value'] as String;
    return null;
  }

  Future<void> setCache(String key, String value, {Duration ttl = const Duration(hours: 6)}) async {
    final db = await instance.database;
    final expiresAt = DateTime.now().add(ttl).millisecondsSinceEpoch;
    await db.insert('cache_kv', {'key': key, 'value': value, 'expires_at': expiresAt}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearCache() async {
    final db = await instance.database;
    await db.delete('cache_kv');
  }

  // ==========================================
  // DASHBOARD STATS
  // ==========================================
  Future<Map<String, dynamic>> getDashboardStats() async {
    final db = await instance.database;
    final totalImoveis = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM imoveis')) ?? 0;
    final totalFiltros = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM filtros_salvos WHERE ativo = 1')) ?? 0;
    final totalFontes = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM fontes_dados WHERE ativo = 1')) ?? 0;
    final totalExecucoes = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM logs_cron')) ?? 0;
    final tokensAtivos = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM tokens_pool WHERE ativo = 1 AND estado_manual = 'ativo'")) ?? 0;

    final avgRes = await db.rawQuery('SELECT AVG(desconto) as avg_desc FROM imoveis WHERE desconto > 0');
    final avgDesc = (avgRes.isNotEmpty && avgRes.first['avg_desc'] != null)
        ? (avgRes.first['avg_desc'] as num).toDouble()
        : 0.0;

    final resUltima = await db.rawQuery('SELECT executado_em FROM logs_cron ORDER BY id DESC LIMIT 1');
    String ultimaSync = '-';
    if (resUltima.isNotEmpty && resUltima.first['executado_em'] != null) {
      ultimaSync = resUltima.first['executado_em'].toString();
    }

    return {
      'total_imoveis': totalImoveis,
      'total_filtros': totalFiltros,
      'total_fontes': totalFontes,
      'total_execucoes': totalExecucoes,
      'tokens_ativos': tokensAtivos,
      'desconto_medio': avgDesc,
      'ultima_sync': ultimaSync,
    };
  }

  // ==========================================
  // GESTÃO DE FONTES DE DADOS
  // ==========================================
  Future<List<FonteDados>> getFontes() async {
    final db = await instance.database;
    final res = await db.query('fontes_dados', orderBy: 'id ASC');
    return res.map((e) => FonteDados.fromMap(e)).toList();
  }

  Future<FonteDados?> getFonteBySlug(String slug) async {
    final db = await instance.database;
    final res = await db.query('fontes_dados', where: 'slug = ?', whereArgs: [slug.toLowerCase()], limit: 1);
    if (res.isNotEmpty) return FonteDados.fromMap(res.first);
    return null;
  }

  Future<int> saveFonte(FonteDados f) async {
    final db = await instance.database;
    if (f.id != null) {
      return await db.update('fontes_dados', f.toMap(), where: 'id = ?', whereArgs: [f.id]);
    } else {
      return await db.insert('fontes_dados', f.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<bool> toggleFonte(int id, bool currentStatus) async {
    final db = await instance.database;
    final nextStatus = currentStatus ? 0 : 1;
    await db.update('fontes_dados', {'ativo': nextStatus}, where: 'id = ?', whereArgs: [id]);
    return nextStatus == 1;
  }

  Future<int> deleteFonte(int id) async {
    final db = await instance.database;
    return await db.delete('fontes_dados', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> recordFonteScrape(String slug, int count) async {
    final db = await instance.database;
    await db.rawUpdate(
      '''
      UPDATE fontes_dados
      SET total_coletados = COALESCE(total_coletados, 0) + ?,
          ultima_coleta = ?
      WHERE slug = ?
      ''',
      [count, DateTime.now().toIso8601String(), slug.toLowerCase()],
    );
  }

  // ==========================================
  // GESTÃO DE CHAVES / TOKENS (POOL COM SAÚDE)
  // ==========================================
  Future<List<TokenPool>> getTokens() async {
    final db = await instance.database;
    final res = await db.query('tokens_pool', orderBy: 'id DESC');
    return res.map((e) => TokenPool.fromMap(e)).toList();
  }

  Future<int> saveToken(TokenPool t) async {
    final db = await instance.database;
    if (t.id != null) {
      return await db.update('tokens_pool', t.toMap(), where: 'id = ?', whereArgs: [t.id]);
    } else {
      return await db.insert('tokens_pool', t.toMap());
    }
  }

  Future<void> setTokenState(int id, String newState) async {
    final db = await instance.database;
    final isActive = newState == 'ativo' ? 1 : 0;
    await db.update(
      'tokens_pool',
      {
        'estado_manual': newState,
        'ativo': isActive,
        if (newState == 'ativo') 'falhas_consecutivas': 0,
        if (newState == 'ativo') 'ultimo_erro': null,
        if (newState == 'ativo') 'cooldown_ate': null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<bool> toggleToken(int id, bool currentStatus) async {
    final nextState = currentStatus ? 'pausado' : 'ativo';
    await setTokenState(id, nextState);
    return !currentStatus;
  }

  Future<void> recordTokenSuccess(int id) async {
    final db = await instance.database;
    await db.rawUpdate(
      '''
      UPDATE tokens_pool
      SET requisicoes_usadas = COALESCE(requisicoes_usadas, 0) + 1,
          falhas_consecutivas = 0,
          ultimo_erro = NULL,
          cooldown_ate = NULL
      WHERE id = ?
      ''',
      [id],
    );
  }

  Future<void> recordTokenFailure(int id, String errorMsg, {bool disableOnQuota = false, int cooldownMinutes = 10}) async {
    final db = await instance.database;
    if (disableOnQuota) {
      await db.update(
        'tokens_pool',
        {
          'ativo': 0,
          'estado_manual': 'desativado',
          'ultimo_erro': errorMsg,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    } else {
      final cooldown = DateTime.now().add(Duration(minutes: cooldownMinutes)).toIso8601String();
      await db.rawUpdate(
        '''
        UPDATE tokens_pool
        SET falhas_consecutivas = COALESCE(falhas_consecutivas, 0) + 1,
            ultimo_erro = ?,
            cooldown_ate = ?
        WHERE id = ?
        ''',
        [errorMsg, cooldown, id],
      );
    }
  }

  Future<int> deleteToken(int id) async {
    final db = await instance.database;
    return await db.delete('tokens_pool', where: 'id = ?', whereArgs: [id]);
  }

  Future ensureTokensSeeded({Database? dbOverride}) async {
    final db = dbOverride ?? await instance.database;
    final res = await db.rawQuery('SELECT COUNT(*) as c FROM tokens_pool');
    final c = Sqflite.firstIntValue(res) ?? 0;
    if (c == 0) {
      await db.insert('tokens_pool', {
        'provedor': 'scrape.do',
        'token': '40a83d8791a8412a8eeeb57046f34b2e3b9b9532d8b',
        'limite_mensal': 1000,
        'requisicoes_usadas': 0,
        'ativo': 1,
        'estado_manual': 'ativo',
      });
      await db.insert('tokens_pool', {
        'provedor': 'firecrawl',
        'token': 'fc-02bb7f91511144a4a550f149ff566c95',
        'limite_mensal': 500,
        'requisicoes_usadas': 0,
        'ativo': 1,
        'estado_manual': 'ativo',
      });
    }
  }

  // ==========================================
  // FAVORITOS
  // ==========================================
  Future<bool> toggleFavorito(String hashImovel) async {
    final db = await instance.database;
    final exists = await db.query('favoritos', where: 'hash_imovel = ?', whereArgs: [hashImovel], limit: 1);
    if (exists.isNotEmpty) {
      await db.delete('favoritos', where: 'hash_imovel = ?', whereArgs: [hashImovel]);
      return false;
    } else {
      await db.insert('favoritos', {'hash_imovel': hashImovel});
      return true;
    }
  }

  Future<bool> isFavorito(String hashImovel) async {
    final db = await instance.database;
    final res = await db.query('favoritos', where: 'hash_imovel = ?', whereArgs: [hashImovel], limit: 1);
    return res.isNotEmpty;
  }

  Future<Set<String>> getFavoritosHashes() async {
    final db = await instance.database;
    final res = await db.query('favoritos');
    return res.map((e) => e['hash_imovel'] as String).toSet();
  }

  Future<List<Imovel>> getImoveisFavoritos() async {
    final db = await instance.database;
    final res = await db.rawQuery('''
      SELECT i.* FROM imoveis i
      INNER JOIN favoritos f ON f.hash_imovel = i.hash_imovel
      ORDER BY f.id DESC
    ''');
    return res.map((e) => Imovel.fromMap(e)).toList();
  }

  // ==========================================
  // ALERTAS "ME AVISE"
  // ==========================================
  Future<int> saveAlerta(AlertaImovel alerta) async {
    final db = await instance.database;
    final existing = await db.query('alertas_imoveis', where: 'hash_imovel = ?', whereArgs: [alerta.hashImovel], limit: 1);
    if (existing.isNotEmpty) {
      return await db.update('alertas_imoveis', alerta.toMap(), where: 'hash_imovel = ?', whereArgs: [alerta.hashImovel]);
    } else {
      return await db.insert('alertas_imoveis', alerta.toMap());
    }
  }

  Future<int> deleteAlerta(String hashImovel) async {
    final db = await instance.database;
    return await db.delete('alertas_imoveis', where: 'hash_imovel = ?', whereArgs: [hashImovel]);
  }

  Future<AlertaImovel?> getAlertaByHash(String hashImovel) async {
    final db = await instance.database;
    final res = await db.query('alertas_imoveis', where: 'hash_imovel = ?', whereArgs: [hashImovel], limit: 1);
    if (res.isNotEmpty) return AlertaImovel.fromMap(res.first);
    return null;
  }

  Future<List<AlertaImovel>> getAlertasAtivos() async {
    final db = await instance.database;
    final res = await db.query('alertas_imoveis', where: 'ativo = 1', orderBy: 'id DESC');
    return res.map((e) => AlertaImovel.fromMap(e)).toList();
  }

  // ==========================================
  // CONSULTAS GERAIS DE IMÓVEIS
  // ==========================================
  Future<List<Imovel>> getImoveis({
    required String uf,
    List<String>? municipios,
    String? tipo,
    String? fonte,
    String? dataFinal,
    String? busca,
    bool apenasFavoritos = false,
    String ordem = 'desconto_desc',
    int limit = 60,
    int offset = 0,
  }) async {
    final db = await instance.database;
    List<String> whereClauses = ["uf = ? AND status = 'ativo'"];
    List<dynamic> whereArgs = [uf.toUpperCase()];

    if (apenasFavoritos) {
      whereClauses.add("hash_imovel IN (SELECT hash_imovel FROM favoritos)");
    }

    if (fonte != null && fonte != 'todas') {
      whereClauses.add("fonte_slug = ?");
      whereArgs.add(fonte.toLowerCase());
    }

    if (tipo != null && tipo.isNotEmpty && tipo != 'todos') {
      whereClauses.add("(tipo LIKE ? OR titulo LIKE ?)");
      whereArgs.addAll(['%$tipo%', '%$tipo%']);
    }

    if (dataFinal != null && dataFinal.isNotEmpty) {
      whereClauses.add("(data_encerramento IS NOT NULL AND data_encerramento != '' AND data_encerramento <= ?)");
      whereArgs.add(dataFinal);
    }

    String orderBy = 'COALESCE(desconto, 0) DESC, id DESC';
    switch (ordem) {
      case 'desconto_asc':
        orderBy = 'COALESCE(desconto, 0) ASC, id DESC';
        break;
      case 'valor_asc':
        orderBy = 'COALESCE(valor_leilao, 999999999) ASC, id DESC';
        break;
      case 'valor_desc':
        orderBy = 'COALESCE(valor_leilao, 0) DESC, id DESC';
        break;
      case 'avaliacao_desc':
        orderBy = 'COALESCE(valor_avaliacao, 0) DESC, id DESC';
        break;
      case 'encerramento_asc':
        orderBy = "CASE WHEN data_encerramento IS NULL OR data_encerramento = '' THEN 1 ELSE 0 END, data_encerramento ASC, id DESC";
        break;
      case 'recentes':
        orderBy = 'id DESC';
        break;
    }

    final result = await db.query(
      'imoveis',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: orderBy,
    );

    final munNorms = (municipios ?? []).map((m) => ScraperUtils.normalizeText(m)).where((m) => m.isNotEmpty).toList();
    final buscaNorm = (busca != null && busca.trim().isNotEmpty) ? ScraperUtils.normalizeText(busca) : '';

    final seen = <String>{};
    final List<Imovel> filtered = [];

    for (final row in result) {
      final im = Imovel.fromMap(row);

      if (munNorms.isNotEmpty) {
        final cNorm = ScraperUtils.normalizeText(im.cidade);
        if (!munNorms.any((m) => cNorm.contains(m) || m.contains(cNorm))) continue;
      }

      if (buscaNorm.isNotEmpty) {
        final blob = ScraperUtils.normalizeText('${im.titulo} ${im.endereco} ${im.cidade} ${im.nomeLeiloeiro ?? ''} ${im.numeroMatricula ?? ''}');
        if (!blob.contains(buscaNorm)) continue;
      }

      final mat = (im.numeroMatricula ?? '').trim();
      final dedupKey = mat.isNotEmpty
          ? 'mat_${im.uf}_$mat'
          : (im.linkOriginal.trim().isNotEmpty
              ? 'lnk_${im.linkOriginal.trim().toLowerCase()}'
              : 'txt_${ScraperUtils.normalizeText('${im.titulo}_${im.cidade}_${im.uf}')}');

      if (seen.contains(dedupKey)) continue;
      seen.add(dedupKey);
      filtered.add(im);
    }

    if (offset >= filtered.length) return [];
    final end = (offset + limit).clamp(0, filtered.length);
    return filtered.sublist(offset, end);
  }

  Future<List<String>> getCidadesByUf(String uf) async {
    final db = await instance.database;
    final res = await db.rawQuery(
      "SELECT DISTINCT cidade FROM imoveis WHERE uf = ? AND cidade IS NOT NULL AND cidade != '' ORDER BY cidade ASC",
      [uf.toUpperCase()],
    );
    final Map<String, String> unique = {};
    for (final r in res) {
      final raw = (r['cidade'] as String).trim();
      if (raw.isEmpty) continue;
      final norm = ScraperUtils.normalizeText(raw);
      if (!unique.containsKey(norm) || (!ScraperUtils.hasAccents(unique[norm]!) && ScraperUtils.hasAccents(raw))) {
        unique[norm] = ScraperUtils.titleCase(raw);
      }
    }
    final list = unique.values.toList()..sort();
    return list;
  }

  Future<int> countImoveis() async {
    final db = await instance.database;
    final res = await db.rawQuery('SELECT COUNT(*) as count FROM imoveis');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  /// Upsert inteligente: evita duplicação por hash, link_original ou matrícula+UF e preserva detalhes enriquecidos
  Future<String> upsertImovel(Imovel imovel, {int? filtroId}) async {
    final db = await instance.database;
    final hash = imovel.hashImovel.isNotEmpty
        ? imovel.hashImovel
        : 'hash_${imovel.linkOriginal.hashCode.abs()}';

    var existing = await db.query('imoveis', where: 'hash_imovel = ?', whereArgs: [hash], limit: 1);
    if (existing.isEmpty && imovel.linkOriginal.trim().isNotEmpty) {
      existing = await db.query('imoveis', where: 'link_original = ?', whereArgs: [imovel.linkOriginal.trim()], limit: 1);
    }
    if (existing.isEmpty && imovel.numeroMatricula != null && imovel.numeroMatricula!.trim().isNotEmpty) {
      existing = await db.query(
        'imoveis',
        where: 'numero_matricula = ? AND uf = ?',
        whereArgs: [imovel.numeroMatricula!.trim(), imovel.uf.toUpperCase()],
        limit: 1,
      );
    }

    final map = imovel.toMap();
    map['hash_imovel'] = existing.isNotEmpty ? existing.first['hash_imovel'] : hash;
    map['atualizado_em'] = DateTime.now().toIso8601String();
    if (filtroId != null) {
      map['filtro_id'] = filtroId;
    }

    if (existing.isNotEmpty) {
      final old = existing.first;
      for (final key in ['edital', 'link_matricula', 'numero_matricula', 'link_leiloeiro', 'nome_leiloeiro', 'data_encerramento', 'data_inclusao', 'descricao', 'imagem']) {
        final newVal = map[key];
        final oldVal = old[key];
        if ((newVal == null || newVal.toString().trim().isEmpty) && oldVal != null && oldVal.toString().trim().isNotEmpty) {
          map[key] = oldVal;
        }
      }
      await db.update('imoveis', map, where: 'id = ?', whereArgs: [old['id']]);
      return 'updated';
    } else {
      await db.insert('imoveis', map);
      return 'inserted';
    }
  }

  // ==========================================
  // ROTINAS / FILTROS SALVOS & LOGS
  // ==========================================
  Future<List<FiltroSalvo>> getFiltros() async {
    final db = await instance.database;
    final res = await db.query('filtros_salvos', orderBy: 'id DESC');
    return res.map((e) => FiltroSalvo.fromMap(e)).toList();
  }

  Future<int> insertFiltro(FiltroSalvo f) async {
    final db = await instance.database;
    if (f.id != null) {
      return await db.update('filtros_salvos', f.toMap(), where: 'id = ?', whereArgs: [f.id]);
    } else {
      return await db.insert('filtros_salvos', f.toMap());
    }
  }

  Future<int> deleteFiltro(int id) async {
    final db = await instance.database;
    return await db.delete('filtros_salvos', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> toggleFiltro(int id, bool currentStatus) async {
    final db = await instance.database;
    return await db.update(
      'filtros_salvos',
      {'ativo': currentStatus ? 0 : 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<LogCron>> getLogs() async {
    final db = await instance.database;
    final res = await db.rawQuery('''
      SELECT l.*, COALESCE(f.nome, 'Rotina Manual') as filtro_nome
      FROM logs_cron l
      LEFT JOIN filtros_salvos f ON f.id = l.filtro_id
      ORDER BY l.id DESC LIMIT 50
    ''');
    return res.map((e) => LogCron.fromMap(e)).toList();
  }

  Future clearLogs() async {
    final db = await instance.database;
    await db.delete('logs_cron');
  }

  Future<int> insertLog(LogCron log) async {
    final db = await instance.database;
    return await db.insert('logs_cron', {
      'filtro_id': log.filtroId,
      'status': log.status,
      'total_paginas': log.totalPaginas,
      'total_imoveis': log.totalImoveis,
      'novos': log.novos,
      'atualizados': log.atualizados,
      'tempo_segundos': log.tempoSegundos,
      'detalhes': log.detalhes,
      'executado_em': log.executadoEm,
    });
  }

  /// Apaga TODOS os imóveis, favoritos, alertas, logs e cache (zera o banco de dados)
  Future<void> wipeAllData() async {
    final db = await instance.database;
    await db.delete('imoveis');
    await db.delete('favoritos');
    await db.delete('alertas_imoveis');
    await db.delete('logs_cron');
    await db.delete('cache_kv');
    await db.rawUpdate('UPDATE fontes_dados SET total_coletados = 0, ultima_coleta = NULL');
  }

  Future resetDatabase() async {
    final db = await instance.database;
    await db.delete('imoveis');
    await db.delete('favoritos');
    await db.delete('alertas_imoveis');
    await db.delete('cache_kv');
    await _seedInitialData(db);
    await _updateSpecificDrivers(db);
  }
}
