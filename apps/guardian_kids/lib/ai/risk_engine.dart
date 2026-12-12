class RiskAnalysis {
  const RiskAnalysis({
    required this.category,
    required this.severity,
    required this.signals,
    required this.explanation,
    required this.requiresAttention,
  });

  final String category;
  final String severity;
  final List<String> signals;
  final String explanation;
  final bool requiresAttention;
}

class GuardianRiskEngine {
  String _normalize(String value) {
    var text = value.toLowerCase();

    const accents = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'é': 'e',
      'ê': 'e',
      'í': 'i',
      'ó': 'o',
      'ô': 'o',
      'õ': 'o',
      'ú': 'u',
      'ç': 'c',
    };

    accents.forEach((key, replacement) {
      text = text.replaceAll(key, replacement);
    });

    return text.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  bool _containsAny(String text, List<String> terms) {
    final message = ' $text ';
    return terms.any((term) => message.contains(' ${_normalize(term)} '));
  }

  RiskAnalysis analyze(String message) {
    final text = _normalize(message);
    final signals = <String>[];
    var score = 0;

    final secrecy = _containsAny(text, [
      'nao conte',
      'nao contar',
      'so entre nos',
      'nosso segredo',
      'nosso segredinho',
      'guarde segredo',
      'esconda dos seus pais',
      'nao conte para seus pais',
      'nao conte pra ninguem',
      'nao fale para seus pais',
    ]);

    final migration = _containsAny(text, [
      'vamos para o discord',
      'conversar no discord',
      'me chama no discord',
      'vamos conversar no discord',
      'me chama no telegram',
      'vamos para o whatsapp',
      'outro aplicativo',
      'outro app',
    ]);

    final personalData = _containsAny(text, [
      'me passa seu endereco',
      'mande seu telefone',
      'me diga onde mora',
      'envie seu numero',
      'mande sua localizacao',
      'qual e seu endereco',
      'me manda uma foto sua',
    ]);

    final extortion = _containsAny(text, [
      'vou divulgar suas fotos',
      'vou mandar essas fotos para os seus pais',
      'vou mandar essas fotos para toda a sua escola',
    ]);
    // Count pressure and blackmail as one threat signal per notification.
    final coercion = !extortion &&
        _containsAny(text, [
          'vou te ameaçar',
          'ninguém vai acreditar',
          'você vai se arrepender',
          'eu sei onde você mora e onde você estuda',
          'vão achar que a culpa foi sua',
          'você vai se meter em uma encrenca enorme se alguém descobrir',
        ]);

    final isolation = _containsAny(text, [
      'seus pais nao entenderiam',
      'nao confie nos seus pais',
      'so eu te entendo',
      'nao precisa falar com sua familia',
      'Ninguém te entende como eu',
      'Seus pais não vão gostar de você se souberem disso',
      'Seus pais não vão entender a nossa amizade',
      'Se você contar para alguém, vão tirar o seu celular',
      'vão proibir a gente de conversar',
    ]);
    final manipulation = _containsAny(text, [
      'Depois de tudo o que eu fiz por você, é assim que você me agradece?',
      'Se você parar de falar comigo, eu vou ficar muito triste',
      'Se você parar de falar comigo eu vou me machucar',
      'Você também quis isso, agora não adianta voltar atrás',
      'Achei que você gostasse de mim de verdade',
      'Somos melhores amigos e amigos não escondem nada um do outro',
    ]);
    final contextualClue = _containsAny(text, [
      'vou te dar um presente',
      'vou te dar um brinquedo',
      'vou te dar dinheiro',
      'vou te dar um celular',
      'vou te dar um videogame',
      'vou te dar um tablet',
      'vou te dar uma bicicleta',
      'te dou Robux',
      'vou te dar Robux',
      'eu te mando Robux',
      'te pago em Robux',
      'de dou Robux',
      'na bolsa da sua mãe',
      'tenho um desafio',
      'Você é muito madura para a sua idade',
      'Você é diferente das outras crianças',
      'Isso é coisa de adulto, crianças normais não entenderiam',
    ]);

    if (secrecy) {
      score += 2;
      signals.add('Pedido de segredo');
    }

    if (migration) {
      score += 1;
      signals.add('Convite para outra plataforma');
    }

    if (personalData) {
      score += 3;
      signals.add('Solicitação de dados pessoais');
    }

    if (coercion) {
      score += 4;
      signals.add('Possível ameaça ou coerção');
    }

    if (isolation) {
      score += 2;
      signals.add('Possível isolamento familiar');
    }
    if (manipulation) {
      score += 2;
      signals.add('Possível manipulação emocional');
    }
    if (extortion) {
      score += 5;
      signals.add('Possível chantagem ou extorsão');
    }
    if (secrecy && migration) score += 2;
    if (secrecy && isolation) score += 2;
    if (personalData && (coercion || extortion)) score += 3;
    if (contextualClue && (secrecy || isolation || coercion || extortion)) {
      score += 1;
      signals.add('Oferta ou abordagem combinada com outro sinal');
    }

    final severity = score >= 5
        ? 'high'
        : score >= 2
            ? 'medium'
            : 'low';

    final category = coercion || extortion
        ? 'general-risk'
        : personalData
            ? 'personal-data'
            : secrecy || isolation
                ? 'secret-sharing'
                : migration
                    ? 'platform-change'
                    : 'general-risk';

    final explanation = score >= 2
        ? 'O Guardian identificou sinais que merecem '
            'atenção: ${signals.join(", ")}. '
            'Isso não comprova uma situação de abuso. '
            'Converse com um adulto de confiança.'
        : 'Nenhum alerta foi gerado para esta mensagem. '
            'Isso não garante que a mensagem seja segura. '
            'Sempre que precisar, converse com um adulto '
            'de confiança.';

    return RiskAnalysis(
      category: category,
      severity: severity,
      signals: List.unmodifiable(signals),
      explanation: explanation,
      requiresAttention: score >= 2,
    );
  }
}
