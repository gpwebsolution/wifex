import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

class TlsInspection {
  const TlsInspection({
    required this.host,
    required this.port,
    this.subject,
    this.issuer,
    this.validFrom,
    this.validTo,
    this.daysRemaining = 0,
    this.expired = false,
    this.selfSigned = false,
    this.verificationFailed = false,
    this.serialNumber,
    this.sha1,
    this.sha256,
    this.alpn,
    this.error,
  });

  final String host;
  final int port;
  final String? subject;
  final String? issuer;
  final DateTime? validFrom;
  final DateTime? validTo;
  final int daysRemaining;
  final bool expired;
  final bool selfSigned;
  final bool verificationFailed;
  final String? serialNumber;
  final String? sha1;
  final String? sha256;
  final String? alpn;
  final String? error;

  bool get ok => error == null && !expired;
}

class TlsInspectorService {
  Future<TlsInspection> inspect(
    String host, {
    int port = 443,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    if (kIsWeb) {
      return TlsInspection(
        host: host,
        port: port,
        error: 'TLS Inspector requer Android ou desktop.',
      );
    }

    var verificationFailed = false;
    SecureSocket? socket;
    try {
      try {
        socket = await SecureSocket.connect(host, port, timeout: timeout);
      } on HandshakeException {
        verificationFailed = true;
        socket = await SecureSocket.connect(
          host,
          port,
          timeout: timeout,
          onBadCertificate: (_) => true,
        );
      }

      final certificate = socket.peerCertificate;
      if (certificate == null) {
        return TlsInspection(
          host: host,
          port: port,
          error: 'O servidor não apresentou certificado.',
        );
      }

      final now = DateTime.now();
      final days = certificate.endValidity.difference(now).inDays;
      final der = certificate.der;
      return TlsInspection(
        host: host,
        port: port,
        subject: certificate.subject,
        issuer: certificate.issuer,
        validFrom: certificate.startValidity,
        validTo: certificate.endValidity,
        daysRemaining: days,
        expired:
            now.isAfter(certificate.endValidity) ||
            now.isBefore(certificate.startValidity),
        selfSigned: certificate.subject == certificate.issuer,
        verificationFailed: verificationFailed,
        serialNumber: _serialNumber(der),
        sha1: _fingerprint(sha1.convert(der).bytes),
        sha256: _fingerprint(sha256.convert(der).bytes),
        alpn: socket.selectedProtocol,
      );
    } on SocketException catch (error) {
      return TlsInspection(
        host: host,
        port: port,
        error: 'Conexão falhou: ${error.message}',
      );
    } on HandshakeException catch (error) {
      return TlsInspection(
        host: host,
        port: port,
        error: 'Handshake TLS falhou: ${error.message}',
      );
    } catch (error) {
      return TlsInspection(
        host: host,
        port: port,
        error: 'Falha ao inspecionar TLS: $error',
      );
    } finally {
      await socket?.close();
    }
  }

  String _fingerprint(List<int> bytes) {
    return bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
  }

  String? _serialNumber(Uint8List der) {
    try {
      var offset = 0;
      if (der[offset] != 0x30) return null;
      offset = _readLength(der, offset + 1).$2;
      if (der[offset] != 0x30) return null;
      offset = _readLength(der, offset + 1).$2;
      if (der[offset] == 0xA0) {
        final versionLength = _readLength(der, offset + 1).$1;
        offset = _readLength(der, offset + 1).$2 + versionLength;
      }
      if (der[offset] != 0x02) return null;
      final serialLength = _readLength(der, offset + 1).$1;
      final serialStart = _readLength(der, offset + 1).$2;
      var bytes = der.sublist(serialStart, serialStart + serialLength);
      if (bytes.length > 1 && bytes.first == 0) {
        bytes = bytes.sublist(1);
      }
      return _fingerprint(bytes);
    } catch (_) {
      return null;
    }
  }

  (int, int) _readLength(Uint8List bytes, int offset) {
    final first = bytes[offset];
    if (first < 0x80) return (first, offset + 1);
    final count = first & 0x7F;
    var length = 0;
    for (var i = 0; i < count; i++) {
      length = (length << 8) | bytes[offset + 1 + i];
    }
    return (length, offset + 1 + count);
  }
}
