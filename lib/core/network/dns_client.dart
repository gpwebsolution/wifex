import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../constants/app_constants.dart';
import '../errors/app_exception.dart';
import '../utils/validators.dart';

enum DnsRecordType {
  a(1, 'A'),
  ns(2, 'NS'),
  cname(5, 'CNAME'),
  ptr(12, 'PTR'),
  mx(15, 'MX'),
  txt(16, 'TXT'),
  aaaa(28, 'AAAA');

  const DnsRecordType(this.code, this.label);

  final int code;
  final String label;
}

class DnsRecord {
  const DnsRecord({
    required this.name,
    required this.type,
    required this.ttl,
    required this.value,
  });

  final String name;
  final DnsRecordType type;
  final int ttl;
  final String value;
}

class DnsLookupResult {
  const DnsLookupResult({
    required this.query,
    required this.type,
    required this.server,
    required this.records,
    required this.durationMs,
    this.fromSystem = false,
  });

  final String query;
  final DnsRecordType type;
  final String server;
  final List<DnsRecord> records;
  final int durationMs;
  final bool fromSystem;
}

class DnsResponse {
  const DnsResponse({
    required this.id,
    required this.rcode,
    required this.records,
    required this.answerCount,
    this.authoritative = false,
    this.truncated = false,
  });

  final int id;
  final int rcode;
  final List<DnsRecord> records;
  final int answerCount;
  final bool authoritative;
  final bool truncated;
}

class DnsCodec {
  static Uint8List encodeQuery({
    required String name,
    required DnsRecordType type,
    required int id,
  }) {
    final builder = BytesBuilder();
    builder.add([(id >> 8) & 0xFF, id & 0xFF, 0x01, 0x00]);
    builder.add([0, 1, 0, 0, 0, 0, 0, 0]);

    final labels = name.split('.').where((e) => e.isNotEmpty);
    var totalLength = 0;
    for (final label in labels) {
      final encoded = ascii.encode(label);
      if (encoded.length > 63) {
        throw const ValidationException('Rótulo DNS maior que 63 caracteres.');
      }
      totalLength += encoded.length + 1;
      builder.addByte(encoded.length);
      builder.add(encoded);
    }
    if (totalLength + 1 > 255) {
      throw const ValidationException('Nome DNS maior que 255 bytes.');
    }
    builder.addByte(0);
    builder.add([(type.code >> 8) & 0xFF, type.code & 0xFF, 0, 1]);
    return builder.toBytes();
  }

  static DnsResponse decodeResponse(Uint8List data) {
    if (data.length < 12) {
      throw const FormatException('Resposta DNS truncada.');
    }
    final id = (data[0] << 8) | data[1];
    final flags = (data[2] << 8) | data[3];
    final qdCount = (data[4] << 8) | data[5];
    final anCount = (data[6] << 8) | data[7];
    final rcode = flags & 0x0F;
    final truncated = (flags & 0x0200) != 0;
    final authoritative = (flags & 0x0400) != 0;

    var offset = 12;
    for (var i = 0; i < qdCount; i++) {
      final question = _readName(data, offset);
      offset = question.nextOffset;
      if (offset + 4 > data.length) {
        throw const FormatException('Pergunta DNS truncada.');
      }
      offset += 4;
    }

    final records = <DnsRecord>[];
    for (var i = 0; i < anCount; i++) {
      final nameResult = _readName(data, offset);
      offset = nameResult.nextOffset;
      if (offset + 10 > data.length) {
        throw const FormatException('Registro DNS truncado.');
      }
      final typeCode = (data[offset] << 8) | data[offset + 1];
      final ttl =
          (data[offset + 4] << 24) |
          (data[offset + 5] << 16) |
          (data[offset + 6] << 8) |
          data[offset + 7];
      final rdLength = (data[offset + 8] << 8) | data[offset + 9];
      final rdataStart = offset + 10;
      final rdataEnd = rdataStart + rdLength;
      if (rdataEnd > data.length) {
        throw const FormatException('RDATA DNS truncado.');
      }

      final type = DnsRecordType.values
          .where((e) => e.code == typeCode)
          .cast<DnsRecordType?>()
          .firstWhere((e) => true, orElse: () => null);
      if (type != null) {
        final value = _parseRdata(data, type, rdataStart, rdLength);
        if (value != null) {
          records.add(
            DnsRecord(
              name: nameResult.name,
              type: type,
              ttl: ttl,
              value: value,
            ),
          );
        }
      }
      offset = rdataEnd;
    }

    return DnsResponse(
      id: id,
      rcode: rcode,
      records: records,
      answerCount: anCount,
      authoritative: authoritative,
      truncated: truncated,
    );
  }

