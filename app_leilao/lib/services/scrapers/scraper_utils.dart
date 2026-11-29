class ScraperUtils {
  static double? parseMoney(String? str) {
    if (str == null || str.trim().isEmpty) return null;
    final m = RegExp(r'(?:R\$\s*)?([\d.,]+)').firstMatch(str);
    if (m == null) return null;
    final raw = m.group(1)!;
    final normalized = raw.contains(',')
        ? raw.replaceAll('.', '').replaceAll(',', '.')
        : raw;
    final val = double.tryParse(normalized);
    return (val != null && val > 0) ? val : null;
  }

  static String detectTipo(String texto) {
    final t = texto.toLowerCase();
    if (t.contains('apartamento') || t.contains('apto')) return 'Apartamento';
    if (t.contains('casa') || t.contains('sobrado') || t.contains('residencial')) return 'Casa';
    if (t.contains('terreno') || t.contains('lote') || t.contains('gleba')) return 'Terreno';
    if (t.contains('rural') || t.contains('fazenda') || t.contains('chácara') || t.contains('chacara') || t.contains('sítio') || t.contains('sitio')) {
      return 'Rural';
    }
    if (t.contains('galpão') || t.contains('galpao') || t.contains('barracão')) return 'Galpão';
    if (t.contains('comercial') || t.contains('sala') || t.contains('loja') || t.contains('prédio') || t.contains('predio')) {
      return 'Comercial';
    }
    if (t.contains('garagem') || t.contains('vaga')) return 'Garagem';
    return 'Imóvel';
  }

  static String detectModalidade(String texto) {
    final t = texto.toLowerCase();
    if (t.contains('venda online') || t.contains('venda direta')) return 'Venda Direta';
    if (t.contains('extrajudicial')) return 'Extrajudicial';
    if (t.contains('judicial')) return 'Judicial';
    if (t.contains('sfi')) return 'Leilão SFI';
    if (t.contains('licitação') || t.contains('licitacao')) return 'Licitação';
    return 'Leilão';
  }

  static String normalizeText(String text) {
    const withDia = 'áàãâäéèêëíìîïóòõôöúùûüçñÁÀÃÂÄÉÈÊËÍÌÎÏÓÒÕÔÖÚÙÛÜÇÑ';
    const withoutDia = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
    var res = text.trim();
    for (int i = 0; i < withDia.length; i++) {
      res = res.replaceAll(withDia[i], withoutDia[i]);
    }
    return res.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool hasAccents(String text) {
    return RegExp(r'[áàãâäéèêëíìîïóòõôöúùûüçñÁÀÃÂÄÉÈÊËÍÌÎÏÓÒÕÔÖÚÙÛÜÇÑ]').hasMatch(text);
  }

  static String slugify(String text) {
    var res = normalizeText(text);
    res = res.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return res.replaceAll(RegExp(r'^-+|-+$'), '');
  }

  static String titleCase(String text) {
    if (text.trim().isEmpty) return '';
    return text
        .trim()
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  static String todayFormatted() {
    final now = DateTime.now();
    return '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
  }
}
