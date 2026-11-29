import 'package:dio/dio.dart';

import '../utils/validators.dart';

class RdapEvent {
  const RdapEvent({required this.action, required this.date});

  final String action;
  final String date;
}

class RdapResult {
  const RdapResult({
    required this.query,
    required this.kind,
    this.handle,
    this.name,
    this.status = const [],
    this.events = const [],
    this.nameservers = const [],
    this.registrar,
    this.abuseEmail,
    this.secureDns,
    this.startAddress,
    this.endAddress,
    this.ipVersion,
    this.country,
    this.error,
  });

  final String query;
  final String kind;
  final String? handle;
  final String? name;
  final List<String> status;
  final List<RdapEvent> events;
  final List<String> nameservers;
  final String? registrar;
  final String? abuseEmail;
  final bool? secureDns;
  final String? startAddress;
  final String? endAddress;
  final String? ipVersion;
  final String? country;
  final String? error;

  bool get ok => error == null;
}

class RdapService {
  RdapService({Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://rdap.org',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 25),
              headers: const {
                'User-Agent': 'WIFEX/1.0 (Advanced Network Suite)',
                'Accept': 'application/rdap+json, application/json',
              },
              validateStatus: (status) => status != null && status < 500,
            ),
          );

  final Dio dio;

  Future<RdapResult> lookup(String query) async {
    final value = query.trim();
    if (value.isEmpty) {
      return const RdapResult(
        query: '',
        kind: 'domain',
        error: 'Informe um domínio ou endereço IP.',
      );
    }

    final isIp = Validators.isValidIp(value);
    final kind = isIp ? 'ip' : 'domain';
    if (!isIp && !Validators.isValidHostname(value)) {
      return RdapResult(
        query: value,
        kind: kind,
        error: 'Domínio ou IP inválido.',
      );
    }

    try {
      final response = await dio.get<Map<String, dynamic>>('/$kind/$value');
      if (response.statusCode == 404) {
        return RdapResult(
          query: value,
          kind: kind,
          error: 'Registro não encontrado no RDAP.',
        );
      }
      final data = response.data;
      if (data == null) {
        return RdapResult(
          query: value,
          kind: kind,
          error: 'Resposta vazia do RDAP.',
        );
      }

      final status = <String>[];
      final rawStatus = data['status'];
      if (rawStatus is List) {
        for (final item in rawStatus) {
          if (item != null) status.add(item.toString());
        }
      }

      final events = <RdapEvent>[];
      final rawEvents = data['events'];
      if (rawEvents is List) {
        for (final item in rawEvents) {
          if (item is! Map) continue;
          final action = item['eventAction']?.toString();
          final date = item['eventDate']?.toString();
          if (action != null && date != null) {
            events.add(RdapEvent(action: action, date: date));
          }
        }
      }

      final nameservers = <String>[];
      final rawNameservers = data['nameservers'];
      if (rawNameservers is List) {
        for (final item in rawNameservers) {
          if (item is! Map) continue;
          final name = item['ldhName'] ?? item['unicodeName'];
          if (name != null) nameservers.add(name.toString());
        }
      }

      String? registrar;
      String? abuseEmail;
      final entities = data['entities'];
      if (entities is List) {
        for (final entity in entities) {
          if (entity is! Map) continue;
          final roles = entity['roles'];
          final roleNames = roles is List
              ? roles.map((role) => role.toString().toLowerCase()).toList()
              : const <String>[];
          final vcard = entity['vcardArray'];
          if (roleNames.contains('registrar') && registrar == null) {
            registrar =
                _vcardValue(vcard, 'fn') ?? entity['handle']?.toString();
          }
          if (roleNames.contains('abuse') && abuseEmail == null) {
            abuseEmail = _vcardValue(vcard, 'email');
          }
        }
      }

      bool? secureDns;
      final rawSecureDns = data['secureDNS'];
      if (rawSecureDns is Map && rawSecureDns['delegationSigned'] is bool) {
        secureDns = rawSecureDns['delegationSigned'] as bool;
      }

      final name =
          data['ldhName'] ??
          data['unicodeName'] ??
          data['name'] ??
          data['handle'];

      return RdapResult(
        query: value,
        kind: kind,
        handle: data['handle']?.toString(),
        name: name?.toString(),
        status: status,
        events: events,
        nameservers: nameservers,
        registrar: registrar,
        abuseEmail: abuseEmail,
        secureDns: secureDns,
        startAddress: data['startAddress']?.toString(),
        endAddress: data['endAddress']?.toString(),
        ipVersion: data['ipVersion']?.toString(),
        country: data['country']?.toString(),
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        return RdapResult(
          query: value,
          kind: kind,
          error: 'Registro não encontrado no RDAP.',
        );
      }
      return RdapResult(
        query: value,
        kind: kind,
        error:
            'Falha ao consultar RDAP: '
            '${error.message ?? 'verifique a conexão'}',
      );
    }
  }

  String? _vcardValue(Object? vcardArray, String key) {
    if (vcardArray is! List || vcardArray.length < 2) return null;
    final entries = vcardArray[1];
    if (entries is! List) return null;
    for (final entry in entries) {
      if (entry is List && entry.length >= 4 && entry[0] == key) {
        return entry[3]?.toString();
      }
    }
    return null;
  }
}
