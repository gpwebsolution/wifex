import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import 'history_controller.dart';

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

enum _HistoryAction { exportJson, exportCsv, clear }

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(historyProvider.notifier).setQuery(value);
    });
  }

  Future<void> _handleAction(_HistoryAction action) async {
    final notifier = ref.read(historyProvider.notifier);
    switch (action) {
      case _HistoryAction.exportJson:
        await notifier.export(asJson: true);
        _showSnack('Exportação JSON iniciada.');
        break;
      case _HistoryAction.exportCsv:
        await notifier.export(asJson: false);
        _showSnack('Exportação CSV iniciada.');
        break;
      case _HistoryAction.clear:
        final confirmed = await _confirmClear();
        if (confirmed) {
          await notifier.clearAll();
          _showSnack('Histórico limpo.');
        }
        break;
    }
  }

  Future<bool> _confirmClear() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Limpar histórico?'),
        content: const Text(
          'Todos os resultados salvos neste dispositivo serão removidos. '
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Limpar',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteEntry(HistoryEntry entry) async {
    final id = entry.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Remover registro?'),
        content: Text(entry.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Remover',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(historyProvider.notifier).deleteEntry(id);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showDetails(HistoryEntry entry) {
    final payload = const JsonEncoder.withIndent('  ').convert(entry.payload);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          minChildSize: 0.3,
          maxChildSize: 0.92,
          builder: (context, controller) {
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  children: [
                    _KindIcon(kind: entry.kind, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${entry.kind.label} · '
                            '${Formatters.dateTime(entry.createdAt)}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                InfoNote(text: entry.subtitle),
                const SizedBox(height: 16),
                const SectionHeader(
                  title: 'Dados registrados',
                  subtitle: 'Conteúdo bruto salvo pelo módulo',
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: SelectableText(
                    payload,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      fontFamily: 'monospace',
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(historyProvider);
    final hasFilters = state.filter != null || state.query.trim().isNotEmpty;

    return ToolPageScaffold(
      title: 'Histórico',
      subtitle: 'Resultados salvos no dispositivo',
      icon: Icons.history_rounded,
      actions: [
        PopupMenuButton<_HistoryAction>(
          tooltip: 'Ações do histórico',
          color: AppColors.surfaceHigh,
          enabled: !state.exporting,
          onSelected: _handleAction,
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _HistoryAction.exportJson,
              enabled: state.entries.isNotEmpty,
              child: const _MenuRow(
                icon: Icons.data_object_rounded,
                label: 'Exportar JSON',
              ),
            ),
            PopupMenuItem(
              value: _HistoryAction.exportCsv,
              enabled: state.entries.isNotEmpty,
              child: const _MenuRow(
                icon: Icons.table_chart_outlined,
                label: 'Exportar CSV',
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: _HistoryAction.clear,
              enabled: state.entries.isNotEmpty,
              child: const _MenuRow(
                icon: Icons.delete_sweep_rounded,
                label: 'Limpar histórico',
                color: AppColors.danger,
              ),
            ),
          ],
          icon: const Icon(Icons.more_vert_rounded),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar por título, subtítulo ou dados',
                border: InputBorder.none,
                icon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpar busca',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _debounce?.cancel();
                          ref.read(historyProvider.notifier).setQuery('');
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AppChip(
                  label: 'Todos',
                  selected: state.filter == null,
                  icon: Icons.all_inclusive_rounded,
                  onTap: () =>
                      ref.read(historyProvider.notifier).setFilter(null),
                ),
                for (final kind in HistoryKind.values) ...[
                  const SizedBox(width: 8),
                  AppChip(
                    label: kind.label,
                    selected: state.filter == kind,
                    icon: _kindIcon(kind),
                    onTap: () =>
                        ref.read(historyProvider.notifier).setFilter(kind),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (state.error != null) ...[
            InfoNote(
              text: state.error!,
              icon: Icons.error_outline_rounded,
              color: AppColors.danger,
            ),
            const SizedBox(height: 14),
          ],
          if (state.loading && state.entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (state.entries.isEmpty)
            EmptyState(
              icon: Icons.history_toggle_off_rounded,
              title: hasFilters
                  ? 'Nenhum resultado para este filtro'
                  : 'Nenhuma atividade salva',
              message: hasFilters
                  ? 'Ajuste a busca ou selecione outro tipo de registro.'
                  : 'Varreduras, auditorias, testes e relatórios aparecem '
                        'aqui automaticamente.',
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: '${state.entries.length} registro(s)',
                  subtitle: state.exporting
                      ? 'Preparando exportação...'
                      : 'Toque para ver os dados completos',
                ),
                for (final entry in state.entries) ...[
                  _HistoryCard(
                    entry: entry,
                    onTap: () => _showDetails(entry),
                    onDelete: () => _deleteEntry(entry),
                  ),
                  const SizedBox(height: 9),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entry,
    required this.onTap,
    required this.onDelete,
  });

  final HistoryEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          _KindIcon(kind: entry.kind, size: 36),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  entry.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${entry.kind.label} · ${Formatters.dateTime(entry.createdAt)}',
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remover',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.kind, this.size = 36});

  final HistoryKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = _kindColor(kind);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Icon(_kindIcon(kind), size: size * 0.46, color: color),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    this.color = AppColors.textPrimary,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(fontSize: 12.5, color: color)),
      ],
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

Color _kindColor(HistoryKind kind) {
  return switch (kind) {
    HistoryKind.scan => AppColors.cyan,
    HistoryKind.audit => AppColors.info,
    HistoryKind.speedTest => AppColors.success,
    HistoryKind.devices => AppColors.cyanSoft,
    HistoryKind.diagnostic => AppColors.warning,
    HistoryKind.monitor => AppColors.danger,
    HistoryKind.report => AppColors.danger,
    HistoryKind.signalMap => AppColors.success,
  };
}
