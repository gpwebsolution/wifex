import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/signal_indicator.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import 'monitor_controller.dart';

class MonitorPage extends ConsumerStatefulWidget {
  const MonitorPage({super.key});

  @override
  ConsumerState<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends ConsumerState<MonitorPage> {
  final _targetController = TextEditingController(text: '1.1.1.1');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gateway = ref.read(connectionProvider).value?.gateway;
      if (gateway != null && gateway.isNotEmpty) {
        _targetController.text = gateway;
        ref.read(monitorProvider.notifier).setTarget(gateway);
      }
    });
  }

  @override
  void dispose() {
    if (ref.read(monitorProvider).running) {
      ref.read(monitorProvider.notifier).stop();
    }
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final controller = ref.read(monitorProvider.notifier);
    if (ref.read(monitorProvider).running) {
      await controller.stop();
      return;
    }
    final target = _targetController.text.trim();
    if (target.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o host a monitorar.')),
      );
      return;
    }
    await controller.start(target: target);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(monitorProvider);
    final last = state.last;
    final startedAt = state.startedAt;

    return ToolPageScaffold(
      title: 'Network Monitor',
      subtitle: 'Latência e disponibilidade em série temporal',
      icon: Icons.monitor_heart_outlined,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: StatusPill(
            label: state.running ? 'Monitorando' : 'Parado',
            color: state.running ? AppColors.success : AppColors.textMuted,
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            child: Column(
              children: [
                TextField(
                  controller: _targetController,
                  enabled: !state.running,
                  onChanged: (value) =>
                      ref.read(monitorProvider.notifier).setTarget(value),
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Host monitorado',
                    hintText: 'Gateway, 1.1.1.1 ou domínio',
                    prefixIcon: Icon(Icons.my_location_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text(
                      'INTERVALO',
                      style: TextStyle(
                        fontSize: 8.5,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    for (final seconds in const [3, 5, 10, 30]) ...[
                      AppChip(
                        label: '${seconds}s',
                        selected: state.intervalSeconds == seconds,
                        onTap: state.running
                            ? null
                            : () => ref
                                  .read(monitorProvider.notifier)
                                  .setInterval(seconds),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _toggle,
                        style: state.running
                            ? FilledButton.styleFrom(
                                backgroundColor: AppColors.danger,
                              )
                            : null,
                        icon: Icon(
                          state.running
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                        label: Text(
                          state.running ? 'Parar monitoramento' : 'Iniciar',
                        ),
                      ),
                    ),
                    if (!state.running && state.samples.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () =>
                            ref.read(monitorProvider.notifier).clear(),
                        child: const Text('Limpar'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (state.error != null) ...[
            const SizedBox(height: 12),
            InfoNote(
              title: 'Monitoramento',
              text: state.error!,
              icon: Icons.error_outline_rounded,
              color: AppColors.danger,
            ),
          ],
          const SizedBox(height: 14),
          WifexCard(
            gradient: AppColors.heroGradient,
            borderColor: AppColors.primary.withValues(alpha: 0.28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SignalDot(rssi: last?.rssi, size: 9),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        last?.ssid?.isNotEmpty == true
                            ? last!.ssid!
                            : state.target.isEmpty
                            ? 'Host não definido'
                            : state.target,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (startedAt != null)
                      Text(
                        Formatters.compactDuration(
                          DateTime.now().difference(startedAt),
                        ),
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      last?.latencyMs == null
                          ? '—'
                          : last!.latencyMs!.toStringAsFixed(0),
                      style: TextStyle(
                        fontSize: 40,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        color: last == null
                            ? AppColors.textMuted
                            : last.online
                            ? AppColors.cyan
                            : AppColors.danger,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 5),
                      child: Text(
                        'ms',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          last == null
                              ? 'Aguardando'
                              : last.online
                              ? 'Online'
                              : 'Offline',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: last == null
                                ? AppColors.textMuted
                                : last.online
                                ? AppColors.success
                                : AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          last == null
                              ? 'Sem amostras'
                              : Formatters.time(last.time),
                          style: const TextStyle(
                            fontSize: 9,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _HeroMetric(
                      label: 'Uptime',
                      value: '${state.uptimePercent.toStringAsFixed(1)}%',
                      color: AppColors.success,
                    ),
                    _HeroMetric(
                      label: 'Perda',
                      value: '${state.lossPercent.toStringAsFixed(1)}%',
                      color: state.lossPercent > 0
                          ? AppColors.warning
                          : AppColors.success,
                    ),
                    _HeroMetric(
                      label: 'Amostras',
                      value: '${state.samples.length}',
                      color: AppColors.cyan,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Média',
                  value: state.avgLatency == null
                      ? '—'
                      : state.avgLatency!.toStringAsFixed(0),
                  unit: 'ms',
                  icon: Icons.timeline_rounded,
                  accent: AppColors.cyan,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Jitter',
                  value: state.jitter == null
                      ? '—'
                      : state.jitter!.toStringAsFixed(1),
                  unit: 'ms',
                  icon: Icons.waves_rounded,
                  accent: AppColors.info,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Pior',
                  value: state.maxLatency == null
                      ? '—'
                      : state.maxLatency!.toStringAsFixed(0),
                  unit: 'ms',
                  icon: Icons.arrow_upward_rounded,
                  accent: AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Série temporal',
            subtitle: 'Latência das respostas bem-sucedidas',
          ),
          WifexCard(
            padding: const EdgeInsets.fromLTRB(10, 18, 14, 10),
            child: state.latencies.isEmpty
                ? const SizedBox(
                    height: 150,
                    child: Center(
                      child: Text(
                        'Aguardando amostras...',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  )
                : SizedBox(height: 170, child: _LatencyChart(state: state)),
          ),
          const SizedBox(height: 16),
          SectionHeader(
            title: 'Amostras recentes',
            subtitle:
                'Últimas ${math.min(state.samples.length, 12)} '
                'medições',
          ),
          if (state.samples.isEmpty)
            const InfoNote(
              text:
                  'Inicie o monitoramento para registrar latência, perda e '
                  'mudanças de rede. Cada amostra usa um ping ICMP nativo '
                  'quando disponível.',
              icon: Icons.monitor_heart_outlined,
            )
          else
            WifexCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final sample in state.samples.reversed.take(12))
                    _SampleRow(sample: sample),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const InfoNote(
            title: 'Sobre o monitoramento',
            text:
                'O WIFEX usa o ping nativo do Android quando o sistema '
                'permite ICMP; caso contrário, a medição pode usar uma conexão '
                'TCP. O intervalo mínimo é de 3 segundos para reduzir consumo '
                'de bateria e tráfego. O histórico é salvo apenas ao parar o '
                'monitoramento.',
            icon: Icons.battery_saver_outlined,
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 8,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _LatencyChart extends StatelessWidget {
  const _LatencyChart({required this.state});

  final MonitorState state;

  @override
  Widget build(BuildContext context) {
    final values = state.latencies;
    final maxValue = values.fold<double>(
      1,
      (max, value) => math.max(max, value),
    );
    final maxY = maxValue * 1.2;
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(values.length - 1, 1).toDouble(),
        minY: 0,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 4,
          getDrawingHorizontalLine: (value) => FlLine(
            color: AppColors.border.withValues(alpha: 0.6),
            strokeWidth: 0.7,
            dashArray: [4, 4],
          ),
        ),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var index = 0; index < values.length; index++)
                FlSpot(index.toDouble(), values[index]),
            ],
            isCurved: true,
            curveSmoothness: 0.2,
            color: AppColors.cyan,
            barWidth: 2,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.cyan.withValues(alpha: 0.18),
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

class _SampleRow extends StatelessWidget {
  const _SampleRow({required this.sample});

  final MonitorSample sample;

  @override
  Widget build(BuildContext context) {
    final color = sample.online ? AppColors.success : AppColors.danger;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 5),
              ],
            ),
          ),
          const SizedBox(width: 9),
          SizedBox(
            width: 56,
            child: Text(
              Formatters.time(sample.time),
              style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              sample.online
                  ? Formatters.ms(sample.latencyMs)
                  : sample.error ?? 'Sem resposta',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: sample.online
                    ? AppColors.textPrimary
                    : AppColors.textMuted,
              ),
            ),
          ),
          if (sample.rssi != null) ...[
            const SizedBox(width: 8),
            SignalBars(rssi: sample.rssi),
            const SizedBox(width: 4),
            Text(
              '${sample.rssi}',
              style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}
