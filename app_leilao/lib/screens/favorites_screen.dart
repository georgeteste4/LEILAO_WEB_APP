import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../database/db_helper.dart';
import '../models/imovel.dart';
import '../widgets/property_card.dart';
import '../widgets/property_detail_modal.dart';
import '../widgets/shad_components.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<Imovel> favoritos = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    setState(() => loading = true);
    final list = await DBHelper.instance.getImoveisFavoritos();
    if (!mounted) return;
    setState(() {
      favoritos = list;
      loading = false;
    });
  }

  Future<void> removeFavorite(String hash) async {
    await DBHelper.instance.toggleFavorito(hash);
    await loadFavorites();
  }

  void openDetail(Imovel imovel) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PropertyDetailModal(imovel: imovel),
    ).then((_) => loadFavorites());
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$', decimalDigits: 0);
    double economiaTotal = 0;
    for (final im in favoritos) {
      if (im.economia != null) economiaTotal += im.economia!;
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.favorite, color: AppColors.discount, size: 20),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Imóveis Salvos', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                Text(
                  '${favoritos.length} oportunidades favoritadas',
                  style: TextStyle(color: AppColors.textDimOf(context), fontSize: 11),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh, size: 20), onPressed: loadFavorites),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.brand))
          : favoritos.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: ShadCard(
                      padding: const EdgeInsets.all(24),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.favorite_border, size: 44, color: AppColors.textDimOf(context)),
                          const SizedBox(height: 12),
                          Text('Nenhum imóvel favoritado', style: TextStyle(color: AppColors.textMainOf(context), fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text(
                            'Toque no coração em qualquer imóvel do catálogo para salvá-lo aqui e acompanhar o potencial de economia.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: loadFavorites,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      if (economiaTotal > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ShadCard(
                            content: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('ECONOMIA POTENCIAL ACUMULADA', style: TextStyle(color: AppColors.textDimOf(context), fontSize: 10.5, fontWeight: FontWeight.w800)),
                                Text(
                                  fmt.format(economiaTotal),
                                  style: AppTheme.mono(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.discount),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ...favoritos.map((im) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: PropertyCard(
                              imovel: im,
                              isFavorito: true,
                              onTap: () => openDetail(im),
                              onToggleFavorito: () => removeFavorite(im.hashImovel),
                            ),
                          )),
                    ],
                  ),
                ),
    );
  }
}
