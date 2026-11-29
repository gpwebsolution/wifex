import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import '../constants/app_constants.dart';
import '../errors/app_exception.dart';
import '../utils/validators.dart';

enum PortStatus {
  open('Aberta'),
  closed('Fechada'),
  filtered('Sem resposta');

  const PortStatus(this.label);

  final String label;
}

class PortScanResult {
  const PortScanResult({
    required this.port,
    required this.status,
    this.service,
    this.rttMs,
    this.error,
  });

  final int port;
  final PortStatus status;
  final String? service;
  final double? rttMs;
  final String? error;
}

class PortScannerService {
  static const Map<int, String> services = {
    20: 'FTP-DATA',
    21: 'FTP',
    22: 'SSH',
    23: 'Telnet',
    25: 'SMTP',
    53: 'DNS',
    67: 'DHCP',
    69: 'TFTP',
    80: 'HTTP',
    110: 'POP3',
    123: 'NTP',
    135: 'MS-RPC',
    137: 'NetBIOS',
    138: 'NetBIOS',
    139: 'NetBIOS',
    143: 'IMAP',
    161: 'SNMP',
    389: 'LDAP',
    443: 'HTTPS',
    445: 'SMB',
    465: 'SMTPS',
    514: 'Syslog',
    587: 'SMTP',
    631: 'IPP',
    993: 'IMAPS',
    995: 'POP3S',
    1433: 'MSSQL',
    1521: 'Oracle',
    1723: 'PPTP',
    1883: 'MQTT',
    1900: 'UPnP',
    2049: 'NFS',
    3000: 'Dev HTTP',
    3306: 'MySQL',
    3389: 'RDP',
    5000: 'HTTP-Alt',
    5432: 'PostgreSQL',
    5900: 'VNC',
    6379: 'Redis',
    7547: 'TR-069',
    8000: 'HTTP-Alt',
    8008: 'Chromecast',
    8080: 'HTTP-Proxy',
    8443: 'HTTPS-Alt',
    8888: 'HTTP-Alt',
    9100: 'Impressora',
    9200: 'Elasticsearch',
    32400: 'Plex',
    49152: 'UPnP',
    62078: 'iPhone Sync',
  };

  Future<List<PortScanResult>> scan({
    required String target,
    required int startPort,
    required int endPort,
    int timeoutMs = AppConstants.defaultPortScanTimeoutMs,
    int concurrency = AppConstants.defaultPortScanConcurrency,
    void Function(PortScanResult result, int done, int total)? onResult,
    bool Function()? isCancelled,
  }) async {
    final host = target.trim();
    if (!Validators.isValidHostname(host)) {
      throw const ValidationException('Endereço de destino inválido.');
    }
    if (startPort < 1 || endPort > 65535 || startPort > endPort) {
      throw const ValidationException('Intervalo de portas inválido.');
    }
    final total = endPort - startPort + 1;
    if (total > AppConstants.maxPortScanRange) {
      throw ValidationException(
        'Intervalo máximo de ${AppConstants.maxPortScanRange} portas por '
        'varredura. Reduza o intervalo.',
      );
    }
    return scanPorts(
      target: host,
      ports: List.generate(total, (index) => startPort + index),
      timeoutMs: timeoutMs,
      concurrency: concurrency,
      onResult: onResult,
      isCancelled: isCancelled,
    );
  }

  Future<List<PortScanResult>> scanPorts({
    required String target,
    required List<int> ports,
    int timeoutMs = AppConstants.defaultPortScanTimeoutMs,
    int concurrency = AppConstants.defaultPortScanConcurrency,
    void Function(PortScanResult result, int done, int total)? onResult,
    bool Function()? isCancelled,
  }) async {
    final host = target.trim();
    if (!Validators.isValidHostname(host)) {
      throw const ValidationException('Endereço de destino inválido.');
    }
    final unique =
        ports.where((port) => port >= 1 && port <= 65535).toSet().toList()
          ..sort();
    if (unique.isEmpty) {
      throw const ValidationException('Nenhuma porta válida informada.');
    }
    if (unique.length > AppConstants.maxPortScanRange) {
      throw ValidationException(
        'Limite de ${AppConstants.maxPortScanRange} portas por varredura.',
      );
    }

    final effectiveConcurrency = concurrency.clamp(
      1,
      AppConstants.maxPortScanConcurrency,
    );
    final results = <PortScanResult>[];
    var nextIndex = 0;
    var done = 0;
    final total = unique.length;

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() ?? false) return;
        final index = nextIndex;
        nextIndex++;
        if (index >= unique.length) return;
        final port = unique[index];
        final result = await _probe(
          host,
          port,
          Duration(milliseconds: timeoutMs.clamp(100, 5000)),
        );
        results.add(result);
        done++;
        onResult?.call(result, done, total);
      }
    }

    final workers = math.min(effectiveConcurrency, total);
    await Future.wait(List.generate(workers, (_) => worker()));
    results.sort((a, b) => a.port.compareTo(b.port));
    return results;
  }

  Future<PortScanResult> _probe(String host, int port, Duration timeout) async {
    final stopwatch = Stopwatch()..start();
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      stopwatch.stop();
      socket.destroy();
      return PortScanResult(
        port: port,
        status: PortStatus.open,
        service: services[port],
        rttMs: stopwatch.elapsedMilliseconds.toDouble(),
      );
    } on TimeoutException {
      return PortScanResult(
        port: port,
        status: PortStatus.filtered,
        service: services[port],
      );
    } on SocketException catch (error) {
      final message = error.message.toLowerCase();
      final refused =
          message.contains('refused') ||
          message.contains('recusada') ||
          message.contains('connection reset');
      return PortScanResult(
        port: port,
        status: refused ? PortStatus.closed : PortStatus.filtered,
        service: services[port],
        error: error.osError?.message,
      );
    } catch (error) {
      return PortScanResult(
        port: port,
        status: PortStatus.filtered,
        service: services[port],
        error: error.toString(),
      );
    }
  }
}
