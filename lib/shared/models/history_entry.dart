import 'dart:convert';

enum HistoryKind {
  scan('scan', 'Varredura'),
  audit('audit', 'Auditoria'),
  speedTest('speedtest', 'Speed Test'),
  devices('devices', 'Dispositivos'),
  diagnostic('diagnostic', 'Diagnóstico'),
  monitor('monitor', 'Monitoramento'),
  report('report', 'Relatório'),
  signalMap('signalmap', 'Mapa de sinal');

  const HistoryKind(this.key, this.label);

  final String key;
  final String label;

  static HistoryKind fromKey(String key) {
    return HistoryKind.values.firstWhere(
      (e) => e.key == key,
      orElse: () => HistoryKind.diagnostic,
    );
  }
}

class HistoryEntry {
  const HistoryEntry({
    this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.payload,
    required this.createdAt,
  });

  final int? id;
  final HistoryKind kind;
  final String title;
  final String subtitle;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  factory HistoryEntry.fromDbMap(Map<String, dynamic> map) {
    Map<String, dynamic> payload = {};
    final raw = map['payload'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) payload = Map<String, dynamic>.from(decoded);
      } catch (_) {
        payload = {'raw': raw};
      }
    }
    return HistoryEntry(
      id: (map['id'] as num?)?.toInt(),
      kind: HistoryKind.fromKey((map['kind'] as String?) ?? ''),
      title: (map['title'] as String?) ?? '',
      subtitle: (map['subtitle'] as String?) ?? '',
      payload: payload,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Map<String, dynamic> toDbMap() => {
    'kind': kind.key,
    'title': title,
    'subtitle': subtitle,
    'payload': jsonEncode(payload),
    'created_at': createdAt.millisecondsSinceEpoch,
  };
}
