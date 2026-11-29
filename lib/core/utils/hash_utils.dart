import 'dart:convert';

import 'package:crypto/crypto.dart';

class HashEntry {
  const HashEntry({required this.algorithm, required this.digest});

  final String algorithm;
  final String digest;
}

class HashUtils {
  static List<HashEntry> digestAll(String input) {
    final bytes = utf8.encode(input);
    return [
      HashEntry(algorithm: 'MD5', digest: md5.convert(bytes).toString()),
      HashEntry(algorithm: 'SHA-1', digest: sha1.convert(bytes).toString()),
      HashEntry(algorithm: 'SHA-224', digest: sha224.convert(bytes).toString()),
      HashEntry(algorithm: 'SHA-256', digest: sha256.convert(bytes).toString()),
      HashEntry(algorithm: 'SHA-384', digest: sha384.convert(bytes).toString()),
      HashEntry(algorithm: 'SHA-512', digest: sha512.convert(bytes).toString()),
    ];
  }

  static String identify(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return 'Informe um hash para identificar.';

    if (value.startsWith(r'$2a$') ||
        value.startsWith(r'$2b$') ||
        value.startsWith(r'$2y$')) {
      return 'bcrypt · verificação exige ferramenta dedicada';
    }
    if (value.startsWith(r'$argon2')) {
      return 'Argon2 · verificação exige ferramenta dedicada';
    }
    if (value.startsWith(r'$6$')) return 'SHA-512 crypt (Unix)';
    if (value.startsWith(r'$5$')) return 'SHA-256 crypt (Unix)';
    if (value.startsWith(r'$1$')) return 'MD5 crypt (Unix)';
    if (value.startsWith('{SSHA}')) return 'SSHA (LDAP)';
    if (value.startsWith('{SHA}')) return 'SHA-1 (LDAP)';

    if (!RegExp(r'^[a-fA-F0-9]+$').hasMatch(value)) {
      return 'Formato não reconhecido como hexadecimal.';
    }

    switch (value.length) {
      case 32:
        return 'MD5 / NTLM / MD4';
      case 40:
        return 'SHA-1 / MySQL 4.1+ / RIPEMD-160';
      case 56:
        return 'SHA-224';
      case 64:
        return 'SHA-256 / SHA3-256 / BLAKE2s';
      case 96:
        return 'SHA-384';
      case 128:
        return 'SHA-512 / SHA3-512 / BLAKE2b';
      default:
        return 'Hex de ${value.length} caracteres · não mapeado';
    }
  }
}
