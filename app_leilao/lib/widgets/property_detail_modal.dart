import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_theme.dart';
import '../constants/colors.dart';
import '../database/db_helper.dart';
import '../models/imovel.dart';
import '../services/scraper_service.dart';
import 'alert_config_modal.dart';
import 'shad_components.dart';

class PropertyDetailModal extends StatefulWidget {
  final Imovel imovel;

  const PropertyDetailModal({super.key, required this.imovel});

  @override
  State<PropertyDetailModal> createState() => _PropertyDetailModalState();
}

class _PropertyDetailModalState extends State<PropertyDetailModal> {
  late Imovel _imovel;
  bool isFavorito = false;
  bool hasAlert = false;
  bool enriching = false;

  @override
  void initState() {
    super.initState();
    _imovel = widget.imovel;
    _loadStatus();
    _enrichDetailsLive();
  }

  Future<void> _loadStatus() async {
    final fav = await DBHelper.instance.isFavorito(_imovel.hashImovel);
    final alert = await DBHelper.instance.getAlertaByHash(_imovel.hashImovel);
    if (!mounted) return;
    setState(() {
      isFavorito = fav;
      hasAlert = (alert != null && alert.ativo);
    });
  }

  /// Busca ficha técnica completa ao vivo (paridade com ?action=detalhes no PHP)
  Future<void> _enrichDetailsLive() async {
    final needsEnrich = (_imovel.descricao == null || _imovel.descricao!.isEmpty) ||
        (_imovel.edital == null || _imovel.edital!.isEmpty) ||
        (_imovel.linkMatricula == null || _imovel.linkMatricula!.isEmpty);
    if (!needsEnrich || _imovel.linkOriginal.isEmpty) return;

    setState(() => enriching = true);
    try {
      final details = await ScraperService.fetchDetalhes(_imovel);
      if (details.isNotEmpty && mounted) {
        final updated = _imovel.copyWith(
          dataInclusao: details['data_inclusao'] ?? _imovel.dataInclusao,
          dataEncerramento: details['data_encerramento'] ?? _imovel.dataEncerramento,
          edital: details['edital'] ?? _imovel.edital,
          linkMatricula: details['link_matricula'] ?? _imovel.linkMatricula,
          numeroMatricula: details['numero_matricula'] ?? _imovel.numeroMatricula,
          linkLeiloeiro: details['link_leiloeiro'] ?? _imovel.linkLeiloeiro,
          nomeLeiloeiro: details['nome_leiloeiro'] ?? _imovel.nomeLeiloeiro,
          descricao: details['descricao'] ?? _imovel.descricao,
        );
        await DBHelper.instance.upsertImovel(updated);
        if (mounted) setState(() => _imovel = updated);
      }
    } catch (_) {}
    if (mounted) setState(() => enriching = false);
  }

