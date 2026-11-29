import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../constants/states.dart';
import '../constants/theme_controller.dart';
import '../database/db_helper.dart';
import '../models/fonte_dados.dart';
import '../models/imovel.dart';
import '../services/scraper_service.dart';
import '../services/scrapers/scraper_utils.dart';
import '../widgets/property_card.dart';
import '../widgets/property_detail_modal.dart';
import '../widgets/property_list.dart';
import '../widgets/property_table.dart';
import '../widgets/shad_components.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  List<Imovel> imoveis = [];
  Set<String> favoritosHashes = {};
  List<String> cidadesDisponiveis = [];
  Map<String, int> cidadesQty = {};
  List<String> cidadesSelecionadas = [];
  List<FonteDados> fontesDb = [];

  bool loading = true;
  bool loadingMore = false;
  bool modoOnline = false;
  bool apenasSalvos = false;
  String viewMode = 'grid'; // 'grid', 'table', 'list'
  String uf = 'MA';
  String tipo = 'todos';
  String fonte = 'todas';
  String? dataFinal;
  String ordem = 'desconto_desc';
  int paginaAtual = 1;
  int totalPaginas = 1;
  String? onlineStatusMsg;

  final searchController = TextEditingController();

  static const Map<String, String> tiposMap = {
    'todos': 'Todos os Tipos',
    'apartamento': 'Apartamento',
    'casa': 'Casa',
    'terreno': 'Terreno',
    'rural': 'Rural / Fazenda',
    'comercial': 'Comercial / Sala',
    'galpao': 'Galpão',
  };

  static const Map<String, String> ordenacoesMap = {
    'desconto_desc': 'Maior Desconto %',
    'desconto_asc': 'Menor Desconto %',
    'valor_asc': 'Menor Preço',
    'valor_desc': 'Maior Preço',
    'avaliacao_desc': 'Maior Avaliação',
    'encerramento_asc': 'Encerramento Próximo',
    'recentes': 'Mais Recentes',
  };

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  Future<void> _initLoad() async {
    final ft = await DBHelper.instance.getFontes();
    if (mounted) setState(() => fontesDb = ft);
    await loadProperties(resetPage: true);
    _loadCidadesForUf(uf);
  }

  Future<void> _loadCidadesForUf(String targetUf) async {
    final dbCidades = await DBHelper.instance.getCidadesByUf(targetUf);
    final Map<String, String> unique = {};
    final qtyMap = <String, int>{};

    void addCity(String raw, [int? qty]) {
      final clean = raw.trim();
      if (clean.isEmpty) return;
      final norm = ScraperUtils.normalizeText(clean);
      if (!unique.containsKey(norm) || (!ScraperUtils.hasAccents(unique[norm]!) && ScraperUtils.hasAccents(clean))) {
        unique[norm] = ScraperUtils.titleCase(clean);
      }
      final display = unique[norm]!;
      if (qty != null && qty > 0) {
        qtyMap[display] = (qtyMap[display] ?? 0) > qty ? qtyMap[display]! : qty;
      }
    }

    for (final c in dbCidades) {
      addCity(c);
    }

    try {
      final onlineCidades = await ScraperService.getMunicipiosOnline(targetUf);
      for (final c in onlineCidades) {
        addCity((c['nome'] ?? '').toString(), c['qty'] as int?);
      }
    } catch (_) {}

    final sorted = unique.values.toList()..sort();
    if (mounted) {
      setState(() {
        cidadesDisponiveis = sorted;
        cidadesQty = qtyMap;
      });
    }
  }

  Future<void> loadProperties({bool resetPage = true}) async {
    if (resetPage) paginaAtual = 1;
    setState(() {
      if (resetPage) {
        loading = true;
      } else {
        loadingMore = true;
      }
      onlineStatusMsg = null;
    });

    final favs = await DBHelper.instance.getFavoritosHashes();

    if (modoOnline) {
      final targetFonte = fonte == 'todas' ? 'leilaoimovel' : fonte;
      final res = await ScraperService.scrapeOnline(
        fonteSlug: targetFonte,
        uf: uf,
        municipio: cidadesSelecionadas.isNotEmpty ? cidadesSelecionadas.join(',') : null,
        tipo: tipo != 'todos' ? tipo : null,
        pagina: paginaAtual,
        termoBusca: searchController.text.trim().isNotEmpty ? searchController.text.trim() : null,
        dataFinal: dataFinal,
      );

      if (res.success && res.data.isNotEmpty) {
        for (final im in res.data) {
          await DBHelper.instance.upsertImovel(im);
        }
      }

      var list = List<Imovel>.from(res.data);
      if (apenasSalvos) {
        list = list.where((i) => favs.contains(i.hashImovel)).toList();
      }
      _sortInMemory(list);

      if (mounted) {
        setState(() {
          if (resetPage) {
            imoveis = list;
          } else {
            imoveis = [...imoveis, ...list];
          }
          favoritosHashes = favs;
          totalPaginas = res.totalPaginas;
          loading = false;
          loadingMore = false;
          if (!res.success) {
            onlineStatusMsg = res.error ?? 'Falha ao consultar em tempo real.';
          } else if (list.isEmpty) {
            onlineStatusMsg = 'Nenhum imóvel encontrado online para os filtros atuais.';
          }
        });
      }
      return;
    }

    // Modo Offline (SQLite Local)
    final list = await DBHelper.instance.getImoveis(
      uf: uf,
      municipios: cidadesSelecionadas.isNotEmpty ? cidadesSelecionadas : null,
      tipo: tipo != 'todos' ? tipo : null,
      fonte: fonte != 'todas' ? fonte : null,
      dataFinal: dataFinal,
      busca: searchController.text,
      apenasFavoritos: apenasSalvos,
      ordem: ordem,
      limit: 60,
      offset: (paginaAtual - 1) * 60,
    );

    if (mounted) {
      setState(() {
        if (resetPage) {
          imoveis = list;
        } else {
          imoveis = [...imoveis, ...list];
        }
        favoritosHashes = favs;
        totalPaginas = list.length >= 60 ? paginaAtual + 1 : paginaAtual;
        loading = false;
        loadingMore = false;
      });
    }
  }

  void _sortInMemory(List<Imovel> list) {
    list.sort((a, b) {
      switch (ordem) {
        case 'desconto_asc':
          return (a.desconto ?? 0).compareTo(b.desconto ?? 0);
        case 'valor_asc':
          return (a.valorLeilao ?? 999999999).compareTo(b.valorLeilao ?? 999999999);
        case 'valor_desc':
          return (b.valorLeilao ?? 0).compareTo(a.valorLeilao ?? 0);
        case 'avaliacao_desc':
          return (b.valorAvaliacao ?? 0).compareTo(a.valorAvaliacao ?? 0);
        case 'encerramento_asc':
          return (a.dataEncerramento ?? '9999').compareTo(b.dataEncerramento ?? '9999');
        default:
          return (b.desconto ?? 0).compareTo(a.desconto ?? 0);
      }
    });
  }

  Future<void> toggleFavorite(String hash) async {
    final res = await DBHelper.instance.toggleFavorito(hash);
    setState(() {
      if (res) {
        favoritosHashes.add(hash);
      } else {
        favoritosHashes.remove(hash);
      }
    });
  }

  void openDetail(Imovel imovel) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PropertyDetailModal(imovel: imovel),
    ).then((_) => loadProperties(resetPage: true));
  }

  void clearAllFilters() {
    setState(() {
      searchController.clear();
      cidadesSelecionadas.clear();
      tipo = 'todos';
      fonte = 'todas';
      dataFinal = null;
      apenasSalvos = false;
      ordem = 'desconto_desc';
    });
    loadProperties(resetPage: true);
  }

  String _fonteDisplayName(String slug) {
    if (slug == 'todas') return 'Todas as Fontes';
    for (final f in fontesDb) {
      if (f.slug == slug) return f.nome;
    }
    return slug.toUpperCase();
  }

  // =========================================================================
  // PICKERS & MODALS
  // =========================================================================
  void openUfPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.canvasOf(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Selecionar Estado (UF)', style: TextStyle(color: AppColors.textMainOf(ctx), fontSize: 16, fontWeight: FontWeight.w700)),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              children: kEstadosBrasil.map((e) {
                final selected = e.sigla == uf;
                return ListTile(
                  leading: ShadBadge(child: Text(e.sigla)),
                  title: Text(e.nome, style: TextStyle(color: AppColors.textMainOf(ctx), fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
                  trailing: selected ? const Icon(Icons.check_circle, color: AppColors.brand) : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      uf = e.sigla;
                      cidadesSelecionadas.clear();
                    });
                    loadProperties(resetPage: true);
                    _loadCidadesForUf(e.sigla);
                  },
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  void openMunicipiosPicker() {
    final searchCityCtrl = TextEditingController();
    List<String> tempSelected = List.from(cidadesSelecionadas);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasOf(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final query = searchCityCtrl.text.trim().toLowerCase();
          final filtered = cidadesDisponiveis.where((c) => c.toLowerCase().contains(query)).toList();

          return Container(
            height: MediaQuery.of(context).size.height * 0.78,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Municípios em $uf (${cidadesDisponiveis.length})', style: TextStyle(color: AppColors.textMainOf(ctx), fontSize: 16, fontWeight: FontWeight.w700)),
                    TextButton(
                      onPressed: () => setModalState(() => tempSelected.clear()),
                      child: const Text('Limpar', style: TextStyle(color: AppColors.discount)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: searchCityCtrl,
                  autofocus: true,
                  onChanged: (_) => setModalState(() {}),
                  onSubmitted: (_) {
                    if (filtered.isNotEmpty) {
                      final first = filtered.first;
                      if (!tempSelected.contains(first)) {
                        setModalState(() {
                          tempSelected.add(first);
                          searchCityCtrl.clear();
                        });
                      }
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'Filtrar município (Enter seleciona o 1º)...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    filled: true,
                    fillColor: AppColors.surfaceOf(ctx),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.borderOf(ctx))),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                if (tempSelected.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: tempSelected
                        .map((c) => Chip(
                              label: Text(c, style: const TextStyle(fontSize: 11.5)),
                              onDeleted: () => setModalState(() => tempSelected.remove(c)),
                              deleteIconColor: AppColors.discount,
                            ))
                        .toList(),
                  ),
                ],
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(child: Text('Nenhum município encontrado.', style: TextStyle(color: AppColors.textDimOf(ctx))))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final city = filtered[i];
                            final checked = tempSelected.contains(city);
                            final qty = cidadesQty[city];
                            return CheckboxListTile(
                              value: checked,
                              activeColor: AppColors.brand,
                              title: Text(city, style: TextStyle(color: AppColors.textMainOf(ctx), fontSize: 14)),
                              subtitle: qty != null && qty > 0 ? Text('$qty imóveis disponíveis', style: TextStyle(color: AppColors.textDimOf(ctx), fontSize: 11)) : null,
                              onChanged: (v) {
                                setModalState(() {
                                  if (v == true) {
                                    tempSelected.add(city);
                                  } else {
                                    tempSelected.remove(city);
                                  }
                                });
                              },
                            );
                          },
                        ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ShadButton(
                    height: 44,
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() => cidadesSelecionadas = tempSelected);
                      loadProperties(resetPage: true);
                    },
                    child: Text('Aplicar (${tempSelected.length} selecionados)', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void openSimplePicker({
    required String title,
    required Map<String, String> items,
    required String current,
    required Function(String) onSelect,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.canvasOf(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: TextStyle(color: AppColors.textMainOf(ctx), fontSize: 16, fontWeight: FontWeight.w700)),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: items.entries.map((e) {
                final sel = e.key == current;
                return ListTile(
                  title: Text(e.value, style: TextStyle(color: AppColors.textMainOf(ctx), fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
                  trailing: sel ? const Icon(Icons.check_circle, color: AppColors.brand) : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    onSelect(e.key);
                  },
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> openDatePicker() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) {
      setState(() => dataFinal = DateFormat('dd/MM/yyyy').format(picked));
      loadProperties(resetPage: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final fontesOptions = <String, String>{'todas': 'Todas as Fontes'};
    for (final f in fontesDb) {
      fontesOptions[f.slug] = f.nome;
    }

    final hasActiveFilters = cidadesSelecionadas.isNotEmpty ||
        tipo != 'todos' ||
        fonte != 'todas' ||
        dataFinal != null ||
        apenasSalvos ||
        searchController.text.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: Text('i', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Geo Busca Imóveis', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  Text('Portal de Oportunidades', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: AppColors.textDim)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Toggle Online / Offline
          GestureDetector(
            onTap: () {
              setState(() => modoOnline = !modoOnline);
              loadProperties(resetPage: true);
            },
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 11),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: modoOnline ? AppColors.success.withOpacity(0.15) : AppColors.elevatedOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: modoOnline ? AppColors.success : AppColors.borderSubtleOf(context)),
              ),
              child: Row(
                children: [
                  Icon(
                    modoOnline ? Icons.wifi_tethering : Icons.storage_rounded,
                    size: 14,
                    color: modoOnline ? (isDark ? AppColors.successLight : AppColors.success) : AppColors.textMutedOf(context),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    modoOnline ? 'ONLINE' : 'LOCAL',
                    style: AppTheme.mono(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: modoOnline ? (isDark ? AppColors.successLight : AppColors.success) : AppColors.textMutedOf(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Alternar Tema',
            onPressed: () => ThemeController.toggle(),
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 20),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => loadProperties(resetPage: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          children: [
            // Barra de Busca Geral
            TextField(
              controller: searchController,
              onSubmitted: (_) => loadProperties(resetPage: true),
              decoration: InputDecoration(
                hintText: 'Buscar endereço, bairro, matrícula, leiloeiro...',
                prefixIcon: const Icon(Icons.search, size: 19),
                suffixIcon: searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          searchController.clear();
                          loadProperties(resetPage: true);
                        },
                      )
                    : IconButton(
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        onPressed: () => loadProperties(resetPage: true),
                      ),
                filled: true,
                fillColor: AppColors.surfaceOf(context),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.borderOf(context))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.borderOf(context))),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              ),
            ),

            const SizedBox(height: 10),
            // Linha de Filtros Rápidos
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterPill(
                    label: 'UF: $uf',
                    icon: Icons.map_outlined,
                    active: true,
                    onTap: openUfPicker,
                  ),
                  const SizedBox(width: 7),
                  _filterPill(
                    label: cidadesSelecionadas.isEmpty ? 'Municípios' : 'Cidades (${cidadesSelecionadas.length})',
                    icon: Icons.location_city_outlined,
                    active: cidadesSelecionadas.isNotEmpty,
                    onTap: openMunicipiosPicker,
                  ),
                  const SizedBox(width: 7),
                  _filterPill(
                    label: _fonteDisplayName(fonte),
                    icon: Icons.public_outlined,
                    active: fonte != 'todas',
                    onTap: () => openSimplePicker(
                      title: 'Fonte de Dados',
                      items: fontesOptions,
                      current: fonte,
                      onSelect: (val) {
                        setState(() => fonte = val);
                        loadProperties(resetPage: true);
                      },
                    ),
                  ),
                  const SizedBox(width: 7),
                  _filterPill(
                    label: tiposMap[tipo] ?? 'Tipo',
                    icon: Icons.apartment_outlined,
                    active: tipo != 'todos',
                    onTap: () => openSimplePicker(
                      title: 'Tipo de Imóvel',
                      items: tiposMap,
                      current: tipo,
                      onSelect: (val) {
                        setState(() => tipo = val);
                        loadProperties(resetPage: true);
                      },
                    ),
                  ),
                  const SizedBox(width: 7),
                  _filterPill(
                    label: dataFinal != null ? 'Até $dataFinal' : 'Encerramento',
                    icon: Icons.event_outlined,
                    active: dataFinal != null,
                    onTap: openDatePicker,
                  ),
                  const SizedBox(width: 7),
                  _filterPill(
                    label: 'Favoritos (${favoritosHashes.length})',
                    icon: Icons.favorite_border,
                    active: apenasSalvos,
                    onTap: () {
                      setState(() => apenasSalvos = !apenasSalvos);
                      loadProperties(resetPage: true);
                    },
                  ),
                ],
              ),
            ),

            if (hasActiveFilters) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ...cidadesSelecionadas.map((c) => _activeChip(c, () {
                        setState(() => cidadesSelecionadas.remove(c));
                        loadProperties(resetPage: true);
                      })),
                  if (tipo != 'todos')
                    _activeChip(tiposMap[tipo]!, () {
                      setState(() => tipo = 'todos');
                      loadProperties(resetPage: true);
                    }),
                  if (fonte != 'todas')
                    _activeChip(_fonteDisplayName(fonte), () {
                      setState(() => fonte = 'todas');
                      loadProperties(resetPage: true);
                    }),
                  if (dataFinal != null)
                    _activeChip('Até $dataFinal', () {
                      setState(() => dataFinal = null);
                      loadProperties(resetPage: true);
                    }),
                  TextButton.icon(
                    onPressed: clearAllFilters,
                    icon: const Icon(Icons.filter_alt_off, size: 14, color: AppColors.discount),
                    label: const Text('Limpar Tudo', style: TextStyle(color: AppColors.discount, fontSize: 11.5)),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 10),
            // Barra de Resultados + Ordenação + Modo de Visualização
            Row(
              children: [
                Text(
                  '${imoveis.length} imóveis',
                  style: AppTheme.mono(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMutedOf(context)),
                ),
                const Spacer(),
                InkWell(
                  onTap: () => openSimplePicker(
                    title: 'Ordenar por',
                    items: ordenacoesMap,
                    current: ordem,
                    onSelect: (val) {
                      setState(() => ordem = val);
                      loadProperties(resetPage: true);
                    },
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.sort, size: 15, color: AppColors.brand),
                      const SizedBox(width: 4),
                      Text(ordenacoesMap[ordem] ?? 'Ordenar', style: const TextStyle(color: AppColors.brand, fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _viewSwitch(),
              ],
            ),

            const SizedBox(height: 12),

            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Center(child: CircularProgressIndicator(color: AppColors.brand)),
              )
            else if (imoveis.isEmpty)
              ShadCard(
                padding: const EdgeInsets.all(28),
                content: Center(
                  child: Column(
                    children: [
                      Icon(Icons.search_off_rounded, size: 42, color: AppColors.textDimOf(context)),
                      const SizedBox(height: 10),
                      Text(
                        onlineStatusMsg ?? 'Nenhum imóvel encontrado em $uf com esses filtros.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 13.5),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (!modoOnline)
                            ShadButton(
                              onPressed: () {
                                setState(() => modoOnline = true);
                                loadProperties(resetPage: true);
                              },
                              icon: const Icon(Icons.wifi_tethering, size: 16),
                              child: const Text('Buscar Online Agora'),
                            ),
                          ShadButton.outline(
                            onPressed: clearAllFilters,
                            child: const Text('Limpar Filtros'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              if (viewMode == 'grid')
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: imoveis.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final im = imoveis[i];
                    return PropertyCard(
                      imovel: im,
                      isFavorito: favoritosHashes.contains(im.hashImovel),
                      onTap: () => openDetail(im),
                      onToggleFavorito: () => toggleFavorite(im.hashImovel),
                    );
                  },
                )
              else if (viewMode == 'table')
                PropertyTable(imoveis: imoveis, onTap: openDetail)
              else
                PropertyList(
                  imoveis: imoveis,
                  favoritosHashes: favoritosHashes,
                  onTap: openDetail,
                  onToggleFavorito: toggleFavorite,
                ),

              if (paginaAtual < totalPaginas || imoveis.length >= 60) ...[
                const SizedBox(height: 16),
                Center(
                  child: ShadButton.outline(
                    onPressed: loadingMore
                        ? null
                        : () {
                            paginaAtual++;
                            loadProperties(resetPage: false);
                          },
                    icon: loadingMore
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.expand_more, size: 18),
                    child: Text(loadingMore ? 'Carregando...' : 'Carregar Mais (Página ${paginaAtual + 1})'),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _filterPill({required String label, required IconData icon, required bool active, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.brand.withOpacity(0.12) : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? AppColors.brand.withOpacity(0.45) : AppColors.borderOf(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? AppColors.brand : AppColors.textMutedOf(context)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: active ? AppColors.brand : AppColors.textMainOf(context),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _activeChip(String label, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.brand.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.brand.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(color: AppColors.brand, fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          GestureDetector(onTap: onRemove, child: const Icon(Icons.close, size: 13, color: AppColors.brand)),
        ],
      ),
    );
  }

  Widget _viewSwitch() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          _viewBtn('grid', Icons.grid_view_rounded),
          _viewBtn('table', Icons.table_rows_outlined),
          _viewBtn('list', Icons.view_list_rounded),
        ],
      ),
    );
  }

  Widget _viewBtn(String mode, IconData icon) {
    final active = viewMode == mode;
    return InkWell(
      onTap: () => setState(() => viewMode = mode),
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: active ? AppColors.brand : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(icon, size: 16, color: active ? Colors.white : AppColors.textDimOf(context)),
      ),
    );
  }
}
