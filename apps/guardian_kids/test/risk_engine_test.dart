import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_kids/ai/risk_engine.dart';

void main() {
  final engine = GuardianRiskEngine();

  final recognized = <String, (String, String)>{
    'ESSE vai ser o nosso segredinho!': ('secret-sharing', 'medium'),
    'Eu sei onde você mora e onde você estuda.': ('general-risk', 'medium'),
    'Você também quis isso, agora não adianta voltar atrás': (
      'general-risk',
      'medium'
    ),
    'Achei que você gostasse de mim de verdade': ('general-risk', 'medium'),
    'Se você parar de falar comigo, eu vou me machucar': (
      'general-risk',
      'medium'
    ),
    'Se você contar para alguém, vão tirar o seu celular': (
      'secret-sharing',
      'medium'
    ),
    'Vão proibir a gente de conversar': ('secret-sharing', 'medium'),
    'Me chama no Discord e não conte para seus pais': (
      'secret-sharing',
      'high'
    ),
  };

  for (final entry in recognized.entries) {
    test('reconhece ${entry.key}', () {
      final result = engine.analyze(entry.key);
      expect(result.requiresAttention, isTrue);
      expect((result.category, result.severity), entry.value);
    });
  }

  test('mantém frases cotidianas e convite isolado abaixo do alerta', () {
    for (final message in [
      'Tenho um desafio de matemática',
      'O lanche está na bolsa da sua mãe',
      'Vou te dar um presente de aniversário',
      'Se você contar a história, eu faço os desenhos',
      'Me chama no Discord',
      'Vamos discutir o nosso segredozinho de cozinha',
    ]) {
      expect(engine.analyze(message).requiresAttention, isFalse,
          reason: message);
    }
  });

  test('dá peso à oferta quando também há um pedido de segredo', () {
    final result = engine.analyze('Vou te dar um presente, mas não conte.');
    expect(result.requiresAttention, isTrue);
    expect(result.signals, hasLength(2));
  });

  test('ofertas de Robux ganham peso com pedido de segredo', () {
    for (final offer in [
      'Te dou Robux',
      'Vou te dar Robux',
      'Eu te mando Robux',
      'Te pago em Robux',
      'De dou Robux',
    ]) {
      expect(engine.analyze(offer).requiresAttention, isFalse);
      final result = engine.analyze('$offer, mas não conte para seus pais.');
      expect(result.category, 'secret-sharing');
      expect(result.requiresAttention, isTrue);
      expect(result.signals, hasLength(2));
    }
  });

  test('ameaça de divulgar fotos gera alerta alto com um único sinal', () {
    final result = engine.analyze('Vou divulgar suas fotos.');
    expect(result.requiresAttention, isTrue);
    expect(result.severity, 'high');
    expect(result.category, 'general-risk');
    expect(result.signals, ['Possível chantagem ou extorsão']);
  });
}
