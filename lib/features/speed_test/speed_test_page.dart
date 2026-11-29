import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/speed_test_result.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import 'speed_test_controller.dart';

class SpeedTestPage extends ConsumerStatefulWidget {
  const SpeedTestPage({super.key});

  @override
  ConsumerState<SpeedTestPage> createState() => _SpeedTestPageState();
}

class _SpeedTestPageState extends ConsumerState<SpeedTestPage> {
  final _serverController = TextEditingController(
    text: AppConstants.defaultSpeedTestServer,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(speedTestControllerProvider.notifier).loadHistory();
    });
  }

  @override
  void dispose() {
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final server = _serverController.text.trim();
    if (server.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o servidor de speed test.')),
      );
      return;
    }
    await ref.read(speedTestControllerProvider.notifier).run(server);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(speedTestControllerProvider);
    final result = state.result;
    final progress = state.progress;

    return ToolPageScaffold(
      title: 'Speed Test',
      subtitle: 'Download, upload, latência e jitter',
      icon: Icons.speed_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _serverController,
                  enabled: !state.running,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Servidor de teste',
                    hintText: 'https://speed.cloudflare.com',
                    prefixIcon: Icon(Icons.dns_outlined, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: state.running ? null : _start,
                        icon: state.running
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.play_arrow_rounded, size: 20),
                        label: Text(
                          state.running
                              ? 'Teste em andamento'
                              : 'Iniciar teste',
                        ),
                      ),
                    ),
                    if (state.running) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () => ref
                            .read(speedTestControllerProvider.notifier)
                            .cancel(),
                        child: const Text('Cancelar'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'O teste consome dados móveis ou Wi-Fi. O WIFEX usa '
                  'endpoints compatíveis com Cloudflare e não envia conteúdo '
                  'pessoal. Resultados variam com congestionamento, distância '
                  'e desempenho do servidor.',
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.45,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (state.error != null) ...[
            const SizedBox(height: 12),
            InfoNote(
              title: 'Teste não concluído',
              text: state.error!,
              icon: Icons.error_outline_rounded,
              color: AppColors.danger,
            ),
          ],
          if (state.running) ...[
            const SizedBox(height: 16),
            _LiveProgressCard(progress: progress),
          ],
          if (!state.running && result == null) ...[
            const SizedBox(height: 18),
            const EmptyState(
              icon: Icons.speed_rounded,
              title: 'Pronto para medir',
              message:
                  'Inicie o teste para medir download, upload, latência, '
                  'jitter e perda de pacotes. O resultado é salvo no histórico '
                  'e fica disponível para relatórios.',
              compact: true,
            ),
          ],
          if (!state.running && result != null) ...[
            const SizedBox(height: 16),
            _ResultHero(result: result),
            const SizedBox(height: 12),
            _ResultMetrics(result: result),
            if (result.downloadSamples.isNotEmpty ||
                result.uploadSamples.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SamplesChart(result: result),
            ],
            const SizedBox(height: 12),
            WifexCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  MetricRow(
                    label: 'Servidor',
                    value: result.server,
                    icon: Icons.dns_outlined,
                  ),
                  MetricRow(
                    label: 'Localização',
                    value: result.serverLocation ?? 'Não informada',
                    icon: Icons.place_outlined,
                  ),
                  MetricRow(
                    label: 'Duração',
                    value: Formatters.compactDuration(
                      Duration(milliseconds: result.durationMs),
                    ),
                    icon: Icons.timer_outlined,
                  ),
                  MetricRow(
                    label: 'Executado em',
                    value: Formatters.dateTime(result.createdAt),
                    icon: Icons.schedule_rounded,
                    showDivider: false,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          SectionHeader(
            title: 'Histórico de testes',
            subtitle: 'Últimos resultados salvos no dispositivo',
            trailing: state.historyLoading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
          ),
          if (state.history.isEmpty)
            const InfoNote(
              text:
                  'Nenhum speed test salvo. Execute o primeiro teste para '
                  'comparar o desempenho ao longo do tempo.',
              icon: Icons.history_rounded,
            )
          else
            WifexCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (
                    var index = 0;
                    index < state.history.length;
                    index++
                  ) ...[
                    _HistoryRow(result: state.history[index]),
                    if (index < state.history.length - 1)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 16),
          const InfoNote(
            title: 'Metodologia',
            text:
                'Latência: 8 requisições pequenas com medição de tempo total. '
                'Download: transferência de ${AppConstants.speedTestDownloadBytes ~/ 1000000} MB em '
                'streaming. Upload: envio de '
                '${AppConstants.speedTestUploadBytes ~/ 1000000} MB em bloco. '
                'O cálculo usa bytes recebidos e tempo de parede; '
                'buffers e compressão do servidor podem afetar o resultado.',
            icon: Icons.science_outlined,
          ),
        ],
      ),
    );
  }
}

class _LiveProgressCard extends StatelessWidget {
  const _LiveProgressCard({required this.progress});

  final SpeedTestProgress? progress;

  @override
  Widget build(BuildContext context) {
    final phase = progress?.phase ?? SpeedTestPhase.meta;
    final fraction = (progress?.fraction ?? 0).clamp(0.0, 1.0);
    return WifexCard(
      gradient: AppColors.heroGradient,
      borderColor: AppColors.primary.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  progress?.message ?? 'Preparando teste',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${(fraction * 100).round()}%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.cyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: phase == SpeedTestPhase.finished ? 1 : fraction,
              minHeight: 6,
              backgroundColor: AppColors.surfaceHigh,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _LiveMetric(
                label: 'Atual',
                value: Formatters.mbps(progress?.currentMbps),
                color: AppColors.cyan,
              ),
              _LiveMetric(
                label: 'Download',
                value: Formatters.mbps(progress?.downloadMbps),
                color: AppColors.success,
              ),
              _LiveMetric(
                label: 'Upload',
                value: Formatters.mbps(progress?.uploadMbps),
                color: AppColors.info,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PhaseStrip(phase: phase),
        ],
      ),
    );
  }
}

