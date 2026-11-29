import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../database/db_helper.dart';
import '../models/filtro.dart';
import '../models/fonte_dados.dart';
import '../models/log_cron.dart';
import '../models/token_pool.dart';
import '../services/scraper_service.dart';
import '../services/sync_service.dart';
import '../widgets/filtro_form_modal.dart';
import '../widgets/fonte_form_modal.dart';
import '../widgets/shad_components.dart';
import '../widgets/token_form_modal.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late TabController tabController;
  Map<String, dynamic> stats = {};
  List<FiltroSalvo> filtros = [];
  List<FonteDados> fontes = [];
  List<TokenPool> tokens = [];
  List<LogCron> logs = [];
  bool loading = true;
  bool running = false;
  String? runningStatus;

  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 4, vsync: this);
    loadAllAdminData();
  }

  Future<void> loadAllAdminData() async {
    setState(() => loading = true);
    await DBHelper.instance.ensureTokensSeeded();
    final s = await DBHelper.instance.getDashboardStats();
    final f = await DBHelper.instance.getFiltros();
    final ft = await DBHelper.instance.getFontes();
    final tk = await DBHelper.instance.getTokens();
    final lg = await DBHelper.instance.getLogs();

    if (!mounted) return;
    setState(() {
      stats = s;
      filtros = f;
      fontes = ft;
      tokens = tk;
      logs = lg;
      loading = false;
    });
  }

  Future<void> runSingleRoutine(FiltroSalvo f) async {
    setState(() {
      running = true;
      runningStatus = 'Iniciando rotina: ${f.nome}';
    });

    try {
      final res = await SyncService.executeRoutine(
        f,
        onProgress: (status, novos) {
          if (mounted) setState(() => runningStatus = '$status (+$novos novos)');
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Rotina "${f.nome}" concluída (${res['status']})! +${res['novos']} novos, ${res['total']} processados em ${res['tempo']}s.',
            ),
          ),
        );
      }
      await loadAllAdminData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          running = false;
          runningStatus = null;
        });
      }
    }
  }

  Future<void> runAllRoutines() async {
    final activeList = filtros.where((x) => x.ativo).toList();
    if (activeList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nenhuma rotina ativa para executar!')));
      return;
    }

    setState(() {
      running = true;
      runningStatus = 'Iniciando execução de ${activeList.length} rotinas ativas...';
    });

    int totalNovos = 0;
    try {
      for (final f in activeList) {
        final res = await SyncService.executeRoutine(
          f,
          onProgress: (status, _) {
            if (mounted) setState(() => runningStatus = '[${f.nome}] $status');
          },
        );
        totalNovos += (res['novos'] as int? ?? 0);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Todas as rotinas executadas! +$totalNovos novos imóveis salvos.')),
        );
      }
      await loadAllAdminData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          running = false;
          runningStatus = null;
        });
      }
    }
  }

  void openFiltroModal({FiltroSalvo? filtro}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FiltroFormModal(filtro: filtro),
    ).then((val) {
      if (val == true) loadAllAdminData();
    });
  }

  void openFonteModal({FonteDados? fonte}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FonteFormModal(fonte: fonte),
    ).then((val) {
      if (val == true) loadAllAdminData();
    });
  }

  void openTokenModal({TokenPool? token}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TokenFormModal(token: token),
    ).then((val) {
      if (val == true) loadAllAdminData();
    });
  }

  Future<void> _confirmDelete(String title, String body, Future<void> Function() onDelete) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceOf(ctx),
        title: Text(title, style: TextStyle(color: AppColors.textMainOf(ctx), fontWeight: FontWeight.w700)),
        content: Text(body, style: TextStyle(color: AppColors.textMutedOf(ctx))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ShadButton.destructive(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (confirm == true) {
      await onDelete();
      await loadAllAdminData();
    }
  }

  Future<void> _testFonte(FonteDados f) async {
    setState(() {
      running = true;
      runningStatus = 'Testando driver ${f.driver} (${f.slug})...';
    });
    final res = await SyncService.testFonteDriver(f);
    if (!mounted) return;
    setState(() {
      running = false;
      runningStatus = null;
    });
    await loadAllAdminData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res['success'] == true
              ? 'Driver ${f.driver} OK: ${res['count']} imóveis em ${res['latency_ms']}ms!'
              : 'Falha em ${f.driver}: ${res['error']}',
        ),
      ),
    );
  }

  Future<void> _testToken(TokenPool t) async {
    setState(() {
      running = true;
      runningStatus = 'Testando chave ${t.provedor} (${t.tokenMascarado})...';
    });
    final res = await ScraperService.testarChave(t.provedor, t.token);
    if (!mounted) return;
    setState(() {
      running = false;
      runningStatus = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${res['message']} (${res['latency_ms'] ?? 0}ms)'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Administração & Cron'),
        actions: [
          IconButton(
            tooltip: 'Atualizar Dados',
            onPressed: loadAllAdminData,
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: TabBar(
          controller: tabController,
          isScrollable: true,
          indicatorColor: AppColors.brand,
          labelColor: AppColors.brand,
          unselectedLabelColor: AppColors.textMutedOf(context),
          labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          tabs: [
            Tab(text: 'Rotinas (${filtros.length})'),
            Tab(text: 'Fontes (${fontes.length})'),
            Tab(text: 'Chaves (${tokens.length})'),
            Tab(text: 'Logs (${logs.length})'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (running && runningStatus != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: AppColors.brand.withOpacity(0.14),
              child: Row(
                children: [
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brand)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      runningStatus!,
                      style: AppTheme.mono(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.brand),
                    ),
                  ),
                ],
              ),
            ),
          // KPI Row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _kpi('IMÓVEIS', '${stats['total_imoveis'] ?? 0}', AppColors.brand),
                  const SizedBox(width: 8),
                  _kpi('DESC. MÉDIO', '${((stats['desconto_medio'] as double?) ?? 0).toStringAsFixed(1)}%', AppColors.discount),
                  const SizedBox(width: 8),
                  _kpi('ROTINAS ATIVAS', '${stats['total_filtros'] ?? 0}', AppColors.success),
                  const SizedBox(width: 8),
                  _kpi('CHAVES ATIVAS', '${stats['tokens_ativos'] ?? 0}', AppColors.warning),
                ],
              ),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: AppColors.brand))
                : TabBarView(
                    controller: tabController,
                    children: [
                      _buildRotinasTab(),
                      _buildFontesTab(),
                      _buildTokensTab(),
                      _buildLogsTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _kpi(String label, String value, Color color) {
    return Container(
      width: 118,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: AppColors.textDimOf(context), fontSize: 9.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(value, style: AppTheme.mono(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  // =========================================================================
  // TAB 1: ROTINAS
  // =========================================================================
  Widget _buildRotinasTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: ShadButton(
                onPressed: running ? null : () => openFiltroModal(),
                icon: const Icon(Icons.add, size: 17),
                child: const Text('Nova Rotina'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ShadButton.success(
                onPressed: running ? null : runAllRoutines,
                icon: const Icon(Icons.download_for_offline_outlined, size: 17),
                child: const Text('Baixar Tudo'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtros.isEmpty)
          ShadCard(content: Center(child: Text('Nenhuma rotina cadastrada.', style: TextStyle(color: AppColors.textMutedOf(context))))),
        ...filtros.map((f) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ShadCard(
                header: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.nome, style: TextStyle(color: AppColors.textMainOf(context), fontSize: 14.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: [
                              ShadBadge(child: Text('UF: ${f.uf}')),
                              if (f.municipio != null && f.municipio!.isNotEmpty) ShadBadge.secondary(child: Text(f.municipio!)),
                              if (f.tipo != null && f.tipo!.isNotEmpty) ShadBadge.secondary(child: Text(f.tipo!)),
                              ShadBadge.outline(child: Text('${f.maxPaginas} págs')),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: f.ativo,
                      activeColor: AppColors.success,
                      onChanged: (_) async {
                        if (f.id != null) {
                          await DBHelper.instance.toggleFiltro(f.id!, f.ativo);
                          await loadAllAdminData();
                        }
                      },
                    ),
                  ],
                ),
                content: Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: f.fontesList.map((s) => ShadBadge.secondary(child: Text(s.toUpperCase()))).toList(),
                ),
                footer: Row(
                  children: [
                    Expanded(
                      child: ShadButton.outline(
                        height: 34,
                        onPressed: running ? null : () => runSingleRoutine(f),
                        icon: const Icon(Icons.play_arrow, size: 16, color: AppColors.brand),
                        child: const Text('Executar', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Editar Rotina',
                      onPressed: () => openFiltroModal(filtro: f),
                      icon: const Icon(Icons.edit_outlined, size: 19),
                    ),
                    IconButton(
                      tooltip: 'Excluir Rotina',
                      onPressed: () => _confirmDelete(
                        'Excluir Rotina?',
                        'Remover "${f.nome}"? Os imóveis já salvos serão mantidos.',
                        () async {
                          if (f.id != null) await DBHelper.instance.deleteFiltro(f.id!);
                        },
                      ),
                      icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.discount),
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  // =========================================================================
  // TAB 2: FONTES DE DADOS
  // =========================================================================
  Widget _buildFontesTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        SizedBox(
          width: double.infinity,
          child: ShadButton(
            onPressed: () => openFonteModal(),
            icon: const Icon(Icons.add, size: 17),
            child: const Text('Cadastrar Nova Fonte'),
          ),
        ),
        const SizedBox(height: 12),
        ...fontes.map((ft) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ShadCard(
                header: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ft.nome, style: TextStyle(color: AppColors.textMainOf(context), fontSize: 14.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              ShadBadge(child: Text(ft.driver)),
                              ShadBadge.secondary(child: Text('slug: ${ft.slug}')),
                              ShadBadge.success(child: Text('${ft.totalColetados} coletados')),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: ft.ativo,
                      activeColor: AppColors.success,
                      onChanged: (_) async {
                        if (ft.id != null) {
                          await DBHelper.instance.toggleFonte(ft.id!, ft.ativo);
                          await loadAllAdminData();
                        }
                      },
                    ),
                  ],
                ),
                content: Text(
                  ft.urlBase.isNotEmpty ? ft.urlBase : (ft.descricao ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.mono(fontSize: 11, color: AppColors.textDimOf(context)),
                ),
                footer: Row(
                  children: [
                    Expanded(
                      child: ShadButton.outline(
                        height: 34,
                        onPressed: running ? null : () => _testFonte(ft),
                        icon: const Icon(Icons.play_circle_outline, size: 16, color: AppColors.brand),
                        child: const Text('Testar Driver', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Editar Fonte',
                      onPressed: () => openFonteModal(fonte: ft),
                      icon: const Icon(Icons.edit_outlined, size: 19),
                    ),
                    IconButton(
                      tooltip: 'Excluir Fonte',
                      onPressed: () => _confirmDelete(
                        'Excluir Fonte?',
                        'Remover "${ft.nome}" (${ft.driver})?',
                        () async {
                          if (ft.id != null) await DBHelper.instance.deleteFonte(ft.id!);
                        },
                      ),
                      icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.discount),
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  // =========================================================================
  // TAB 3: CHAVES & PROXY POOL
  // =========================================================================
  Widget _buildTokensTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        SizedBox(
          width: double.infinity,
          child: ShadButton(
            onPressed: () => openTokenModal(),
            icon: const Icon(Icons.key_outlined, size: 17),
            child: const Text('Adicionar Chave Scrape.do / Firecrawl'),
          ),
        ),
        const SizedBox(height: 12),
        ...tokens.map((t) {
          final isOk = t.isOperational;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ShadCard(
              header: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ShadBadge(child: Text(t.provedor.toUpperCase())),
                            const SizedBox(width: 6),
                            isOk
                                ? const ShadBadge.success(child: Text('OPERACIONAL'))
                                : ShadBadge.warning(child: Text(t.estadoManual.toUpperCase())),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(t.tokenMascarado, style: AppTheme.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMainOf(context))),
                      ],
                    ),
                  ),
                  Switch(
                    value: t.estadoManual == 'ativo',
                    activeColor: AppColors.success,
                    onChanged: (_) async {
                      if (t.id != null) {
                        await DBHelper.instance.toggleToken(t.id!, t.estadoManual == 'ativo');
                        await loadAllAdminData();
                      }
                    },
                  ),
                ],
              ),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Uso: ${t.requisicoesUsadas} / ${t.limiteMensal} reqs  •  Falhas: ${t.falhasConsecutivas}',
                    style: AppTheme.mono(fontSize: 11, color: AppColors.textMutedOf(context)),
                  ),
                  if (t.ultimoErro != null && t.ultimoErro!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Último erro: ${t.ultimoErro}', style: const TextStyle(color: AppColors.discount, fontSize: 11)),
                  ],
                ],
              ),
              footer: Row(
                children: [
                  Expanded(
                    child: ShadButton.outline(
                      height: 34,
                      onPressed: running ? null : () => _testToken(t),
                      icon: const Icon(Icons.bolt, size: 16, color: AppColors.warning),
                      child: const Text('Testar Chave', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Editar Chave',
                    onPressed: () => openTokenModal(token: t),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                  IconButton(
                    tooltip: 'Excluir Chave',
                    onPressed: () => _confirmDelete(
                      'Excluir Chave?',
                      'Remover chave ${t.tokenMascarado} (${t.provedor})?',
                      () async {
                        if (t.id != null) await DBHelper.instance.deleteToken(t.id!);
                      },
                    ),
                    icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.discount),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // =========================================================================
  // TAB 4: LOGS DE EXECUÇÃO
  // =========================================================================
  Widget _buildLogsTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Histórico Recente', style: TextStyle(color: AppColors.textMainOf(context), fontSize: 14, fontWeight: FontWeight.w700)),
            if (logs.isNotEmpty)
              TextButton.icon(
                onPressed: () async {
                  await DBHelper.instance.clearLogs();
                  await loadAllAdminData();
                },
                icon: const Icon(Icons.delete_sweep_outlined, size: 16, color: AppColors.discount),
                label: const Text('Limpar', style: TextStyle(color: AppColors.discount, fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (logs.isEmpty)
          ShadCard(content: Center(child: Text('Nenhuma execução registrada.', style: TextStyle(color: AppColors.textMutedOf(context))))),
        ...logs.map((l) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ShadCard(
                header: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(l.filtroNome, style: TextStyle(color: AppColors.textMainOf(context), fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ),
                    l.status == 'sucesso'
                        ? const ShadBadge.success(child: Text('SUCESSO'))
                        : (l.status == 'parcial'
                            ? const ShadBadge.warning(child: Text('PARCIAL'))
                            : const ShadBadge.destructive(child: Text('ERRO'))),
                  ],
                ),
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '+${l.novos} novos  •  ${l.atualizados} atualizados  •  ${l.totalPaginas} págs  •  ${l.tempoSegundos}s',
                      style: AppTheme.mono(fontSize: 11.5, color: AppColors.textMutedOf(context)),
                    ),
                    if (l.detalhes != null && l.detalhes!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(l.detalhes!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textDimOf(context), fontSize: 11)),
                    ],
                  ],
                ),
              ),
            )),
      ],
    );
  }
}