  static String? _parseRdata(
    Uint8List data,
    DnsRecordType type,
    int start,
    int length,
  ) {
    switch (type) {
      case DnsRecordType.a:
        if (length != 4) return null;
        return '${data[start]}.${data[start + 1]}.'
            '${data[start + 2]}.${data[start + 3]}';
      case DnsRecordType.aaaa:
        if (length != 16) return null;
        final groups = <String>[];
        for (var i = 0; i < 16; i += 2) {
          groups.add(
            ((data[start + i] << 8) | data[start + i + 1])
                .toRadixString(16)
                .padLeft(4, '0'),
          );
        }
        return groups.join(':');
      case DnsRecordType.cname:
      case DnsRecordType.ns:
      case DnsRecordType.ptr:
        return _readName(data, start).name;
      case DnsRecordType.mx:
        if (length < 3) return null;
        final preference = (data[start] << 8) | data[start + 1];
        final exchange = _readName(data, start + 2).name;
        return '$preference $exchange';
      case DnsRecordType.txt:
        final values = <String>[];
        var cursor = start;
        final end = start + length;
        while (cursor < end) {
          final textLength = data[cursor];
          cursor++;
          if (cursor + textLength > end) break;
          values.add(
            utf8.decode(
              data.sublist(cursor, cursor + textLength),
              allowMalformed: true,
            ),
          );
          cursor += textLength;
        }
        return values.join(' ');
    }
  }

  static _NameResult _readName(Uint8List data, int offset) {
    final labels = <String>[];
    var cursor = offset;
    var nextOffset = offset;
    var jumped = false;
    var jumps = 0;

    while (true) {
      if (cursor >= data.length) {
        throw const FormatException('Nome DNS truncado.');
      }
      final length = data[cursor];
      if (length == 0) {
        cursor++;
        if (!jumped) nextOffset = cursor;
        break;
      }
      if ((length & 0xC0) == 0xC0) {
        if (cursor + 1 >= data.length) {
          throw const FormatException('Ponteiro DNS inválido.');
        }
        final pointer = ((length & 0x3F) << 8) | data[cursor + 1];
        if (!jumped) nextOffset = cursor + 2;
        jumped = true;
        jumps++;
        if (jumps > 32 || pointer >= data.length) {
          throw const FormatException('Loop de compressão DNS.');
        }
        cursor = pointer;
        continue;
      }
      if ((length & 0xC0) != 0) {
        throw const FormatException('Rótulo DNS inválido.');
      }
      cursor++;
      if (cursor + length > data.length) {
        throw const FormatException('Rótulo DNS truncado.');
      }
      labels.add(
        utf8.decode(
          data.sublist(cursor, cursor + length),
          allowMalformed: true,
        ),
      );
      cursor += length;
      if (!jumped) nextOffset = cursor;
    }
    return _NameResult(labels.join('.'), nextOffset);
  }
}

class _NameResult {
  const _NameResult(this.name, this.nextOffset);

  final String name;
  final int nextOffset;
}

class DnsClient {
  DnsClient({List<String>? resolvers})
    : resolvers = resolvers ?? AppConstants.defaultDnsResolvers;

  final List<String> resolvers;
  final Random _random = Random.secure();

