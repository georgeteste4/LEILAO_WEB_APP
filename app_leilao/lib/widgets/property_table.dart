import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../models/imovel.dart';
import 'shad_components.dart';

class PropertyTable extends StatelessWidget {
  final List<Imovel> imoveis;
  final Function(Imovel) onTap;

  const PropertyTable({super.key, required this.imoveis, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$', decimalDigits: 0);
    final isDark = AppColors.isDark(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: DataTable(
          headingRowHeight: 42,
          dataRowMinHeight: 52,
          dataRowMaxHeight: 62,
          columnSpacing: 16,
          headingRowColor: MaterialStateProperty.all(AppColors.elevatedOf(context)),
          dividerThickness: 0.6,
          columns: [
            DataColumn(label: Text('IMÓVEL', style: _hdrStyle(context))),
            DataColumn(label: Text('LOCAL', style: _hdrStyle(context))),
            DataColumn(label: Text('AVALIAÇÃO', style: _hdrStyle(context)), numeric: true),
            DataColumn(label: Text('LANCE', style: _hdrStyle(context)), numeric: true),
            DataColumn(label: Text('DESC.', style: _hdrStyle(context))),
            DataColumn(label: Text('ENCERRAMENTO', style: _hdrStyle(context))),
            DataColumn(label: Text('FONTE', style: _hdrStyle(context))),
          ],
          rows: imoveis.map((im) {
            return DataRow(
              onSelectChanged: (_) => onTap(im),
              cells: [
                DataCell(
                  SizedBox(
                    width: 190,
                    child: Text(
                      im.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textMainOf(context), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                DataCell(
                  Text(
                    '${im.cidade}/${im.uf}',
                    style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 11.5),
                  ),
                ),
                DataCell(
                  Text(
                    im.valorAvaliacao != null ? fmt.format(im.valorAvaliacao) : '-',
                    style: AppTheme.mono(fontSize: 11.5, color: AppColors.textDimOf(context)),
                  ),
                ),
                DataCell(
                  Text(
                    im.valorLeilao != null ? fmt.format(im.valorLeilao) : 'Consulta',
                    style: AppTheme.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.successLight : AppColors.success,
                    ),
                  ),
                ),
                DataCell(
                  im.desconto != null && im.desconto! > 0
                      ? ShadBadge.destructive(
                          child: Text('-${im.desconto!.toStringAsFixed(0)}%', style: AppTheme.mono(fontSize: 10.5)),
                        )
                      : Text('-', style: TextStyle(color: AppColors.textDimOf(context))),
                ),
                DataCell(
                  Text(
                    im.dataEncerramento ?? '-',
                    style: AppTheme.mono(fontSize: 11, color: AppColors.warning),
                  ),
                ),
                DataCell(ShadBadge.secondary(child: Text(im.fonteSlug.toUpperCase()))),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  TextStyle _hdrStyle(BuildContext context) => TextStyle(
        color: AppColors.textDimOf(context),
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      );
}