class _LiveMetric extends StatelessWidget {
  const _LiveMetric({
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
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

class _PhaseStrip extends StatelessWidget {
  const _PhaseStrip({required this.phase});

  final SpeedTestPhase phase;

  static const _phases = [
    (SpeedTestPhase.latency, 'Latência'),
    (SpeedTestPhase.download, 'Download'),
    (SpeedTestPhase.upload, 'Upload'),
    (SpeedTestPhase.finished, 'Concluído'),
  ];

  int get _index {
    switch (phase) {
      case SpeedTestPhase.idle:
      case SpeedTestPhase.meta:
        return 0;
      case SpeedTestPhase.latency:
        return 0;
      case SpeedTestPhase.download:
        return 1;
      case SpeedTestPhase.upload:
        return 2;
      case SpeedTestPhase.finished:
        return 3;
      case SpeedTestPhase.error:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < _phases.length; index++) ...[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: index <= _index
                        ? AppColors.cyan
                        : AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _phases[index].$2,
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: index <= _index
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: index <= _index
                        ? AppColors.textSecondary
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (index < _phases.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }
}

class _ResultHero extends StatelessWidget {
  const _ResultHero({required this.result});

  final SpeedTestResult result;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      gradient: AppColors.heroGradient,
      borderColor: AppColors.primary.withValues(alpha: 0.3),
      glow: true,
      child: Row(
        children: [
          Expanded(
            child: _BigSpeed(
              label: 'Download',
              value: result.downloadMbps,
              icon: Icons.south_rounded,
              color: AppColors.success,
            ),
          ),
          Container(width: 1, height: 74, color: AppColors.border),
          Expanded(
            child: _BigSpeed(
              label: 'Upload',
              value: result.uploadMbps,
              icon: Icons.north_rounded,
              color: AppColors.info,
              alignEnd: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _BigSpeed extends StatelessWidget {
  const _BigSpeed({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.alignEnd = false,
  });

  final String label;
  final double value;
  final IconData icon;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) {
        return Column(
          crossAxisAlignment: alignEnd
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 5),
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 8.5,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              animated.toStringAsFixed(1),
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
                height: 1,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Mbps',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ResultMetrics extends StatelessWidget {
  const _ResultMetrics({required this.result});

  final SpeedTestResult result;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: StatTile(
            label: 'Ping',
            value: result.pingMs.toStringAsFixed(0),
            unit: 'ms',
            icon: Icons.network_ping_rounded,
            accent: AppColors.cyan,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: StatTile(
            label: 'Jitter',
            value: result.jitterMs.toStringAsFixed(1),
            unit: 'ms',
            icon: Icons.waves_rounded,
            accent: AppColors.info,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: StatTile(
            label: 'Perda',
            value: result.lossPercent.toStringAsFixed(1),
            unit: '%',
            icon: Icons.warning_amber_rounded,
            accent: result.lossPercent > 0
                ? AppColors.warning
                : AppColors.success,
          ),
        ),
      ],
    );
  }
}

class _SamplesChart extends StatelessWidget {
  const _SamplesChart({required this.result});

  final SpeedTestResult result;

  @override
  Widget build(BuildContext context) {
    final download = result.downloadSamples;
    final upload = result.uploadSamples;
    final maxLength = math.max(download.length, upload.length);
    final maxValue = [
      ...download,
      ...upload,
    ].fold<double>(1, (max, value) => math.max(max, value));
    final maxY = maxValue * 1.2;

    List<FlSpot> spots(List<double> values) => [
      for (var index = 0; index < values.length; index++)
        FlSpot(index.toDouble(), values[index]),
    ];

    return WifexCard(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: SectionHeader(
              title: 'Amostras de transferência',
              subtitle: 'Mbps medidos durante o teste',
            ),
          ),
          Row(
            children: [
              _Legend(color: AppColors.success, label: 'Download'),
              const SizedBox(width: 12),
              _Legend(color: AppColors.info, label: 'Upload'),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 170,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: math.max(maxLength - 1, 1).toDouble(),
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
                  if (download.isNotEmpty)
                    LineChartBarData(
                      spots: spots(download),
                      isCurved: true,
                      curveSmoothness: 0.18,
                      color: AppColors.success,
                      barWidth: 2,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.success.withValues(alpha: 0.18),
                            AppColors.success.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  if (upload.isNotEmpty)
                    LineChartBarData(
                      spots: spots(upload),
                      isCurved: true,
                      curveSmoothness: 0.18,
                      color: AppColors.info,
                      barWidth: 2,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.info.withValues(alpha: 0.12),
                            AppColors.info.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.result});

  final SpeedTestResult result;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.22),
              ),
            ),
            child: const Icon(
              Icons.speed_rounded,
              size: 16,
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '↓ ${result.downloadMbps.toStringAsFixed(1)} · '
                  '↑ ${result.uploadMbps.toStringAsFixed(1)} Mbps',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${result.pingMs.toStringAsFixed(0)} ms · '
                  '${result.serverLocation ?? result.server}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            Formatters.dateTime(result.createdAt),
            style: const TextStyle(fontSize: 8.5, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
