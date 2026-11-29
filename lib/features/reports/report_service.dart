import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/network_models.dart';

class ReportService {
  const ReportService();

  static final PdfColor _navy = PdfColor.fromHex('#0B1120');
  static final PdfColor _blue = PdfColor.fromHex('#2F6BFF');
  static final PdfColor _accent = PdfColor.fromHex('#0090B0');
  static final PdfColor _text = PdfColor.fromHex('#101828');
  static final PdfColor _muted = PdfColor.fromHex('#5B6C88');
  static final PdfColor _border = PdfColor.fromHex('#D7DEEA');
  static final PdfColor _surface = PdfColor.fromHex('#F4F7FC');
  static final PdfColor _white = PdfColor.fromHex('#FFFFFF');

  Future<Uint8List> buildReport({
    required List<HistoryEntry> entries,
    ConnectionSnapshot? connection,
    DateTime? generatedAt,
    int maxEntries = 60,
  }) async {
    final document = pw.Document(
      title: 'WIFEX - Relatório Técnico de Rede',
      author: 'WIFEX',
      creator: 'WIFEX',
      subject: 'Relatório técnico gerado pelo WIFEX',
    );
    final theme = pw.ThemeData.withFont(
      base: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
    );
    final timestamp = generatedAt ?? DateTime.now();
    final selected = entries.take(maxEntries).toList(growable: false);
    final counts = <HistoryKind, int>{};
    for (final entry in entries) {
      counts[entry.kind] = (counts[entry.kind] ?? 0) + 1;
    }

    document.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 34, 36, 40),
        header: (context) => _header(),
        footer: (context) => _footer(context, timestamp),
        build: (context) {
          final widgets = <pw.Widget>[
            _cover(timestamp, entries.length),
            pw.SizedBox(height: 18),
            _sectionTitle('Resumo da análise'),
            pw.SizedBox(height: 8),
            _summary(entries, counts),
          ];

          if (connection != null) {
            widgets
              ..add(pw.SizedBox(height: 16))
              ..add(_sectionTitle('Contexto da conexão'))
              ..add(pw.SizedBox(height: 8))
              ..addAll(_connectionWidgets(connection));
          }

          widgets
            ..add(pw.SizedBox(height: 18))
            ..add(_sectionTitle('Registros analisados'))
            ..add(pw.SizedBox(height: 4));

          if (selected.isEmpty) {
            widgets.add(
              _note('Nenhum registro foi selecionado para este relatório.'),
            );
          } else {
            for (final entry in selected) {
              widgets.addAll(_entryWidgets(entry));
            }
            if (entries.length > selected.length) {
              widgets.add(
                _note(
                  'Exibindo os ${selected.length} registros mais recentes de '
                  '${entries.length}.',
                ),
              );
            }
          }

          widgets
            ..add(pw.SizedBox(height: 14))
            ..add(_note(AppConstants.legalNotice));

          return widgets;
        },
      ),
    );

    return document.save();
  }

  pw.Widget _header() {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      margin: const pw.EdgeInsets.only(bottom: 12),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.8)),
      ),
      child: pw.Row(
        children: [
          pw.Text(
            'WIFEX',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: _blue,
              letterSpacing: 1.5,
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            'ADVANCED NETWORK SUITE',
            style: pw.TextStyle(
              fontSize: 6.5,
              color: _muted,
              letterSpacing: 1.2,
            ),
          ),
          pw.Spacer(),
          pw.Text(
            'Relatório técnico',
            style: pw.TextStyle(fontSize: 8, color: _muted),
          ),
        ],
      ),
    );
  }

  pw.Widget _footer(pw.Context context, DateTime timestamp) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.8)),
      ),
      child: pw.Row(
        children: [
          pw.Text(
            'Gerado em ${Formatters.dateTime(timestamp)} · '
            'WIFEX ${AppConstants.version}',
            style: pw.TextStyle(fontSize: 7, color: _muted),
          ),
          pw.Spacer(),
          pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 7, color: _muted),
          ),
        ],
      ),
    );
  }

  pw.Widget _cover(DateTime timestamp, int total) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(20),
      decoration: pw.BoxDecoration(
        color: _navy,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'WIFEX',
            style: pw.TextStyle(
              fontSize: 26,
              fontWeight: pw.FontWeight.bold,
              color: _white,
              letterSpacing: 2,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'ADVANCED NETWORK SUITE',
            style: pw.TextStyle(
              fontSize: 8,
              color: _accent,
              letterSpacing: 2.4,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Relatório Técnico de Rede',
            style: pw.TextStyle(
              fontSize: 17,
              fontWeight: pw.FontWeight.bold,
              color: _white,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Documento gerado automaticamente a partir dos resultados '
            'armazenados no dispositivo.',
            style: pw.TextStyle(fontSize: 9, color: _white, height: 1.4),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              _coverMeta('GERADO EM', Formatters.dateTime(timestamp)),
              pw.SizedBox(width: 22),
              _coverMeta('REGISTROS', total.toString()),
              pw.SizedBox(width: 22),
              _coverMeta('VERSÃO', AppConstants.version),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _coverMeta(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 6.5,
            color: _accent,
            letterSpacing: 1.1,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(_safe(value), style: pw.TextStyle(fontSize: 9, color: _white)),
      ],
    );
  }

  pw.Widget _sectionTitle(String title) {
    return pw.Row(
      children: [
        pw.Container(width: 3, height: 14, color: _blue),
        pw.SizedBox(width: 7),
        pw.Text(
          _safe(title),
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: _text,
          ),
        ),
      ],
    );
  }

  pw.Widget _summary(List<HistoryEntry> entries, Map<HistoryKind, int> counts) {
    final period = _period(entries);
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _surface,
        border: pw.Border.all(color: _border, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Total de registros: ${entries.length}',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _text,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            _safe(period),
            style: pw.TextStyle(fontSize: 8.5, color: _muted),
          ),
          if (counts.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in counts.entries)
                  _chip('${item.key.label}: ${item.value}'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<pw.Widget> _connectionWidgets(ConnectionSnapshot connection) {
    final rows = <MapEntry<String, String>>[
      MapEntry('SSID', connection.displaySsid),
      MapEntry(
        'BSSID',
        connection.bssid.isEmpty ? 'Não disponível' : connection.bssid,
      ),
      MapEntry('Interface', connection.interfaceName ?? 'Não disponível'),
      MapEntry('Endereço IP', connection.ipAddress ?? 'Não disponível'),
      MapEntry(
        'CIDR',
        connection.ipAddress == null
            ? 'Não disponível'
            : '${connection.ipAddress}/${connection.prefixLength ?? '?'}',
      ),
      MapEntry('Gateway', connection.gateway ?? 'Não disponível'),
      MapEntry(
        'DNS',
        connection.dnsServers.isEmpty
            ? 'Não disponível'
            : connection.dnsServers.join(', '),
      ),
      MapEntry('Banda', connection.band),
      MapEntry('Canal', connection.channel?.toString() ?? 'Não disponível'),
      MapEntry(
        'Sinal',
        connection.rssi == null
            ? 'Não disponível'
            : '${connection.rssi} dBm (${Formatters.signalLabel(connection.rssi)})',
      ),
      MapEntry(
        'Velocidade do link',
        Formatters.linkSpeed(connection.linkSpeedMbps),
      ),
      MapEntry('VPN', connection.isVpn ? 'Sim' : 'Não'),
      MapEntry('Rede limitada', connection.isMetered ? 'Sim' : 'Não'),
    ];
    return rows
        .map((row) => _kvRow(row.key, row.value))
        .toList(growable: false);
  }

  List<pw.Widget> _entryWidgets(HistoryEntry entry) {
    final widgets = <pw.Widget>[];
    widgets.add(
      pw.Container(
        margin: const pw.EdgeInsets.only(top: 12, bottom: 5),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _chip(entry.kind.label.toUpperCase()),
            pw.SizedBox(width: 7),
            pw.Expanded(
              child: pw.Text(
                _safe(entry.title),
                style: pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _text,
                ),
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              _safe(Formatters.dateTime(entry.createdAt)),
              style: pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
          ],
        ),
      ),
    );
    if (entry.subtitle.trim().isNotEmpty) {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Text(
            _safe(entry.subtitle),
            style: pw.TextStyle(fontSize: 8.5, color: _muted, height: 1.35),
          ),
        ),
      );
    }

    final fields = _flatten(entry.payload);
    if (fields.isEmpty) {
      widgets.add(_note('Sem dados adicionais registrados.'));
    } else {
      for (final field in fields) {
        widgets.add(_kvRow(field.key, field.value));
      }
    }
    widgets.add(
      pw.Container(
        margin: const pw.EdgeInsets.only(top: 6),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.5)),
        ),
      ),
    );
    return widgets;
  }

  pw.Widget _kvRow(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 3.2),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.4)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 4,
            child: pw.Text(
              _safe(label),
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            flex: 6,
            child: pw.Text(
              _safe(value),
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(fontSize: 8.5, color: _text),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _chip(String label) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: pw.BoxDecoration(
        color: _white,
        border: pw.Border.all(color: _border, width: 0.5),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Text(
        _safe(label),
        style: pw.TextStyle(
          fontSize: 6.8,
          color: _muted,
          fontWeight: pw.FontWeight.bold,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  pw.Widget _note(String text) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: _surface,
        border: pw.Border.all(color: _border, width: 0.5),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Text(
        _safe(text),
        style: pw.TextStyle(fontSize: 7.5, color: _muted, height: 1.4),
      ),
    );
  }

  String _period(List<HistoryEntry> entries) {
    if (entries.isEmpty) return 'Nenhum registro no período.';
    var first = entries.first.createdAt;
    var last = entries.first.createdAt;
    for (final entry in entries) {
      if (entry.createdAt.isBefore(first)) first = entry.createdAt;
      if (entry.createdAt.isAfter(last)) last = entry.createdAt;
    }
    return 'Período: ${Formatters.dateTime(first)} até '
        '${Formatters.dateTime(last)}.';
  }

  List<MapEntry<String, String>> _flatten(Map<String, dynamic> payload) {
    final output = <MapEntry<String, String>>[];
    payload.forEach((key, value) {
      _collect(_label(key), value, output);
    });
    return output;
  }

  void _collect(
    String label,
    dynamic value,
    List<MapEntry<String, String>> output,
  ) {
    if (value == null) {
      output.add(MapEntry(label, 'Não disponível'));
      return;
    }
    if (value is Map) {
      value.forEach((key, child) {
        _collect('$label / ${_label(key.toString())}', child, output);
      });
      return;
    }
    if (value is List) {
      if (value.isEmpty) {
        output.add(MapEntry(label, 'Vazio'));
        return;
      }
      final simple = value.every((item) => item is! Map && item is! List);
      if (simple) {
        output.add(MapEntry(label, value.join(', ')));
        return;
      }
      for (var index = 0; index < value.length; index++) {
        _collect('$label [${index + 1}]', value[index], output);
      }
      return;
    }
    output.add(MapEntry(label, value.toString()));
  }

  String _label(String key) {
    const labels = <String, String>{
      'ssid': 'SSID',
      'bssid': 'BSSID',
      'rssi': 'Sinal (dBm)',
      'frequency': 'Frequência',
      'channel': 'Canal',
      'band': 'Banda',
      'security': 'Segurança',
      'vendor': 'Fabricante',
      'host': 'Host',
      'transmitted': 'Pacotes enviados',
      'received': 'Pacotes recebidos',
      'lossPercent': 'Perda (%)',
      'samples': 'Amostras',
      'minMs': 'Mínimo (ms)',
      'avgMs': 'Média (ms)',
      'maxMs': 'Máximo (ms)',
      'jitterMs': 'Jitter (ms)',
      'durationMs': 'Duração (ms)',
      'reached': 'Destino alcançado',
      'hops': 'Saltos',
      'hop': 'Salto',
      'address': 'Endereço',
      'rttMs': 'RTT (ms)',
      'timedOut': 'Sem resposta',
      'ipAddress': 'Endereço IP',
      'gateway': 'Gateway',
      'dnsServers': 'Servidores DNS',
      'interfaceName': 'Interface',
      'prefixLength': 'Prefixo',
      'query': 'Consulta',
      'type': 'Tipo',
      'server': 'Servidor',
      'records': 'Registros',
      'name': 'Nome',
      'ttl': 'TTL',
      'value': 'Valor',
      'url': 'URL',
      'statusCode': 'Código HTTP',
      'downloadMbps': 'Download (Mbps)',
      'uploadMbps': 'Upload (Mbps)',
      'pingMs': 'Ping (ms)',
      'devices': 'Dispositivos',
      'ip': 'IP',
      'mac': 'MAC',
      'hostname': 'Hostname',
      'openPorts': 'Portas abertas',
      'score': 'Pontuação',
      'grade': 'Nota',
      'summary': 'Resumo',
      'issues': 'Problemas',
      'recommendations': 'Recomendações',
      'severity': 'Severidade',
      'title': 'Título',
      'detail': 'Detalhe',
      'counts': 'Contagens',
    };
    return labels[key] ?? key.replaceAll('_', ' ');
  }

  String _safe(String input) {
    final normalized = input
        .replaceAll('\u2014', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201c', '"')
        .replaceAll('\u201d', '"')
        .replaceAll('\u2026', '...')
        .replaceAll('\u2022', '-')
        .replaceAll('\u2192', '->')
        .replaceAll('\u00a0', ' ');
    final buffer = StringBuffer();
    for (final rune in normalized.runes) {
      if (rune == 0x0A || rune == 0x09) {
        buffer.writeCharCode(rune);
      } else if ((rune >= 0x20 && rune <= 0x7E) ||
          (rune >= 0xA0 && rune <= 0xFF)) {
        buffer.writeCharCode(rune);
      } else {
        buffer.write('?');
      }
    }
    return buffer.toString();
  }
}
