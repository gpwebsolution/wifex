import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/network_models.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class TraceroutePage extends ConsumerStatefulWidget {
  const TraceroutePage({super.key});

  @override
  ConsumerState<TraceroutePage> createState() => _TraceroutePageState();
}

class _TraceroutePageState extends ConsumerState<TraceroutePage> {
  final _formKey = GlobalKey<FormState>();
  final _hostController = TextEditingController(text: '1.1.1.1');
  int _maxHops = 20;
  bool _loading = false;
  TracerouteReport? _report;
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
          .traceroute(host, maxHops: _maxHops);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
        _error = report.error;
      });
      if (report.hops.isNotEmpty) {
        await ref
            .read(databaseProvider)
            .insertHistory(
              HistoryEntry(
                kind: HistoryKind.diagnostic,
                title: 'Traceroute · $host',
                subtitle:
                    '${report.hops.length} saltos · '
                    '${report.reached ? 'destino alcançado' : 'incompleto'}',
                payload: {
                  'host': report.host,
                  'reached': report.reached,
                  'durationMs': report.durationMs,
                  'hops': report.hops
                      .map(
                        (hop) => {
                          'hop': hop.hop,
                          'address': hop.address,
                          'rttMs': hop.rttMs,
                          'timedOut': hop.timedOut,
                        },
                      )
                      .toList(),
                },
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
      title: 'Traceroute',
      subtitle: 'Rota ICMP por TTL',
      icon: Icons.route_rounded,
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
                    decoration: const InputDecoration(
                      labelText: 'Destino',
                      hintText: 'Host ou endereço IP',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _maxHops,
                          decoration: const InputDecoration(
                            labelText: 'Máximo de saltos',
                          ),
                          items: const [10, 15, 20, 25, 30]
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text('$value saltos'),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: _loading
                              ? null
                              : (value) {
                                  if (value != null) {
                                    setState(() => _maxHops = value);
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
                              : const Text('Executar'),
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
                title: 'Falha no traceroute',
                text: _error!,
                color: AppColors.danger,
                icon: Icons.error_outline_rounded,
              ),
              const SizedBox(height: 14),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(strokeWidth: 2),
                      SizedBox(height: 12),
                      Text(
                        'Testando TTLs... isso pode levar alguns segundos.',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (report != null && !_loading) ...[
              WifexCard(
                gradient: AppColors.heroGradient,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                child: Row(
                  children: [
                    Icon(
                      report.reached
                          ? Icons.check_circle_rounded
                          : Icons.info_rounded,
                      color: report.reached
                          ? AppColors.success
                          : AppColors.warning,
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.reached
                                ? 'Destino alcançado'
                                : 'Destino não confirmado',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${report.hops.length} saltos · '
                            '${Formatters.compactDuration(Duration(milliseconds: report.durationMs ?? 0))}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (report.hops.isEmpty)
                const EmptyState(
                  icon: Icons.route_rounded,
                  title: 'Sem saltos registrados',
                  message:
                      'O destino pode bloquear ICMP ou não responder a '
                      'TTL expirado.',
                  compact: true,
                )
              else
                WifexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        title: 'Caminho percorrido',
                        subtitle: 'Latência por salto',
                      ),
                      ..._buildHops(report),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 14),
            const InfoNote(
              title: 'Técnica utilizada',
              text:
                  'O traceroute do WIFEX usa ping ICMP com TTL incremental '
                  'através do binário do sistema Android. Saltos que não '
                  'respondem aparecem como "*". O caminho pode variar entre '
                  'execuções por balanceamento de carga.',
              icon: Icons.alt_route_rounded,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildHops(TracerouteReport report) {
    final maxRtt = report.hops
        .map((hop) => hop.rttMs ?? 0)
        .fold<double>(1, (previous, value) => math.max(previous, value));
    return report.hops
        .map((hop) {
          final ratio = hop.rttMs == null
              ? 0.0
              : (hop.rttMs! / maxRtt).clamp(0.0, 1.0);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHigh,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    '${hop.hop}',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.cyan,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hop.address ?? '* * *',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: hop.address == null
                              ? AppColors.textMuted
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 3,
                          backgroundColor: AppColors.surfaceHigh,
                          valueColor: AlwaysStoppedAnimation(
                            hop.rttMs == null
                                ? AppColors.textMuted
                                : AppColors.cyan,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 62,
                  child: Text(
                    hop.rttMs == null
                        ? 'timeout'
                        : Formatters.ms(hop.rttMs, decimals: 1),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: hop.rttMs == null
                          ? AppColors.textMuted
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          );
        })
        .toList(growable: false);
  }
}