  Future<DnsLookupResult> lookup(
    String name,
    DnsRecordType type, {
    String? server,
    Duration timeout = const Duration(seconds: 4),
    bool allowSystemFallback = true,
  }) async {
    final query = name.trim().replaceAll(RegExp(r'\.$'), '');
    if (!Validators.isValidHostname(query)) {
      throw const ValidationException('Nome de domínio inválido.');
    }
    final stopwatch = Stopwatch()..start();
    final candidates = server != null && server.trim().isNotEmpty
        ? [server.trim()]
        : resolvers;

    Object? lastError;
    for (final candidate in candidates) {
      try {
        final response = await _queryUdp(query, type, candidate, timeout);
        if (response.rcode == 3) {
          throw DnsException(
            'Domínio não encontrado (NXDOMAIN).',
            server: candidate,
          );
        }
        if (response.rcode != 0) {
          throw DnsException(
            'Servidor DNS retornou código ${response.rcode}.',
            server: candidate,
          );
        }
        if (response.records.isEmpty) {
          throw DnsException(
            'Nenhum registro ${type.label} encontrado.',
            server: candidate,
          );
        }
        return DnsLookupResult(
          query: query,
          type: type,
          server: candidate,
          records: response.records,
          durationMs: stopwatch.elapsedMilliseconds,
        );
      } catch (error) {
        lastError = error;
      }
    }

    if (allowSystemFallback &&
        (type == DnsRecordType.a || type == DnsRecordType.aaaa)) {
      try {
        final addresses = await InternetAddress.lookup(query).timeout(timeout);
        final filtered = addresses
            .where((address) {
              return type == DnsRecordType.a
                  ? address.type == InternetAddressType.IPv4
                  : address.type == InternetAddressType.IPv6;
            })
            .toList(growable: false);
        if (filtered.isNotEmpty) {
          return DnsLookupResult(
            query: query,
            type: type,
            server: 'sistema (fallback)',
            records: filtered
                .map(
                  (e) => DnsRecord(
                    name: query,
                    type: type,
                    ttl: 0,
                    value: e.address,
                  ),
                )
                .toList(growable: false),
            durationMs: stopwatch.elapsedMilliseconds,
            fromSystem: true,
          );
        }
      } catch (error) {
        lastError = error;
      }
    }

    throw DnsException(
      'Falha na consulta DNS. Verifique a rede ou tente outro resolvedor.',
      server: lastError?.toString(),
    );
  }

  Future<DnsResponse> _queryUdp(
    String name,
    DnsRecordType type,
    String server,
    Duration timeout,
  ) async {
    final address = InternetAddress.tryParse(server);
    if (address == null) {
      throw ValidationException('Resolvedor inválido: $server');
    }
    final bindAddress = address.type == InternetAddressType.IPv6
        ? InternetAddress.anyIPv6
        : InternetAddress.anyIPv4;
    final socket = await RawDatagramSocket.bind(bindAddress, 0);
    final id = _random.nextInt(65536);
    final packet = DnsCodec.encodeQuery(name: name, type: type, id: id);
    final completer = Completer<Uint8List>();

    late StreamSubscription<RawSocketEvent> subscription;
    subscription = socket.listen(
      (event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;
        if (datagram.data.length >= 12) {
          final responseId = (datagram.data[0] << 8) | datagram.data[1];
          if (responseId == id && !completer.isCompleted) {
            completer.complete(datagram.data);
          }
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!completer.isCompleted) completer.completeError(error);
      },
    );

    try {
      socket.send(packet, address, 53);
      final data = await completer.future.timeout(
        timeout,
        onTimeout: () =>
            throw TimeoutException('Tempo esgotado ao consultar $server.'),
      );
      final response = DnsCodec.decodeResponse(data);
      if (response.id != id) {
        throw const FormatException('ID de resposta DNS divergente.');
      }
      return response;
    } finally {
      await subscription.cancel();
      socket.close();
    }
  }
}

class DnsException extends AppException {
  const DnsException(super.message, {super.details, this.server});

  final String? server;
}
