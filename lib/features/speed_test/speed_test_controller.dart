import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/services/speed_test_service.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/speed_test_result.dart';
import '../../shared/providers/core_providers.dart';

class SpeedTestState {
  const SpeedTestState({
    this.running = false,
    this.progress,
    this.result,
    this.error,
    this.history = const [],
    this.historyLoading = false,
  });

  final bool running;
  final SpeedTestProgress? progress;
  final SpeedTestResult? result;
  final String? error;
  final List<SpeedTestResult> history;
  final bool historyLoading;

  SpeedTestState copyWith({
    bool? running,
    SpeedTestProgress? progress,
    bool clearProgress = false,
    SpeedTestResult? result,
    bool clearResult = false,
    String? error,
    bool clearError = false,
    List<SpeedTestResult>? history,
    bool? historyLoading,
  }) {
    return SpeedTestState(
      running: running ?? this.running,
      progress: clearProgress ? null : (progress ?? this.progress),
      result: clearResult ? null : (result ?? this.result),
      error: clearError ? null : (error ?? this.error),
      history: history ?? this.history,
      historyLoading: historyLoading ?? this.historyLoading,
    );
  }
}

final speedTestControllerProvider =
    NotifierProvider<SpeedTestController, SpeedTestState>(
      SpeedTestController.new,
    );

class SpeedTestController extends Notifier<SpeedTestState> {
  CancelToken? _cancelToken;
  bool _cancelRequested = false;

  @override
  SpeedTestState build() {
    ref.onDispose(() => _cancelToken?.cancel('Provider disposed'));
    return const SpeedTestState();
  }

  Future<void> loadHistory() async {
    if (state.historyLoading) return;
    state = state.copyWith(historyLoading: true);
    try {
      final results = await ref.read(databaseProvider).getSpeedTests(limit: 8);
      state = state.copyWith(history: results, historyLoading: false);
    } catch (_) {
      state = state.copyWith(historyLoading: false);
    }
  }

  Future<void> run(String server) async {
    if (state.running) return;
    _cancelRequested = false;
    final token = CancelToken();
    _cancelToken = token;
    state = state.copyWith(
      running: true,
      clearError: true,
      clearResult: true,
      progress: const SpeedTestProgress(
        phase: SpeedTestPhase.meta,
        message: 'Preparando teste',
      ),
    );

    try {
      final result = await ref
          .read(speedTestServiceProvider)
          .run(
            server: server,
            cancelToken: token,
            isCancelled: () => _cancelRequested,
            onProgress: (progress) {
              state = state.copyWith(progress: progress);
            },
          );

      final database = ref.read(databaseProvider);
      await database.insertSpeedTest(result);
      await database.insertHistory(
        HistoryEntry(
          kind: HistoryKind.speedTest,
          title: 'Speed Test',
          subtitle:
              '↓ ${result.downloadMbps.toStringAsFixed(1)} Mbps · '
              '↑ ${result.uploadMbps.toStringAsFixed(1)} Mbps · '
              '${result.pingMs.toStringAsFixed(0)} ms',
          payload: result.toJson(),
          createdAt: result.createdAt,
        ),
      );

      state = state.copyWith(
        running: false,
        result: result,
        progress: SpeedTestProgress(
          phase: SpeedTestPhase.finished,
          fraction: 1,
          downloadMbps: result.downloadMbps,
          uploadMbps: result.uploadMbps,
          pingMs: result.pingMs,
          jitterMs: result.jitterMs,
          lossPercent: result.lossPercent,
          message: 'Concluído',
        ),
        clearError: true,
      );
      await loadHistory();
    } on SpeedTestCancelled {
      state = state.copyWith(
        running: false,
        clearProgress: true,
        error: 'Teste cancelado.',
      );
    } on AppException catch (error) {
      state = state.copyWith(
        running: false,
        clearProgress: true,
        error: describeError(error),
      );
    } catch (error) {
      state = state.copyWith(
        running: false,
        clearProgress: true,
        error: describeError(error),
      );
    } finally {
      _cancelToken = null;
    }
  }

  void cancel() {
    if (!state.running) return;
    _cancelRequested = true;
    _cancelToken?.cancel('Cancelado pelo usuário');
    state = state.copyWith(
      progress: const SpeedTestProgress(
        phase: SpeedTestPhase.finished,
        message: 'Cancelando...',
      ),
    );
  }

  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }
}
