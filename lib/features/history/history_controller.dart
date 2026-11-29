import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/providers/core_providers.dart';

class HistoryState {
  const HistoryState({
    this.entries = const [],
    this.loading = false,
    this.error,
    this.filter,
    this.query = '',
    this.exporting = false,
  });

  final List<HistoryEntry> entries;
  final bool loading;
  final String? error;
  final HistoryKind? filter;
  final String query;
  final bool exporting;

  HistoryState copyWith({
    List<HistoryEntry>? entries,
    bool? loading,
    String? error,
    bool clearError = false,
    HistoryKind? filter,
    bool clearFilter = false,
    String? query,
    bool? exporting,
  }) {
    return HistoryState(
      entries: entries ?? this.entries,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      filter: clearFilter ? null : (filter ?? this.filter),
      query: query ?? this.query,
      exporting: exporting ?? this.exporting,
    );
  }
}

final historyProvider = NotifierProvider<HistoryController, HistoryState>(
  HistoryController.new,
);

class HistoryController extends Notifier<HistoryState> {
  @override
  HistoryState build() {
    Future.microtask(() => load());
    return const HistoryState();
  }

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final entries = await ref
          .read(databaseProvider)
          .getHistory(kind: state.filter, search: state.query);
      state = state.copyWith(entries: entries, loading: false);
    } catch (error) {
      state = state.copyWith(loading: false, error: describeError(error));
    }
  }

  Future<void> setFilter(HistoryKind? kind) async {
    state = state.copyWith(filter: kind, clearFilter: kind == null);
    await load();
  }

  Future<void> setQuery(String value) async {
    state = state.copyWith(query: value);
    await load();
  }

  Future<void> deleteEntry(int id) async {
    try {
      await ref.read(databaseProvider).deleteHistory(id);
      state = state.copyWith(
        entries: state.entries.where((entry) => entry.id != id).toList(),
      );
    } catch (error) {
      state = state.copyWith(error: describeError(error));
    }
  }

  Future<void> clearAll() async {
    try {
      await ref.read(databaseProvider).clearHistory();
      state = state.copyWith(entries: const []);
    } catch (error) {
      state = state.copyWith(error: describeError(error));
    }
  }

  Future<void> export({required bool asJson}) async {
    if (state.entries.isEmpty || state.exporting) return;
    state = state.copyWith(exporting: true, clearError: true);
    try {
      final timestamp = const ExportTimestamp().value;
      if (asJson) {
        final content = const JsonEncoder.withIndent('  ').convert(
          state.entries.map((entry) {
            return {
              'id': entry.id,
              'kind': entry.kind.key,
              'kindLabel': entry.kind.label,
              'title': entry.title,
              'subtitle': entry.subtitle,
              'createdAt': entry.createdAt.toIso8601String(),
              'payload': entry.payload,
            };
          }).toList(),
        );
        await ref
            .read(exportServiceProvider)
            .shareTextFile(
              filename: 'wifex_historico_$timestamp.json',
              content: content,
              mimeType: 'application/json',
              subject: 'WIFEX — Histórico',
            );
      } else {
        final buffer = StringBuffer(
          'id,tipo,titulo,subtitulo,criado_em,payload\n',
        );
        for (final entry in state.entries) {
          buffer
            ..write(entry.id ?? '')
            ..write(',')
            ..write(_csv(entry.kind.label))
            ..write(',')
            ..write(_csv(entry.title))
            ..write(',')
            ..write(_csv(entry.subtitle))
            ..write(',')
            ..write(entry.createdAt.toIso8601String())
            ..write(',')
            ..write(_csv(jsonEncode(entry.payload)))
            ..write('\n');
        }
        await ref
            .read(exportServiceProvider)
            .shareTextFile(
              filename: 'wifex_historico_$timestamp.csv',
              content: buffer.toString(),
              mimeType: 'text/csv',
              subject: 'WIFEX — Histórico',
            );
      }
      state = state.copyWith(exporting: false);
    } catch (error) {
      state = state.copyWith(exporting: false, error: describeError(error));
    }
  }

  String _csv(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  void clearError() {
    if (state.error != null) state = state.copyWith(clearError: true);
  }
}

class ExportTimestamp {
  const ExportTimestamp();

  String get value {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }
}
