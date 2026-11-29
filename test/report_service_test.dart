import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wifex/features/reports/report_service.dart';
import 'package:wifex/shared/models/history_entry.dart';
import 'package:wifex/shared/models/network_models.dart';

void main() {
  const service = ReportService();

  List<HistoryEntry> sampleEntries() => [
    HistoryEntry(
      id: 1,
      kind: HistoryKind.scan,
      title: 'Varredura Wi-Fi — análise',
      subtitle: '12 redes encontradas',
      payload: {
        'ssid': 'MinhaRede',
        'rssi': -55,
        'band': '5 GHz',
        'networks': [
          {'ssid': 'Vizinha', 'rssi': -72},
          {'ssid': 'Outra', 'rssi': -80},
        ],
      },
      createdAt: DateTime(2026, 1, 1, 10, 30),
    ),
    HistoryEntry(
      id: 2,
      kind: HistoryKind.diagnostic,
      title: 'Ping 1.1.1.1',
      subtitle: '0% de perda',
      payload: {
        'host': '1.1.1.1',
        'avgMs': 12.4,
        'samples': [11.0, 12.5, 13.7],
      },
      createdAt: DateTime(2026, 1, 1, 10, 35),
    ),
    HistoryEntry(
      id: 3,
      kind: HistoryKind.audit,
      title: 'Auditoria de segurança',
      subtitle: 'Pontuação 82',
      payload: {
        'score': 82,
        'grade': 'B',
        'issues': [
          {'severity': 'medium', 'title': 'WPS habilitado'},
        ],
      },
      createdAt: DateTime(2026, 1, 1, 10, 40),
    ),
  ];

  test('gera um PDF válido com histórico e conexão', () async {
    final bytes = await service.buildReport(
      entries: sampleEntries(),
      connection: const ConnectionSnapshot(
        ssid: 'MinhaRede',
        bssid: 'AA:BB:CC:DD:EE:FF',
        ipAddress: '192.168.1.10',
        gateway: '192.168.1.1',
        dnsServers: ['1.1.1.1', '8.8.8.8'],
        rssi: -55,
        frequencyMhz: 5180,
        linkSpeedMbps: 433,
        prefixLength: 24,
        isWifi: true,
        isConnected: true,
        wifiEnabled: true,
      ),
      generatedAt: DateTime(2026, 1, 1, 11),
    );

    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('gera PDF válido sem registros', () async {
    final bytes = await service.buildReport(
      entries: const [],
      generatedAt: DateTime(2026, 1, 1, 11),
    );
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('normaliza caracteres tipográficos sem falhar', () async {
    final bytes = await service.buildReport(
      entries: [
        HistoryEntry(
          kind: HistoryKind.report,
          title: 'Rede “principal” — 5 GHz • ok…',
          subtitle: 'Acentuação: ção, ação, coração',
          payload: const {'observação': '—', 'valor': '→'},
          createdAt: DateTime(2026, 1, 1),
        ),
      ],
      generatedAt: DateTime(2026, 1, 1),
    );
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('payload é serializável e não contém tipos inesperados', () {
    for (final entry in sampleEntries()) {
      final encoded = jsonEncode(entry.payload);
      final decoded = jsonDecode(encoded) as Map<String, dynamic>;
      expect(decoded, equals(entry.payload));
    }
  });
}
