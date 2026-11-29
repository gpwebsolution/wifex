import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/network_models.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import 'report_service.dart';

final reportServiceProvider = Provider<ReportService>(
  (ref) => const ReportService(),
);

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  bool _loading = true;
  bool _generating = false;
  bool _selectionInitialized = false;
  String? _error;
  List<HistoryEntry> _entries = const [];
  ConnectionSnapshot? _connection;
  final Set<HistoryKind> _selected = {...HistoryKind.values};
  bool _includeConnection = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entries = await ref.read(databaseProvider).getHistory(limit: 200);
      ConnectionSnapshot? connection;
      try {
        connection = await ref.read(wifiRepositoryProvider).connection();
      } catch (_) {
        connection = null;
      }
      if (!mounted) return;
      final present = entries.map((entry) => entry.kind).toSet();
      setState(() {
        _entries = entries;
        _connection = connection;
        _loading = false;
        if (!_selectionInitialized) {
          _selected
            ..clear()
            ..addAll(present);
          _selectionInitialized = true;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = describeError(error);
        _loading = false;
      });
    }
  }

  List<HistoryEntry> get _filtered => _entries
      .where((entry) => _selected.contains(entry.kind))
      .toList(growable: false);

  Map<HistoryKind, int> get _counts {
    final counts = <HistoryKind, int>{};
    for (final entry in _entries) {
      counts[entry.kind] = (counts[entry.kind] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> _generate({required bool preview}) async {
    final entries = _filtered;
    if (entries.isEmpty) {
      _showSnack('Selecione pelo menos um tipo de registro.');
      return;
    }
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final bytes = await ref
          .read(reportServiceProvider)
          .buildReport(
            entries: entries,
            connection: _includeConnection ? _connection : null,
            generatedAt: DateTime.now(),
          );
      final filename = 'wifex_relatorio_${_slug()}.pdf';
      if (preview) {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: filename);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      }
      await ref
          .read(databaseProvider)
          .insertHistory(
            HistoryEntry(
              kind: HistoryKind.report,
              title: preview ? 'Prévia de relatório' : 'Relatório PDF gerado',
              subtitle:
                  '${entries.length} registro(s) · ${_selected.length} tipo(s)',
              payload: {
                'registros': entries.length,
                'tipos': _selected.map((kind) => kind.label).toList(),
                'arquivo': filename,
                'incluiConexao': _includeConnection,
                'geradoEm': DateTime.now().toIso8601String(),
              },
              createdAt: DateTime.now(),
            ),
          );
      if (!mounted) return;
      _showSnack(
        preview
            ? 'Prévia de impressão aberta.'
            : 'PDF gerado e enviado para compartilhamento.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = describeError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
        });
      }
    }
  }

  String _slug() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final counts = _counts;
    final filtered = _filtered;
    final availableKinds = counts.keys.toSet();
    final previewEntries = filtered.take(4).toList(growable: false);

    return ToolPageScaffold(
      title: 'Relatórios',
      subtitle: 'Documento técnico em PDF',
      icon: Icons.picture_as_pdf_rounded,
      actions: [
        IconButton(
          tooltip: 'Recarregar dados',
          onPressed: _loading || _generating ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      child: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WifexCard(
                  gradient: AppColors.heroGradient,
                  borderColor: AppColors.primary.withValues(alpha: 0.28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.4),
                              ),
                            ),
                            child: const Icon(
                              Icons.description_rounded,
                              size: 21,
                              color: AppColors.cyan,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Relatório Técnico WIFEX',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Compila o histórico do dispositivo, o contexto da '
                        'conexão e as recomendações em um documento PDF '
                        'pronto para compartilhar.',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _HeroStat(
                            label: 'Registros',
                            value: '${_entries.length}',
                          ),
                          _HeroStat(
                            label: 'Selecionados',
                            value: '${filtered.length}',
                          ),
                          _HeroStat(
                            label: 'Tipos',
                            value: '${_selected.length}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SectionHeader(
                  title: 'Conteúdo do relatório',
                  subtitle: 'Escolha os tipos de registro a incluir',
                  trailing: TextButton(
                    onPressed: availableKinds.isEmpty
                        ? null
                        : () => setState(() {
                            final allSelected = _selected.containsAll(
                              availableKinds,
                            );
                            _selected
                              ..clear()
                              ..addAll(
                                allSelected
                                    ? const <HistoryKind>[]
                                    : availableKinds,
                              );
                          }),
                    child: Text(
                      _selected.containsAll(availableKinds)
                          ? 'Limpar'
                          : 'Todos',
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final kind in HistoryKind.values) ...[
                        AppChip(
                          label: '${kind.label} (${counts[kind] ?? 0})',
                          selected: _selected.contains(kind),
                          icon: _kindIcon(kind),
                          onTap: (counts[kind] ?? 0) == 0
                              ? null
                              : () => setState(() {
                                  if (!_selected.remove(kind)) {
                                    _selected.add(kind);
                                  }
                                }),
                        ),
                        if (kind != HistoryKind.values.last)
                          const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_connection != null)
                  WifexCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeTrackColor: AppColors.primary,
                      value: _includeConnection,
                      onChanged: (value) =>
                          setState(() => _includeConnection = value),
                      title: const Text(
                        'Incluir contexto da conexão',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        '${_connection!.displaySsid} · '
                        '${_connection!.band} · '
                        '${Formatters.dbm(_connection!.rssi)}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                if (_connection != null) const SizedBox(height: 16),
                if (_error != null) ...[
                  InfoNote(
                    text: _error!,
                    icon: Icons.error_outline_rounded,
                    color: AppColors.danger,
                  ),
                  const SizedBox(height: 14),
                ],
                SectionHeader(
                  title: 'Prévia',
                  subtitle: filtered.isEmpty
                      ? 'Nenhum registro selecionado'
                      : '${filtered.length} registro(s) serão incluídos',
                ),
                if (filtered.isEmpty)
                  const InfoNote(
                    text:
                        'Selecione ao menos um tipo de registro acima para '
                        'gerar o relatório.',
                    icon: Icons.filter_alt_off_rounded,
                    color: AppColors.warning,
                  )
                else
                  WifexCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (final entry in previewEntries) ...[
                          _PreviewRow(entry: entry),
                          if (entry != previewEntries.last)
                            const Divider(height: 1, indent: 46),
                        ],
                        if (filtered.length > 4)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '+ ${filtered.length - 4} registro(s) '
                                'adicional(is)',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _generating || filtered.isEmpty
                        ? null
                        : () => _generate(preview: false),
                    icon: _generating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.ios_share_rounded, size: 18),
                    label: Text(
                      _generating
                          ? 'Gerando PDF...'
                          : 'Gerar e compartilhar PDF',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _generating || filtered.isEmpty
                        ? null
                        : () => _generate(preview: true),
                    icon: const Icon(Icons.print_rounded, size: 18),
                    label: const Text('Visualizar / imprimir'),
                  ),
                ),
                const SizedBox(height: 18),
                const InfoNote(
                  title: 'Privacidade',
                  text:
                      'O relatório é gerado localmente no dispositivo. '
                      'Nenhum dado é enviado a servidores do WIFEX. '
                      'Compartilhe apenas com pessoas autorizadas.',
                  icon: Icons.lock_outline_rounded,
                  color: AppColors.success,
                ),
              ],
            ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 8.5,
              letterSpacing: 1,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.entry});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderSoft),
            ),
            child: Icon(_kindIcon(entry.kind), size: 14, color: AppColors.cyan),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.kind.label} · '
                  '${Formatters.dateTime(entry.createdAt)}',
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _kindIcon(HistoryKind kind) {
  return switch (kind) {
    HistoryKind.scan => Icons.wifi_find_rounded,
    HistoryKind.audit => Icons.shield_rounded,
    HistoryKind.speedTest => Icons.speed_rounded,
    HistoryKind.devices => Icons.devices_rounded,
    HistoryKind.diagnostic => Icons.network_ping_rounded,
    HistoryKind.monitor => Icons.monitor_heart_rounded,
    HistoryKind.report => Icons.picture_as_pdf_rounded,
    HistoryKind.signalMap => Icons.map_rounded,
  };
}
