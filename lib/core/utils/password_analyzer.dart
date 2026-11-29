import 'dart:math' as math;

class PasswordAnalysis {
  const PasswordAnalysis({
    required this.length,
    required this.classes,
    required this.entropyBits,
    required this.strength,
    required this.crackTime,
    required this.warnings,
    required this.hasLower,
    required this.hasUpper,
    required this.hasDigit,
    required this.hasSymbol,
  });

  final int length;
  final int classes;
  final double entropyBits;
  final String strength;
  final String crackTime;
  final List<String> warnings;
  final bool hasLower;
  final bool hasUpper;
  final bool hasDigit;
  final bool hasSymbol;
}

class PasswordAnalyzer {
  static const _common = {
    '123456',
    '123456789',
    '12345678',
    'password',
    'senha',
    'qwerty',
    'abc123',
    '111111',
    '123123',
    'admin',
    'letmein',
    'welcome',
    'monkey',
    'dragon',
    'iloveyou',
    '000000',
    '654321',
    '1234567890',
    'qwerty123',
    'senha123',
  };

  static const _sequences = [
    '0123456789',
    '9876543210',
    'abcdefghijklmnopqrstuvwxyz',
    'zyxwvutsrqponmlkjihgfedcba',
    'qwertyuiop',
    'poiuytrewq',
    'asdfghjkl',
    'lkjhgfdsa',
    'zxcvbnm',
    'mnbvcxz',
  ];

  static PasswordAnalysis analyze(String password) {
    final length = password.length;
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    final hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(password);
    final classes = [
      hasLower,
      hasUpper,
      hasDigit,
      hasSymbol,
    ].where((value) => value).length;

    var pool = 0;
    if (hasLower) pool += 26;
    if (hasUpper) pool += 26;
    if (hasDigit) pool += 10;
    if (hasSymbol) pool += 33;
    if (password.contains(RegExp(r'\s'))) pool += 1;

    final entropy = (length == 0 || pool == 0)
        ? 0.0
        : length * (math.log(pool) / math.ln2);

    final warnings = <String>[];
    final lower = password.toLowerCase();
    if (length < 8) {
      warnings.add('Menos de 8 caracteres.');
    } else if (length < 12) {
      warnings.add('Considere pelo menos 12 caracteres.');
    }
    if (classes < 3 && length > 0) {
      warnings.add('Pouca variedade de classes de caracteres.');
    }
    if (_common.contains(lower)) {
      warnings.add('Senha presente em listas de senhas comuns.');
    }
    if (RegExp(r'(.)\1{2,}').hasMatch(password)) {
      warnings.add('Repetições consecutivas (ex.: aaa, 111).');
    }
    if (_hasSequence(lower)) {
      warnings.add('Sequência previsível (1234, abcd, qwerty).');
    }
    if (lower.contains('wifex')) {
      warnings.add('Contém o nome do aplicativo.');
    }
    if (length >= 8 && !hasDigit && !hasSymbol) {
      warnings.add('Sem números ou símbolos.');
    }

    return PasswordAnalysis(
      length: length,
      classes: classes,
      entropyBits: entropy,
      strength: _strength(entropy, length, warnings),
      crackTime: _crackTime(entropy),
      warnings: warnings,
      hasLower: hasLower,
      hasUpper: hasUpper,
      hasDigit: hasDigit,
      hasSymbol: hasSymbol,
    );
  }

  static bool _hasSequence(String value) {
    if (value.length < 4) return false;
    for (final sequence in _sequences) {
      for (var i = 0; i + 4 <= value.length; i++) {
        final chunk = value.substring(i, i + 4);
        if (sequence.contains(chunk)) return true;
      }
    }
    return false;
  }

  static String _strength(double entropy, int length, List<String> warnings) {
    if (length == 0) return 'Vazia';
    if (warnings.any((w) => w.contains('listas de senhas comuns'))) {
      return 'Muito fraca';
    }
    if (length < 6 || entropy < 28) return 'Muito fraca';
    if (length < 8 || entropy < 36) return 'Fraca';
    if (entropy < 60) return 'Média';
    if (entropy < 80) return 'Forte';
    return 'Muito forte';
  }

  static String _crackTime(double entropy) {
    if (entropy <= 0) return '—';
    final guesses = math.pow(2, entropy).toDouble() / 2;
    final seconds = guesses / 1e10;
    if (seconds < 1) return 'instantâneo';
    if (seconds < 60) return '${seconds.toStringAsFixed(0)} segundos';
    final minutes = seconds / 60;
    if (minutes < 60) return '${minutes.toStringAsFixed(0)} minutos';
    final hours = minutes / 60;
    if (hours < 24) return '${hours.toStringAsFixed(0)} horas';
    final days = hours / 24;
    if (days < 365) return '${days.toStringAsFixed(0)} dias';
    final years = days / 365;
    if (years < 1000) return '${years.toStringAsFixed(0)} anos';
    if (years < 1e6) return '${(years / 1000).toStringAsFixed(0)} mil anos';
    if (years < 1e9) {
      return '${(years / 1e6).toStringAsFixed(0)} milhões de anos';
    }
    return 'séculos';
  }
}
