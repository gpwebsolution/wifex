import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dns_client.dart';
import '../../core/services/dns_recon_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class DnsReconPage extends ConsumerStatefulWidget {
  const DnsReconPage({super.key});

  @override
  ConsumerState<DnsReconPage> createState() => _DnsReconPageState();
}

class _DnsReconPageState extends ConsumerState<DnsReconPage> {
  final _formKey = GlobalKey<FormState>();
  final _domainController = TextEditingController(text: 'example.com');
  bool _loading = false;
  DnsReconResult? _result;
  String? _error;

  @override
  void dispose() {
    _domainController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await ref
          .read(dnsReconServiceProvider)
          .recon(_domainController.text.trim());
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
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
    final result = _result;
    return ToolPageScaffold(
      title: 'DNS Recon',
      subtitle: 'Reconhecimento de registros',
      icon: Icons.travel_explore_rounded,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WifexCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _domainController,
                    validator: Validators.validateHost,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Domínio',
                      hintText: 'example.com',
                      prefixIcon: Icon(Icons.language_rounded, size: 19),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _loading ? null : _run,
                      icon: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.radar_rounded, size: 18),
                      label: Text(_loading ? 'Consultando...' : 'Reconhecer'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_error != null) ...[
              InfoNote(
                title: 'Falha no reconhecimento',
                text: _error!,
                color: AppColors.danger,
                icon: Icons.error_outline_rounded,
              ),
              const SizedBox(height: 14),
            ],
            if (result != null) ...[
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'SPF',
                      value: result.hasSpf ? 'Presente' : 'Ausente',
                      icon: Icons.mark_email_read_outlined,
                      accent: result.hasSpf
                          ? AppColors.success
                          : AppColors.warning,
                      footnote: result.hasSpf ? result.spfPolicy : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: 'DMARC',
                      value: result.hasDmarc ? 'Presente' : 'Ausente',
                      icon: Icons.policy_outlined,
                      accent: result.hasDmarc
                          ? AppColors.success
                          : AppColors.warning,
                      footnote: result.hasDmarc ? result.dmarcPolicy : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Registros',
                      value:
                          '${result.records.values.fold<int>(0, (sum, list) => sum + list.length)}',
                      icon: Icons.dns_outlined,
                      accent: AppColors.cyan,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: 'Tempo',
                      value: '${result.durationMs}',
                      unit: 'ms',
                      icon: Icons.timer_outlined,
                      accent: AppColors.info,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final type in const [
                DnsRecordType.a,
                DnsRecordType.aaaa,
                DnsRecordType.mx,
                DnsRecordType.ns,
                DnsRecordType.txt,
                DnsRecordType.cname,
              ])
                if ((result.records[type] ?? const []).isNotEmpty) ...[
                  WifexCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: type.label,
                          subtitle:
                              '${result.records[type]!.length} registro(s)',
                          trailing: StatusPill(
                            label: type.label,
                            color: AppColors.cyan,
                            showDot: false,
                          ),
                        ),
                        for (final value in result.records[type]!)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SelectableText(
                              value,
                              style: const TextStyle(
                                fontSize: 11,
                                height: 1.45,
                                fontFamily: 'monospace',
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              if (result.errors.isNotEmpty)
                InfoNote(
                  title: 'Consultas sem resposta',
                  text: result.errors.entries
                      .map((entry) => '${entry.key.label}: ${entry.value}')
                      .join('\n'),
                  color: AppColors.textMuted,
                  icon: Icons.info_outline_rounded,
                ),
              if (result.spf.isNotEmpty) ...[
                const SizedBox(height: 12),
                _PolicyCard(
                  title: 'SPF',
                  value: result.spf.join('\n'),
                  status: result.spfPolicy,
                  good:
                      result.spfPolicy.contains('hardfail') ||
                      result.spfPolicy.contains('softfail'),
                ),
              ],
              if (result.dmarc.isNotEmpty) ...[
                const SizedBox(height: 10),
                _PolicyCard(
                  title: 'DMARC',
                  value: result.dmarc.join('\n'),
                  status: result.dmarcPolicy,
                  good:
                      result.dmarcPolicy == 'quarantine' ||
                      result.dmarcPolicy == 'reject',
                ),
              ],
              const SizedBox(height: 14),
            ],
            const InfoNote(
              title: 'Reconhecimento passivo',
              text:
                  'Consulta registros públicos via DNS. Não tenta explorar '
                  'serviços nem enumera subdomínios em massa. Use apenas em '
                  'domínios que você administra ou tem autorização para '
                  'testar.',
              icon: Icons.info_outline_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({
    required this.title,
    required this.value,
    required this.status,
    required this.good,
  });

  final String title;
  final String value;
  final String status;
  final bool good;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: '$title · $status',
            subtitle: good ? 'Política restritiva' : 'Revise a política',
            trailing: StatusPill(
              label: good ? 'ok' : 'atenção',
              color: good ? AppColors.success : AppColors.warning,
            ),
          ),
          SelectableText(
            value,
            style: const TextStyle(
              fontSize: 10.5,
              height: 1.5,
              fontFamily: 'monospace',
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
