import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import '../wifi_scanner/wifi_scanner_controller.dart';
import 'channel_analysis.dart';

class ChannelAnalyzerPage extends ConsumerStatefulWidget {
  const ChannelAnalyzerPage({super.key});

  @override
  ConsumerState<ChannelAnalyzerPage> createState() =>
      _ChannelAnalyzerPageState();
}

class _ChannelAnalyzerPageState extends ConsumerState<ChannelAnalyzerPage> {
  String _band = '2.4 GHz';

  @override
  Widget build(BuildContext context) {
    final scanner = ref.watch(wifiScannerProvider);
    final analysis = ChannelAnalysis.analyze(scanner.networks, _band);
    final bands = ['2.4 GHz', '5 GHz', '6 GHz'];

    return ToolPageScaffold(
      title: 'Analisador de canais',
      subtitle: 'Channel Analyzer',
      icon: Icons.bar_chart_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final band in bands) ...[
                AppChip(
                  label: band,
                  selected: _band == band,
                  onTap: () => setState(() => _band = band),
                ),
                const SizedBox(width: 7),
              ],
            ],
          ),
          const SizedBox(height: 14),
          if (scanner.networks.isEmpty)
            EmptyState(
              icon: Icons.bar_chart_rounded,
              title: 'Sem dados de varredura',
              message:
                  'Execute o Wi-Fi Scanner para analisar a distribuição '
                  'dos canais e identificar sobreposição.',
              action: FilledButton.icon(
                onPressed: () =>
                    ref.read(wifiScannerProvider.notifier).refresh(),
                icon: const Icon(Icons.wifi_find_rounded, size: 18),
                label: const Text('Escanear agora'),
              ),
            )
          else ...[
            _RecommendationCard(analysis: analysis),
            const SizedBox(height: 14),
            WifexCard(
              padding: const EdgeInsets.fromLTRB(10, 16, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: SectionHeader(
                      title: 'Ocupação por canal',
                      subtitle:
                          'Interferência estimada a partir de RSSI, largura e '
                          'proximidade espectral',
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 220,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = math.max(
                          constraints.maxWidth,
                          analysis.channels.length * 30.0,
                        );
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: width,
                            child: _ChannelChart(analysis: analysis),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _OccupiedChannels(analysis: analysis),
            const SizedBox(height: 14),
            const InfoNote(
              title: 'Leitura dos dados',
              text:
                  'O Android não fornece um analisador de espectro. A '
                  'interferência exibida é uma estimativa calculada a partir '
                  'das redes visíveis, do RSSI e da largura de canal reportada. '
                  'Redes ocultas ou não detectadas podem alterar o resultado.',
              icon: Icons.science_outlined,
            ),
          ],
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.analysis});

  final ChannelAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final recommended = analysis.recommended;
    return WifexCard(
      gradient: AppColors.heroGradient,
      borderColor: AppColors.cyan.withValues(alpha: 0.3),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.cyan.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.3)),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.cyan,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CANAL RECOMENDADO',
                  style: TextStyle(
                    fontSize: 8.5,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.cyan,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  recommended == null
                      ? 'Sem redes em $_bandLabel'
                      : 'Canal ${recommended.channel} · $_bandLabel',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  recommended == null
                      ? 'Não há redes visíveis nesta banda para comparar.'
                      : '${recommended.overlapCount} AP(s) na área de '
                            'sobreposição · ${analysis.networkCount} redes na banda',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get _bandLabel => analysis.band;
}

class _ChannelChart extends StatelessWidget {
  const _ChannelChart({required this.analysis});

  final ChannelAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final maxY = math.max(analysis.maxScore * 1.18, 0.5);
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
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
              reservedSize: 30,
              interval: maxY / 4,
              getTitlesWidget: (value, meta) {
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    value.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 8,
                      color: AppColors.textMuted,
                    ),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= analysis.channels.length) {
                  return const SizedBox.shrink();
                }
                final occupancy = analysis.channels[index];
                final isRecommended =
                    analysis.recommended?.channel == occupancy.channel;
                final show = analysis.band == '2.4 GHz' ? true : index % 2 == 0;
                if (!show) return const SizedBox.shrink();
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    '${occupancy.channel}',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: isRecommended
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: isRecommended
                          ? AppColors.cyan
                          : AppColors.textMuted,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.surfaceHighest,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final occupancy = analysis.channels[group.x];
              return BarTooltipItem(
                'Canal ${occupancy.channel}\n',
                const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                children: [
                  TextSpan(
                    text: 'Interferência ${rod.toY.toStringAsFixed(2)}\n',
                    style: const TextStyle(
                      fontSize: 9,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  TextSpan(
                    text: '${occupancy.overlapCount} AP(s) sobrepostos',
                    style: const TextStyle(
                      fontSize: 9,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        barGroups: List.generate(analysis.channels.length, (index) {
          final occupancy = analysis.channels[index];
          final ratio = analysis.maxScore <= 0
              ? 0.0
              : occupancy.score / analysis.maxScore;
          final color = Color.lerp(
            AppColors.success,
            AppColors.danger,
            ratio.clamp(0.0, 1.0),
          )!;
          final isRecommended =
              analysis.recommended?.channel == occupancy.channel;
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: occupancy.score,
                width: 13,
                color: color.withValues(alpha: isRecommended ? 1 : 0.72),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
                borderSide: isRecommended
                    ? const BorderSide(color: AppColors.cyan, width: 1.2)
                    : BorderSide.none,
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _OccupiedChannels extends StatelessWidget {
  const _OccupiedChannels({required this.analysis});

  final ChannelAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final occupied =
        analysis.channels
            .where((e) => e.overlapCount > 0)
            .toList(growable: false)
          ..sort((a, b) => b.score.compareTo(a.score));
    return WifexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Canais com sobreposição',
            subtitle: '${occupied.length} canais afetados na banda',
          ),
          if (occupied.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Nenhuma sobreposição detectada nesta banda.',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            )
          else
            for (final occupancy in occupied.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        'CH ${occupancy.channel}',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 5,
                          value: analysis.maxScore <= 0
                              ? 0
                              : (occupancy.score / analysis.maxScore).clamp(
                                  0.0,
                                  1.0,
                                ),
                          backgroundColor: AppColors.surfaceHigh,
                          valueColor: AlwaysStoppedAnimation(
                            Color.lerp(
                              AppColors.success,
                              AppColors.danger,
                              analysis.maxScore <= 0
                                  ? 0
                                  : (occupancy.score / analysis.maxScore).clamp(
                                      0.0,
                                      1.0,
                                    ),
                            )!,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 84,
                      child: Text(
                        '${occupancy.overlapCount} AP(s)',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: AppColors.textMuted,
                        ),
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
