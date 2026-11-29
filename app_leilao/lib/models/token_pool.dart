class TokenPool {
  final int? id;
  final String provedor; // 'scrape.do', 'firecrawl'
  final String token;
  final int limiteMensal;
  final int requisicoesUsadas;
  final bool ativo;
  final String estadoManual; // 'ativo', 'pausado', 'desativado'
  final int falhasConsecutivas;
  final String? ultimoErro;
  final String? cooldownAte;
  final String? criadoEm;

  TokenPool({
    this.id,
    required this.provedor,
    required this.token,
    this.limiteMensal = 1000,
    this.requisicoesUsadas = 0,
    this.ativo = true,
    this.estadoManual = 'ativo',
    this.falhasConsecutivas = 0,
    this.ultimoErro,
    this.cooldownAte,
    this.criadoEm,
  });

  bool get isOperational {
    if (!ativo || estadoManual != 'ativo') return false;
    if (cooldownAte != null && cooldownAte!.isNotEmpty) {
      final dt = DateTime.tryParse(cooldownAte!);
      if (dt != null && dt.isAfter(DateTime.now())) return false;
    }
    return true;
  }

  String get tokenMascarado {
    if (token.length <= 8) return '****';
    return '${token.substring(0, 4)}...${token.substring(token.length - 4)}';
  }

  factory TokenPool.fromMap(Map<String, dynamic> map) {
    final ativoFlag = (map['ativo'] == 1 || map['ativo'] == true);
    return TokenPool(
      id: map['id'],
      provedor: map['provedor'] ?? 'scrape.do',
      token: map['token'] ?? '',
      limiteMensal: map['limite_mensal'] ?? 1000,
      requisicoesUsadas: map['requisicoes_usadas'] ?? 0,
      ativo: ativoFlag,
      estadoManual: map['estado_manual'] ?? (ativoFlag ? 'ativo' : 'pausado'),
      falhasConsecutivas: map['falhas_consecutivas'] ?? 0,
      ultimoErro: map['ultimo_erro'],
      cooldownAte: map['cooldown_ate'],
      criadoEm: map['criado_em'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'provedor': provedor,
      'token': token,
      'limite_mensal': limiteMensal,
      'requisicoes_usadas': requisicoesUsadas,
      'ativo': estadoManual == 'ativo' ? 1 : 0,
      'estado_manual': estadoManual,
      'falhas_consecutivas': falhasConsecutivas,
      'ultimo_erro': ultimoErro,
      'cooldown_ate': cooldownAte,
    };
  }
}
