import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/services/port_scanner_service.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/network_models.dart';
import '../../shared/models/security_models.dart';
import '../../shared/models/wifi_network.dart';
import '../../shared/providers/core_providers.dart';
import '../device_scanner/device_scanner_controller.dart';
import '../wifi_scanner/wifi_scanner_controller.dart';
import 'domain/security_analyzer.dart';

class SecurityState {
  const SecurityState({
    this.audit,
    this.loading = false,
    this.error,
    this.probe,
    this.lastAnalyzedAt,
  });

  final SecurityAudit? audit;
  final bool loading;
  final String? error;
  final GatewayProbeResult? probe;
  final DateTime? lastAnalyzedAt;

  bool get hasAudit => audit != null;

  SecurityState copyWith({
    SecurityAudit? audit,
    bool? loading,
    String? error,
    bool clearError = false,
    GatewayProbeResult? probe,
    bool clearProbe = false,
    DateTime? lastAnalyzedAt,
  }) {
    return SecurityState(
      audit: audit ?? this.audit,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      probe: clearProbe ? null : (probe ?? this.probe),
      lastAnalyzedAt: lastAnalyzedAt ?? this.lastAnalyzedAt,
    );
  }
}

final securityControllerProvider =
    NotifierProvider<SecurityController, SecurityState>(SecurityController.new);

class SecurityController extends Notifier<SecurityState> {
  static const List<int> gatewayProbePorts = [
    21,
    22,
    23,
    53,
    80,
    443,
    7547,
    8080,
    8443,
  ];

  @override
  SecurityState build() => const SecurityState();

  Future<void> analyze({bool probeGateway = false}) async {
    if (state.loading) return;
    state = state.copyWith(
      loading: true,
      clearError: true,
      clearProbe: !probeGateway,
    );

    try {
      var scanner = ref.read(wifiScannerProvider);
      if (scanner.networks.isEmpty && !scanner.loading) {
        await ref.read(wifiScannerProvider.notifier).refresh();
        scanner = ref.read(wifiScannerProvider);
      }
      if (scanner.networks.isEmpty) {
        throw ValidationException(
          scanner.error ??
              'Nenhuma rede Wi-Fi visível. Execute o Wi-Fi Scanner e conceda '
                  'as permissões necessárias.',
        );
      }

      if (!ref.read(deviceScannerProvider).savedLoaded) {
        await ref.read(deviceScannerProvider.notifier).loadSaved();
      }

      final repository = ref.read(wifiRepositoryProvider);
      ConnectionSnapshot? connection;
      try {
        connection = await repository.connection();
      } catch (_) {
        connection = null;
      }

      final network = _selectNetwork(scanner.networks, connection);
      GatewayProbeResult? probe;
      if (probeGateway) {
        var gateway = connection?.gateway;
        if (gateway == null || gateway.trim().isEmpty) {
          try {
            gateway = (await repository.networkInterface()).gateway;
          } catch (_) {
            gateway = null;
          }
        }
        if (gateway == null || gateway.trim().isEmpty) {
          throw const ValidationException(
            'Gateway não identificado. Conecte-se a uma rede Wi-Fi e tente '
            'novamente.',
          );
        }

        final results = await ref
            .read(portScannerServiceProvider)
            .scanPorts(
              target: gateway,
              ports: gatewayProbePorts,
              timeoutMs: 700,
              concurrency: 12,
            );
        probe = GatewayProbeResult(
          gateway: gateway,
          openPorts: results
              .where((result) => result.status == PortStatus.open)
              .map((result) => result.port)
              .toList(growable: false),
          scannedAt: DateTime.now(),
        );
      }

      final audit = const SecurityAnalyzer().analyze(
        network: network,
        connection: connection,
        devices: ref.read(deviceScannerProvider).devices,
        gatewayProbe: probe,
        nearbyNetworks: scanner.networks,
      );

      final now = DateTime.now();
      state = state.copyWith(
        audit: audit,
        loading: false,
        probe: probe,
        clearProbe: probe == null,
        lastAnalyzedAt: now,
        clearError: true,
      );

      await ref
          .read(databaseProvider)
          .insertHistory(
            HistoryEntry(
              kind: HistoryKind.audit,
              title: 'Auditoria de segurança',
              subtitle:
                  '${audit.networkSsid} · ${audit.score}/100 · '
                  '${audit.grade.label}',
              payload: audit.toJson(),
              createdAt: now,
            ),
          );
    } on AppException catch (error) {
      state = state.copyWith(loading: false, error: describeError(error));
    } catch (error) {
      state = state.copyWith(loading: false, error: describeError(error));
    }
  }

  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }

  WifiNetwork _selectNetwork(
    List<WifiNetwork> networks,
    ConnectionSnapshot? connection,
  ) {
    for (final network in networks) {
      if (network.isConnected) return network;
    }
    if (connection != null) {
      if (connection.bssid.isNotEmpty) {
        for (final network in networks) {
          if (network.bssid.toUpperCase() == connection.bssid.toUpperCase()) {
            return network;
          }
        }
      }
      if (connection.ssid.isNotEmpty) {
        for (final network in networks) {
          if (network.ssid == connection.ssid) return network;
        }
      }
    }
    return networks.first;
  }
}
