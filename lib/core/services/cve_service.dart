import 'package:dio/dio.dart';

class CveEntry {
  const CveEntry({
    required this.id,
    required this.description,
    required this.score,
    required this.severity,
    this.published,
    this.lastModified,
    this.references = const [],
  });

  final String id;
  final String description;
  final double score;
  final String severity;
  final DateTime? published;
  final DateTime? lastModified;
  final List<String> references;
}

class CveSearchResult {
  const CveSearchResult({
    required this.query,
    required this.entries,
    required this.total,
    this.error,
  });

  final String query;
  final List<CveEntry> entries;
  final int total;
  final String? error;
}

class CveService {
  CveService({Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://services.nvd.nist.gov/rest/json/cves/2.0',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: const {
                'User-Agent': 'WIFEX/1.0 (Advanced Network Suite)',
                'Accept': 'application/json',
              },
              validateStatus: (status) => status != null && status < 500,
            ),
          );

  final Dio dio;

  Future<CveSearchResult> search(String query) async {
    final value = query.trim();
    if (value.isEmpty) {
      return const CveSearchResult(
        query: '',
        entries: [],
        total: 0,
        error: 'Informe um CVE, produto ou palavra-chave.',
      );
    }

    final isId = RegExp(
      r'^CVE-\d{4}-\d{4,}$',
      caseSensitive: false,
    ).hasMatch(value);

    try {
      final response = await dio.get<Map<String, dynamic>>(
        '',
        queryParameters: isId
            ? {'cveId': value.toUpperCase()}
            : {'keywordSearch': value, 'resultsPerPage': 20},
      );

      if (response.statusCode == 403 || response.statusCode == 429) {
        return CveSearchResult(
          query: value,
          entries: const [],
          total: 0,
          error: 'Limite de requisições do NVD atingido. Aguarde 30 segundos.',
        );
      }
      if (response.statusCode == 404) {
        return CveSearchResult(
          query: value,
          entries: const [],
          total: 0,
          error: 'Nenhum CVE encontrado.',
        );
      }

      final data = response.data;
      if (data == null) {
        return CveSearchResult(
          query: value,
          entries: const [],
          total: 0,
          error: 'Resposta vazia do NVD.',
        );
      }

      final vulnerabilities = data['vulnerabilities'];
      final total = data['totalResults'] is num
          ? (data['totalResults'] as num).toInt()
          : 0;
      final entries = <CveEntry>[];
      if (vulnerabilities is List) {
        for (final item in vulnerabilities) {
          if (item is! Map) continue;
          final cve = item['cve'];
          if (cve is! Map) continue;
          final id = cve['id']?.toString();
          if (id == null || id.isEmpty) continue;

          var description = '';
          final descriptions = cve['descriptions'];
          if (descriptions is List) {
            for (final descriptionItem in descriptions) {
              if (descriptionItem is Map &&
                  descriptionItem['lang']?.toString() == 'en') {
                description = descriptionItem['value']?.toString() ?? '';
                break;
              }
            }
            if (description.isEmpty && descriptions.isNotEmpty) {
              final first = descriptions.first;
              if (first is Map) {
                description = first['value']?.toString() ?? '';
              }
            }
          }

          var score = 0.0;
          var severity = '—';
          final metrics = cve['metrics'];
          if (metrics is Map) {
            for (final key in const [
              'cvssMetricV31',
              'cvssMetricV30',
              'cvssMetricV2',
            ]) {
              final list = metrics[key];
              if (list is List && list.isNotEmpty && list.first is Map) {
                final metric = list.first as Map;
                final data = metric['cvssData'];
                if (data is Map && data['baseScore'] is num) {
                  score = (data['baseScore'] as num).toDouble();
                }
                final value = data is Map
                    ? data['baseSeverity']
                    : metric['baseSeverity'];
                if (value != null) severity = value.toString();
                break;
              }
            }
          }

          final references = <String>[];
          final refs = cve['references'];
          if (refs is List) {
            for (final ref in refs) {
              if (ref is Map && ref['url'] is String) {
                references.add(ref['url'] as String);
              }
            }
          }

          entries.add(
            CveEntry(
              id: id,
              description: description.isEmpty
                  ? 'Sem descrição em inglês.'
                  : description,
              score: score,
              severity: severity,
              published: DateTime.tryParse(cve['published']?.toString() ?? ''),
              lastModified: DateTime.tryParse(
                cve['lastModified']?.toString() ?? '',
              ),
              references: references,
            ),
          );
        }
      }

      return CveSearchResult(
        query: value,
        entries: entries,
        total: total == 0 ? entries.length : total,
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 403 || status == 429) {
        return CveSearchResult(
          query: value,
          entries: const [],
          total: 0,
          error: 'Limite de requisições do NVD atingido. Aguarde 30 segundos.',
        );
      }
      return CveSearchResult(
        query: value,
        entries: const [],
        total: 0,
        error:
            'Falha ao consultar o NVD: '
            '${error.message ?? 'verifique a conexão'}',
      );
    }
  }
}
