import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/network_models.dart';
import '../../shared/providers/core_providers.dart';

class MonitorSample {
  const MonitorSample({
    required this.time,
    required this.online,
    this.latencyMs,
    this.rssi,
    this.ssid,
    this.error,
  });

  final DateTime time;
  final bool online;
  final double? latencyMs;
  final int? rssi;
  final String? ssid;
  final String? error;
}

class MonitorState {
  const MonitorState({
    this.running = false,
    this.target = '',
    this.intervalSeconds = 5,
    this.samples = const [],
    this.startedAt,
    this.error,
  });

  final bool running;
  final String target;
  final int intervalSeconds;
  final List<MonitorSample> samples;
  final DateTime? startedAt;
  final String? error;

  List<double> get latencies => samples
      .where((sample) => sample.latencyMs != null)
      .map((sample) => sample.latencyMs!)
      .toList(growable: false);

  double? get avgLatency {
    final values = latencies;
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double? get minLatency {
    final values = latencies;
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a < b ? a : b);
  }

  double? get maxLatency {
    final values = latencies;
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a > b ? a : b);
  }

  double? get jitter {
    final values = latencies;
    if (values.length < 2) return null;
    var sum = 0.0;
    for (var index = 1; index < values.length; index++) {
      sum += (values[index] - values[index - 1]).abs();
    }
    return sum / (values.length - 1);
  }

  double get lossPercent {
    if (samples.isEmpty) return 0;
    final lost = samples.where((sample) => !sample.online).length;
    return lost / samples.length * 100;
  }

  double get uptimePercent {
    if (samples.isEmpty) return 0;
    return (samples.where((sample) => sample.online).length / samples.length) *
        100;
  }

  MonitorSample? get last => samples.isEmpty ? null : samples.last;

  MonitorState copyWith({
    bool? running,
    String? target,
    int? intervalSeconds,
    List<MonitorSample>? samples,
    DateTime? startedAt,
    bool clearStartedAt = false,
    String? error,
    bool clearError = false,
  }) {
    return MonitorState(
      running: running ?? this.running,
      target: target ?? this.target,
      intervalSeconds: intervalSeconds ?? this.intervalSeconds,
      samples: samples ?? this.samples,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final monitorProvider = NotifierProvider<MonitorController, MonitorState>(
  MonitorController.new,
);

class MonitorController extends Notifier<MonitorState> {
  Timer? _timer;
  bool _busy = false;

  @override
  MonitorState build() {
    ref.onDispose(() => _timer?.cancel());
    return const MonitorState();
  }

  void setTarget(String value) {
    if (state.running) return;
    state = state.copyWith(target: value.trim());
  }

  void setInterval(int seconds) {
    if (state.running) return;
    state = state.copyWith(intervalSeconds: seconds);
  }

  Future<void> start({String? target}) async {
    if (state.running) return;
    final value = (target ?? state.target).trim();
    if (value.isEmpty) {
      state = state.copyWith(error: 'Informe um host para monitorar.');
      return;
    }
    _timer?.cancel();
    state = state.copyWith(
      running: true,
      target: value,
      samples: const [],
      startedAt: DateTime.now(),
      clearError: true,
    );
    await _tick();
    _timer = Timer.periodic(
      Duration(seconds: state.intervalSeconds),
      (_) => _tick(),
    );
  }

  Future<void> _tick() async {
    if (_busy || !state.running) return;
    _busy = true;
    try {
      final repository = ref.read(wifiRepositoryProvider);
      ConnectionSnapshot? connection;
      try {
        connection = await repository.connection();
      } catch (_) {
        connection = null;
      }

      PingReport? report;
      String? error;
      try {
        report = await repository.ping(
          state.target,
          count: 1,
          timeoutSeconds: 2,
        );
        error = report.error;
      } catch (exception) {
        error = describeError(exception);
      }

      final online = report?.success ?? false;
      final sample = MonitorSample(
        time: DateTime.now(),
        online: online,
        latencyMs: online ? report?.avgMs : null,
        rssi: connection?.rssi,
        ssid: connection?.ssid,
        error: online ? null : (error ?? 'Sem resposta'),
      );

      final samples = [...state.samples, sample];
      state = state.copyWith(
        samples: samples.length > 180
            ? samples.sublist(samples.length - 180)
            : samples,
        clearError: true,
      );
    } finally {
      _busy = false;
    }
  }

  Future<void> stop() async {
    if (!state.running) return;
    _timer?.cancel();
    _timer = null;
    final samples = state.samples;
    final startedAt = state.startedAt;
    final target = state.target;
    final interval = state.intervalSeconds;
    state = state.copyWith(running: false);
    if (samples.isEmpty) return;

    final latencies = state.latencies;
    final avg = latencies.isEmpty
        ? null
        : latencies.reduce((a, b) => a + b) / latencies.length;
    final loss = state.lossPercent;
    try {
      await ref
          .read(databaseProvider)
          .insertHistory(
            HistoryEntry(
              kind: HistoryKind.monitor,
              title: 'Monitoramento · $target',
              subtitle:
                  '${samples.length} amostras · '
                  '${loss.toStringAsFixed(1)}% perda · '
                  '${avg == null ? '—' : '${avg.toStringAsFixed(0)} ms'}',
              payload: {
                'target': target,
                'intervalSeconds': interval,
                'startedAt': startedAt?.toIso8601String(),
                'stoppedAt': DateTime.now().toIso8601String(),
                'samples': [
                  for (final sample in samples)
                    {
                      'time': sample.time.toIso8601String(),
                      'online': sample.online,
                      'latencyMs': sample.latencyMs,
                      'rssi': sample.rssi,
                      'ssid': sample.ssid,
                      'error': sample.error,
                    },
                ],
              },
              createdAt: DateTime.now(),
            ),
          );
    } catch (_) {
      // O histórico é opcional; o monitoramento já foi encerrado.
    }
  }

  void clear() {
    if (state.running) return;
    state = state.copyWith(
      samples: const [],
      clearStartedAt: true,
      clearError: true,
    );
  }

  void clearError() {
    if (state.error != null) state = state.copyWith(clearError: true);
  }
}
