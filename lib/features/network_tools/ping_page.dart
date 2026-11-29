import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/network_models.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class PingPage extends ConsumerStatefulWidget {
  const PingPage({super.key});

  @override
  ConsumerState<PingPage> createState() => _PingPageState();
}

class _PingPageState extends ConsumerState<PingPage> {
  final _formKey = GlobalKey<FormState>();
  final _hostController = TextEditingController(text: '1.1.1.1');
  int _count = 4;
  bool _loading = false;
  PingReport? _report;
  String? _error;

  @override
  void dispose() {
    _hostController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final host = _hostController.text.trim();
    setState(() {
      _loading = true;
      _error = null;
      _report = null;
    });
    try {
      final report = await ref
          .read(wifiRepositoryProvider)
          .ping(host, count: _count);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
        _error = report.error;
      });
      if (report.success) {
        await ref
            .read(databaseProvider)
            .insertHistory(
              HistoryEntry(
                kind: HistoryKind.diagnostic,
                title: 'Ping · $host',
                subtitle:
                    '${report.received}/${report.transmitted} respostas · '
                    '${Formatters.ms(report.avgMs)}',
                payload: report.toJson(),
                createdAt: DateTime.now(),
              ),
            );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return ToolPageScaffold(
      title: 'Ping',
      subtitle: 'ICMP · latência e perda',
      icon: Icons.network_ping_rounded,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WifexCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _hostController,
                    validator: Validators.validateHost,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: 'Host ou endereço IP',
                      hintText: '1.1.1.1 ou gateway',
                      suffixIcon: IconButton(
                        tooltip: 'Usar gateway',
                        icon: const Icon(Icons.router_outlined, size: 18),
                        onPressed: () {
                          final gateway = ref
                              .read(connectionProvider)
                              .value
                              ?.gateway;
                          if (gateway != null) {
                            _hostController.text = gateway;
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _count,
                          decoration: const InputDecoration(
                            labelText: 'Pacotes',
                          ),
                          items: const [4, 8, 12, 16, 24, 30]
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text('$value pacotes'),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: _loading
                              ? null
                              : (value) {
                                  if (value != null) {
                                    setState(() => _count = value);
                                  }
                                },
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 54,
                        child: FilledButton(
                          onPressed: _loading ? null : _run,
                          child: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 16),
                                  child: Text('Executar'),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_error != null) ...[
              InfoNote(
                title: 'Falha no ping',
                text: _error!,
                color: AppColors.danger,
                icon: Icons.error_outline_rounded,
              ),
              const SizedBox(height: 14),
            ],
            if (report != null && report.success) ...[
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Média',
                      value: report.avgMs?.toStringAsFixed(1) ?? '—',
                      unit: 'ms',
                      icon: Icons.timer_outlined,
                      accent: AppColors.cyan,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: 'Jitter',
                      value: report.jitterMs?.toStringAsFixed(1) ?? '—',
                      unit: 'ms',
                      icon: Icons.multiline_chart_rounded,
                      accent: AppColors.info,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Perda',
                      value: report.lossPercent.toStringAsFixed(0),
                      unit: '%',
                      icon: Icons.signal_wifi_statusbar_connected_no_internet_4,
                      accent: report.lossPercent > 0
                          ? AppColors.danger
                          : AppColors.success,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: 'Min / Máx',
                      value:
                          '${report.minMs?.toStringAsFixed(1) ?? '—'} / '
                          '${report.maxMs?.toStringAsFixed(1) ?? '—'}',
                      unit: 'ms',
                      icon: Icons.swap_vert_rounded,
                      accent: AppColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              WifexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Latência por pacote',
                      subtitle:
                          '${report.received} de ${report.transmitted} respostas',
                    ),
                    SizedBox(height: 190, child: _PingChart(report: report)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              WifexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Amostras'),
                    for (var index = 0; index < report.samples.length; index++)
                      MetricRow(
                        label: 'Pacote ${index + 1}',
                        value: Formatters.ms(
                          report.samples[index],
                          decimals: 1,
                        ),
                        icon: Icons.arrow_right_rounded,
                        showDivider: index < report.samples.length - 1,
                      ),
                    if (report.samples.isEmpty)
                      const Text(
                        'Nenhuma amostra recebida.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            const InfoNote(
              title: 'Como o ping funciona',
              text:
                  'O WIFEX executa o binário ping do Android e faz o parsing '
                  'das respostas ICMP. Alguns roteadores e redes bloqueiam '
                  'ICMP; nesse caso o host pode estar ativo mesmo com 100% de '
                  'perda.',
              icon: Icons.info_outline_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class _PingChart extends StatelessWidget {
  const _PingChart({required this.report});

  final PingReport report;

  @override
  Widget build(BuildContext context) {
    final samples = report.samples;
    if (samples.isEmpty) {
      return const Center(
        child: Text(
          'Sem amostras para exibir',
          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      );
    }
    final maxValue = samples.reduce(math.max) * 1.3 + 5;
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (samples.length - 1).toDouble(),
        minY: 0,
        maxY: maxValue,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: math.max(maxValue / 4, 1),
          getDrawingHorizontalLine: (value) => FlLine(
            color: AppColors.border.withValues(alpha: 0.6),
            strokeWidth: 0.7,
            dashArray: [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: math.max(maxValue / 4, 1),
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                space: 5,
                child: Text(
                  value.toStringAsFixed(0),
                  style: const TextStyle(
                    fontSize: 8,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: math.max((samples.length / 6).ceilToDouble(), 1),
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                space: 5,
                child: Text(
                  '#${value.toInt() + 1}',
                  style: const TextStyle(
                    fontSize: 8,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.surfaceHighest,
            getTooltipItems: (spots) => spots
                .map(
                  (spot) => LineTooltipItem(
                    '${spot.y.toStringAsFixed(1)} ms',
                    const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                )
                .toList(growable: false),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: List.generate(
              samples.length,
              (index) => FlSpot(index.toDouble(), samples[index]),
            ),
            isCurved: true,
            curveSmoothness: 0.25,
            color: AppColors.cyan,
            barWidth: 2.2,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: samples.length <= 16,
              getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                radius: 2.5,
                color: AppColors.cyan,
                strokeWidth: 1.5,
                strokeColor: AppColors.surface,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.cyan.withValues(alpha: 0.22),
                  AppColors.cyan.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
