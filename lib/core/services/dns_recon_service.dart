import '../network/dns_client.dart';

class DnsReconResult {
  const DnsReconResult({
    required this.domain,
    required this.records,
    required this.errors,
    required this.spf,
    required this.dmarc,
    required this.durationMs,
  });

  final String domain;
  final Map<DnsRecordType, List<String>> records;
  final Map<DnsRecordType, String> errors;
  final List<String> spf;
  final List<String> dmarc;
  final int durationMs;

  bool get hasSpf => spf.isNotEmpty;
  bool get hasDmarc => dmarc.isNotEmpty;

  String get spfPolicy {
    final value = spf.join(' ').toLowerCase();
    if (value.contains('-all')) return 'hardfail (-all)';
    if (value.contains('~all')) return 'softfail (~all)';
    if (value.contains('?all')) return 'neutral (?all)';
    if (value.contains('+all')) return 'permissivo (+all)';
    return 'não definido';
  }

  String get dmarcPolicy {
    final value = dmarc.join(' ').toLowerCase();
    final match = RegExp(r'p=([a-z]+)').firstMatch(value);
    return match?.group(1) ?? 'não definido';
  }
}

class _TypeLookup {
  const _TypeLookup(this.type, this.values, this.error);

  final DnsRecordType type;
  final List<String> values;
  final String? error;
}

class DnsReconService {
  DnsReconService({required this.client});

  final DnsClient client;

  Future<DnsReconResult> recon(String domain) async {
    final stopwatch = Stopwatch()..start();
    final query = domain.trim().replaceAll(RegExp(r'\.$'), '');
    const types = [
      DnsRecordType.a,
      DnsRecordType.aaaa,
      DnsRecordType.mx,
      DnsRecordType.txt,
      DnsRecordType.ns,
      DnsRecordType.cname,
    ];

    final domainFutures = types.map((type) async {
      try {
        final result = await client.lookup(query, type);
        return _TypeLookup(
          type,
          result.records.map((record) => record.value).toSet().toList(),
          null,
        );
      } catch (error) {
        return _TypeLookup(type, const [], error.toString());
      }
    }).toList();

    final dmarcFuture = _txt('_dmarc.$query');
    final lookups = await Future.wait(domainFutures);
    final dmarcValues = await dmarcFuture;

    final records = <DnsRecordType, List<String>>{};
    final errors = <DnsRecordType, String>{};
    for (final lookup in lookups) {
      if (lookup.values.isNotEmpty) {
        records[lookup.type] = lookup.values;
      }
      if (lookup.error != null) {
        errors[lookup.type] = lookup.error!;
      }
    }

    final txt = records[DnsRecordType.txt] ?? const <String>[];
    final spf = txt
        .where((value) => value.toLowerCase().startsWith('v=spf1'))
        .toList(growable: false);
    final dmarc = dmarcValues
        .where((value) => value.toLowerCase().startsWith('v=dmarc1'))
        .toList(growable: false);

    stopwatch.stop();
    return DnsReconResult(
      domain: query,
      records: records,
      errors: errors,
      spf: spf,
      dmarc: dmarc,
      durationMs: stopwatch.elapsedMilliseconds,
    );
  }

  Future<List<String>> _txt(String name) async {
    try {
      final result = await client.lookup(name, DnsRecordType.txt);
      return result.records.map((record) => record.value).toList();
    } catch (_) {
      return const [];
    }
  }
}
