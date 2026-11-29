import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../models/imovel.dart';
import 'shad_components.dart';

class PropertyList extends StatelessWidget {
  final List<Imovel> imoveis;
  final Set<String> favoritosHashes;
  final Function(Imovel) onTap;
  final Function(String) onToggleFavorito;

  const PropertyList({
    super.key,
    required this.imoveis,
    required this.favoritosHashes,
    required this.onTap,
    required this.onToggleFavorito,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$', decimalDigits: 0);
    final isDark = AppColors.isDark(context);

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: imoveis.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final im = imoveis[i];
        final isFav = favoritosHashes.contains(im.hashImovel);

        return InkWell(
          onTap: () => onTap(im),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: im.imagem.isNotEmpty
                      ? Image.network(
                          im.imagem,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _thumb(context),
                        )
                      : _thumb(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ShadBadge.secondary(child: Text(im.fonteSlug.toUpperCase())),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${im.cidade}/${im.uf}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        im.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.textMainOf(context), fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            im.valorLeilao != null ? fmt.format(im.valorLeilao) : 'Consulta',
                            style: AppTheme.mono(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppColors.successLight : AppColors.success,
                            ),
                          ),
                          if (im.desconto != null && im.desconto! > 0) ...[
                            const SizedBox(width: 8),
                            ShadBadge.destructive(
                              child: Text('-${im.desconto!.toStringAsFixed(0)}%', style: AppTheme.mono(fontSize: 10)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => onToggleFavorito(im.hashImovel),
                  icon: Icon(
                    isFav ? Icons.favorite : Icons.favorite_border,
                    color: isFav ? AppColors.discount : AppColors.textDimOf(context),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _thumb(BuildContext context) => Container(
        width: 72,
        height: 72,
        color: AppColors.elevatedOf(context),
        child: Icon(Icons.home_work_outlined, color: AppColors.textDimOf(context)),
      );
}
