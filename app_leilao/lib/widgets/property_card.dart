import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../models/imovel.dart';
import 'shad_components.dart';

class PropertyCard extends StatelessWidget {
  final Imovel imovel;
  final bool isFavorito;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorito;

  const PropertyCard({
    super.key,
    required this.imovel,
    required this.isFavorito,
    required this.onTap,
    required this.onToggleFavorito,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$', decimalDigits: 0);
    final hasDesc = imovel.desconto != null && imovel.desconto! > 0;
    final econ = imovel.economia;
    final hasEncerramento = imovel.dataEncerramento != null && imovel.dataEncerramento!.trim().isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderOf(context), width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                imovel.imagem.isNotEmpty
                    ? Image.network(
                        imovel.imagem,
                        height: 165,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _placeholder(context),
                      )
                    : _placeholder(context),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.72),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      imovel.fonteSlug.toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.4),
                    ),
                  ),
                ),
                if (hasDesc)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.discount,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '-${imovel.desconto!.toStringAsFixed(0)}% OFF',
                        style: AppTheme.mono(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: InkWell(
                    onTap: onToggleFavorito,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isFavorito ? Icons.favorite : Icons.favorite_border,
                        color: isFavorito ? AppColors.discountLight : Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ShadBadge.secondary(child: Text(imovel.tipo)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${imovel.cidade.isNotEmpty ? imovel.cidade : 'Localidade'} / ${imovel.uf}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    imovel.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.textMainOf(context), fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.25),
                  ),
                  if (imovel.endereco.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      imovel.endereco,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textDimOf(context), fontSize: 11.5),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.elevatedOf(context),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('LANCE / VENDA', style: TextStyle(color: AppColors.textDimOf(context), fontSize: 9.5, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              imovel.valorLeilao != null ? fmt.format(imovel.valorLeilao) : 'Sob Consulta',
                              style: AppTheme.mono(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.isDark(context) ? AppColors.successLight : AppColors.success,
                              ),
                            ),
                          ],
                        ),
                        if (imovel.valorAvaliacao != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('AVALIAÇÃO', style: TextStyle(color: AppColors.textDimOf(context), fontSize: 9.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text(
                                fmt.format(imovel.valorAvaliacao),
                                style: AppTheme.mono(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textDimOf(context),
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (econ != null || hasEncerramento) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (econ != null)
                          ShadBadge.destructive(
                            child: Text(
                              'Economia: ${fmt.format(econ)}',
                              style: AppTheme.mono(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.isDark(context) ? AppColors.discountLight : AppColors.discount,
                              ),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        if (hasEncerramento)
                          Row(
                            children: [
                              Icon(Icons.event_available, size: 13, color: AppColors.warning),
                              const SizedBox(width: 4),
                              Text(
                                imovel.dataEncerramento!,
                                style: AppTheme.mono(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.warning),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      height: 165,
      width: double.infinity,
      color: AppColors.elevatedOf(context),
      child: Center(
        child: Icon(Icons.home_work_outlined, size: 42, color: AppColors.textDimOf(context)),
      ),
    );
  }
}