  Future<void> _toggleFavorite() async {
    final res = await DBHelper.instance.toggleFavorito(_imovel.hashImovel);
    if (!mounted) return;
    setState(() => isFavorito = res);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res ? 'Adicionado aos Favoritos!' : 'Removido dos Favoritos.')),
    );
  }

  void _openAlertConfig() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AlertConfigModal(imovel: _imovel),
    ).then((_) => _loadStatus());
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$', decimalDigits: 0);
    final isDark = AppColors.isDark(context);
    final econ = _imovel.economia;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      decoration: BoxDecoration(
        color: AppColors.canvasOf(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: AppColors.borderSubtleOf(context), borderRadius: BorderRadius.circular(2)),
              ),
            ),

            // Imagem + Badges
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _imovel.imagem.isNotEmpty
                      ? Image.network(
                          _imovel.imagem,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _imgPlaceholder(context),
                        )
                      : _imgPlaceholder(context),
                ),
                if (_imovel.desconto != null && _imovel.desconto! > 0)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: AppColors.discount, borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        '-${_imovel.desconto!.toStringAsFixed(0)}% OFF',
                        style: AppTheme.mono(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.75), borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      _imovel.fonteSlug.toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ShadBadge(child: Text(_imovel.tipo)),
                ShadBadge.secondary(child: Text(_imovel.modalidade)),
                if (enriching)
                  const ShadBadge.warning(child: Text('Atualizando ficha ao vivo...')),
              ],
            ),

            const SizedBox(height: 10),
            Text(
              _imovel.titulo,
              style: TextStyle(color: AppColors.textMainOf(context), fontSize: 18, fontWeight: FontWeight.w800, height: 1.25),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 15, color: AppColors.textMutedOf(context)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _imovel.endereco.isNotEmpty ? _imovel.endereco : '${_imovel.cidade} - ${_imovel.uf}',
                    style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 13),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),
            // Bloco Financeiro
            ShadCard(
              content: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('VALOR DE LANCE / VENDA', style: TextStyle(color: AppColors.textDimOf(context), fontSize: 10, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            _imovel.valorLeilao != null ? fmt.format(_imovel.valorLeilao) : 'Sob Consulta',
                            style: AppTheme.mono(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppColors.successLight : AppColors.success,
                            ),
                          ),
                        ],
                      ),
                      if (_imovel.valorAvaliacao != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('AVALIAÇÃO', style: TextStyle(color: AppColors.textDimOf(context), fontSize: 10, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              fmt.format(_imovel.valorAvaliacao),
                              style: AppTheme.mono(
                                fontSize: 14,
                                color: AppColors.textDimOf(context),
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  if (econ != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.discount.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.discount.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.savings_outlined, size: 15, color: AppColors.discount),
                          const SizedBox(width: 6),
                          Text(
                            'Economia Real: ${fmt.format(econ)}',
                            style: AppTheme.mono(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppColors.discountLight : AppColors.discount,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),
            // Datas & Leiloeiro & Matrícula
            ShadCard(
              content: Column(
                children: [
                  _infoRow(context, 'Encerramento', _imovel.dataEncerramento ?? 'Não informado', Icons.event_available, highlight: true),
                  _infoRow(context, 'Data de Inclusão', _imovel.dataInclusao ?? '-', Icons.calendar_today_outlined),
                  _infoRow(context, 'Leiloeiro / Banco', _imovel.nomeLeiloeiro ?? _imovel.fonteSlug.toUpperCase(), Icons.gavel_outlined),
                  if (_imovel.numeroMatricula != null && _imovel.numeroMatricula!.isNotEmpty)
                    _infoRow(context, 'Nº Matrícula / ID', _imovel.numeroMatricula!, Icons.badge_outlined),
                ],
              ),
            ),

            if (_imovel.descricao != null && _imovel.descricao!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              ShadCard(
                header: Text('Descrição Completa', style: TextStyle(color: AppColors.textMainOf(context), fontSize: 13.5, fontWeight: FontWeight.w700)),
                content: Text(
                  _imovel.descricao!,
                  style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 12.5, height: 1.45),
                ),
              ),
            ],

            const SizedBox(height: 14),
            // Documentos (Edital & Matrícula)
            if ((_imovel.edital != null && _imovel.edital!.isNotEmpty) ||
                (_imovel.linkMatricula != null && _imovel.linkMatricula!.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    if (_imovel.edital != null && _imovel.edital!.isNotEmpty)
                      Expanded(
                        child: ShadButton.outline(
                          onPressed: () => _openUrl(_imovel.edital!),
                          icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                          child: const Text('Edital'),
                        ),
                      ),
                    if (_imovel.edital != null &&
                        _imovel.edital!.isNotEmpty &&
                        _imovel.linkMatricula != null &&
                        _imovel.linkMatricula!.isNotEmpty)
                      const SizedBox(width: 8),
                    if (_imovel.linkMatricula != null && _imovel.linkMatricula!.isNotEmpty)
                      Expanded(
                        child: ShadButton.outline(
                          onPressed: () => _openUrl(_imovel.linkMatricula!),
                          icon: const Icon(Icons.description_outlined, size: 16),
                          child: const Text('Matrícula'),
                        ),
                      ),
                  ],
                ),
              ),

            // Ações rápidas (Favorito, Alerta, Copiar)
            Row(
              children: [
                Expanded(
                  child: ShadButton.outline(
                    onPressed: _toggleFavorite,
                    icon: Icon(isFavorito ? Icons.favorite : Icons.favorite_border, size: 16, color: isFavorito ? AppColors.discount : null),
                    child: Text(isFavorito ? 'Favoritado' : 'Favoritar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ShadButton.outline(
                    onPressed: _openAlertConfig,
                    icon: Icon(hasAlert ? Icons.notifications_active : Icons.notifications_none, size: 16, color: hasAlert ? AppColors.warning : null),
                    child: Text(hasAlert ? 'Alerta Ativo' : 'Me Avise'),
                  ),
                ),
                const SizedBox(width: 8),
                ShadButton.outline(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _imovel.linkOriginal));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copiado!')));
                  },
                  icon: const Icon(Icons.copy, size: 16),
                  child: const Text('Link'),
                ),
              ],
            ),

            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ShadButton(
                height: 46,
                onPressed: () => _openUrl(_imovel.linkOriginal),
                icon: const Icon(Icons.open_in_new, size: 18),
                child: const Text('Abrir Imóvel no Portal Oficial', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, String label, String value, IconData icon, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 15, color: highlight ? AppColors.warning : AppColors.textDimOf(context)),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: AppColors.textMutedOf(context), fontSize: 12.5)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTheme.mono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: highlight ? AppColors.warning : AppColors.textMainOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imgPlaceholder(BuildContext context) => Container(
        height: 200,
        width: double.infinity,
        color: AppColors.elevatedOf(context),
        child: Center(child: Icon(Icons.home_work_outlined, size: 48, color: AppColors.textDimOf(context))),
      );
}
