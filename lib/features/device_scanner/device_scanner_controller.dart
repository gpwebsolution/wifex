import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/lan_device.dart';
import '../../shared/models/network_models.dart';
import '../../shared/providers/core_providers.dart';

class DeviceScannerState {
  const DeviceScannerState({
    this.devices = const [],
    this.loading = false,
    this.error,
    this.progressDone = 0,
    this.progressTotal = 0,
    this.lastScan,
    this.networkInfo,
    this.limitedToSlash24 = false,
    this.cancelled = false,
    this.savedLoaded = false,
  });

  final List<LanDevice> devices;
  final bool loading;
  final String? error;
  final int progressDone;
  final int progressTotal;
  final DateTime? lastScan;
  final NetworkInterfaceInfo? networkInfo;
  final bool limitedToSlash24;
  final bool cancelled;
  final bool savedLoaded;

  int get onlineCount => devices.where((e) => e.isOnline).length;
  int get unknownCount => devices.where((e) => !e.isKnown && e.isOnline).length;
  int get gatewayCount => devices.where((e) => e.isGateway).length;

  double get progress =>
      progressTotal == 0 ? 0 : (progressDone / progressTotal).clamp(0.0, 1.0);

  DeviceScannerState copyWith({
    List<LanDevice>? devices,
    bool? loading,
    String? error,
    bool clearError = false,
    int? progressDone,
    int? progressTotal,
    DateTime? lastScan,
    NetworkInterfaceInfo? networkInfo,
    bool? limitedToSlash24,
    bool? cancelled,
    bool? savedLoaded,
  }) {
    return DeviceScannerState(
      devices: devices ?? this.devices,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      progressDone: progressDone ?? this.progressDone,
      progressTotal: progressTotal ?? this.progressTotal,
      lastScan: lastScan ?? this.lastScan,
      networkInfo: networkInfo ?? this.networkInfo,
      limitedToSlash24: limitedToSlash24 ?? this.limitedToSlash24,
      cancelled: cancelled ?? this.cancelled,
      savedLoaded: savedLoaded ?? this.savedLoaded,
    );
  }
}

final deviceScannerProvider =
    NotifierProvider<DeviceScannerController, DeviceScannerState>(
      DeviceScannerController.new,
    );

class DeviceScannerController extends Notifier<DeviceScannerState> {
  bool _cancelRequested = false;

  @override
  DeviceScannerState build() => const DeviceScannerState();

  Future<void> loadSaved() async {
    if (state.savedLoaded) return;
    try {
      final saved = await ref.read(databaseProvider).getDevices();
      final now = DateTime.now();
      state = state.copyWith(
        devices: saved
            .map((device) {
              final lastSeen = device.lastSeen;
              final online =
                  lastSeen != null &&
                  now.difference(lastSeen) < const Duration(minutes: 5);
              return device.copyWith(isOnline: online);
            })
            .toList(growable: false),
        savedLoaded: true,
      );
    } catch (error) {
      state = state.copyWith(error: describeError(error), savedLoaded: true);
    }
  }

  Future<void> scan() async {
    if (state.loading) return;
    _cancelRequested = false;
    state = state.copyWith(
      loading: true,
      clearError: true,
      progressDone: 0,
      progressTotal: 0,
      cancelled: false,
    );

    try {
      final database = ref.read(databaseProvider);
      final existingList = await database.getDevices();
      final existing = {for (final device in existingList) device.ip: device};

      final report = await ref
          .read(deviceDiscoveryServiceProvider)
          .scan(
            onProgress: (done, total) {
              state = state.copyWith(progressDone: done, progressTotal: total);
            },
            isCancelled: () => _cancelRequested,
          );

      final scanned = <LanDevice>[];
      for (final device in report.devices) {
        final previous = existing[device.ip];
        final merged = previous == null
            ? device
            : device.copyWith(
                customName: previous.customName,
                notes: previous.notes,
                isKnown: previous.isKnown,
                isOnline: true,
              );
        scanned.add(merged);
        await database.upsertDevice(merged);
      }

      final all = await database.getDevices();
      final onlineIps = scanned.map((e) => e.ip).toSet();
      final now = DateTime.now();
      state = state.copyWith(
        devices: all
            .map((device) {
              final lastSeen = device.lastSeen;
              final online =
                  onlineIps.contains(device.ip) ||
                  (lastSeen != null &&
                      now.difference(lastSeen) < const Duration(minutes: 5));
              return device.copyWith(isOnline: online);
            })
            .toList(growable: false),
        loading: false,
        lastScan: now,
        networkInfo: report.networkInfo,
        limitedToSlash24: report.limitedToSlash24,
        cancelled: report.cancelled,
        progressDone: report.hostsScanned,
        progressTotal: report.hostsScanned,
        savedLoaded: true,
      );

      await database.insertHistory(
        HistoryEntry(
          kind: HistoryKind.devices,
          title: 'Varredura de dispositivos',
          subtitle:
              '${scanned.length} dispositivos · '
              '${report.networkInfo.cidr}',
          payload: {
            'network': {
              'cidr': report.networkInfo.cidr,
              'gateway': report.networkInfo.gateway,
              'interface': report.networkInfo.interfaceName,
            },
            'durationMs': report.durationMs,
            'hostsScanned': report.hostsScanned,
            'devices': scanned.map((e) => e.toJson()).toList(),
          },
          createdAt: now,
        ),
      );
    } on AppException catch (error) {
      state = state.copyWith(loading: false, error: describeError(error));
    } catch (error) {
      state = state.copyWith(loading: false, error: describeError(error));
    }
  }

  void cancel() {
    if (state.loading) _cancelRequested = true;
  }

  Future<void> updateDevice(
    String ip, {
    String? customName,
    String? notes,
    bool? isKnown,
  }) async {
    await ref
        .read(databaseProvider)
        .updateDeviceMeta(
          ip,
          customName: customName,
          notes: notes,
          isKnown: isKnown,
        );
    state = state.copyWith(
      devices: state.devices
          .map((device) {
            if (device.ip != ip) return device;
            return device.copyWith(
              customName: customName,
              notes: notes,
              isKnown: isKnown,
            );
          })
          .toList(growable: false),
    );
  }

  Future<void> deleteDevice(String ip) async {
    await ref.read(databaseProvider).deleteDevice(ip);
    state = state.copyWith(
      devices: state.devices
          .where((device) => device.ip != ip)
          .toList(growable: false),
    );
  }

  String buildCsv() {
    final buffer = StringBuffer()
      ..writeln(
        'ip,nome,mac,fabricante,online,conhecido,gateway,portas,rtt_ms,notas',
      );
    for (final device in state.devices) {
      final fields = [
        device.ip,
        device.displayName,
        device.mac ?? '',
        device.displayVendor,
        device.isOnline ? 'sim' : 'nao',
        device.isKnown ? 'sim' : 'nao',
        device.isGateway ? 'sim' : 'nao',
        device.openPorts.join('|'),
        device.rttMs?.toStringAsFixed(1) ?? '',
        device.notes ?? '',
      ];
      buffer.writeln(
        fields.map((field) => '"${field.replaceAll('"', '""')}"').join(','),
      );
    }
    return buffer.toString();
  }

  String buildJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'generatedAt': DateTime.now().toIso8601String(),
      'network': state.networkInfo == null
          ? null
          : {
              'cidr': state.networkInfo!.cidr,
              'gateway': state.networkInfo!.gateway,
            },
      'devices': state.devices.map((e) => e.toJson()).toList(),
    });
  }
}
