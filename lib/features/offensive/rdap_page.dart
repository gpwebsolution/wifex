import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/rdap_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class RdapPage extends ConsumerStatefulWidget {
  const RdapPage({super.key});

  @override
  ConsumerState<RdapPage> createState() => _RdapPageState();
}

class _RdapPageState extends ConsumerState<RdapPage> {
  final _controller = TextEditingController(text: 'example.com');
  bool _loading = false;
  RdapResult? _result;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _result = null;
    });
    final result = await ref.read(rdapServiceProvider).lookup(_controller.text);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ToolPageScaffold(
      title: 'RDAP / WHOIS',
      subtitle: 'Registro de domínio e IP',
      icon: Icons.public_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            child: Column(
              children: [
                TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _loading ? null : _run(),
                  decoration: const InputDecoration(
                    labelText: 'Domínio ou IP',
                    hintText: 'example.com · 8.8.8.8',
                    prefixIcon: Icon(Icons.travel_explore_rounded, size: 19),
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
                        : const Icon(Icons.search_rounded, size: 18),
                    label: Text(_loading ? 'Consultando...' : 'Consultar RDAP'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (result != null) ...[
            if (result.error != null)
              InfoNote(
                title: 'Consulta sem resultado',
                text: result.error!,
                color: AppColors.warning,
                icon: Icons.info_outline_rounded,
              )
            else ...[
              WifexCard(
                gradient: AppColors.heroGradient,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: result.name ?? result.query,
                      subtitle: 'Tipo: ${result.kind.toUpperCase()}',
                      trailing: StatusPill(
                        label: result.kind,
                        color: result.kind == 'ip'
                            ? AppColors.cyan
                            : AppColors.primary,
                        showDot: false,
                      ),
                    ),
                    MetricRow(
                      label: 'Handle',
                      value: result.handle ?? '—',
                      icon: Icons.confirmation_number_outlined,
                    ),
                    MetricRow(
                      label: 'Registrar',
                      value: result.registrar ?? '—',
                      icon: Icons.storefront_outlined,
                    ),
                    MetricRow(
                      label: 'Abuso',
                      value: result.abuseEmail ?? '—',
                      icon: Icons.report_outlined,
                    ),
                    if (result.kind == 'ip') ...[
                      MetricRow(
                        label: 'Faixa',
                        value: result.startAddress == null
                            ? '—'
                            : '${result.startAddress} – ${result.endAddress ?? '?'}',
                        icon: Icons.linear_scale_rounded,
                      ),
                      MetricRow(
                        label: 'Versão / país',
                        value:
                            '${result.ipVersion ?? '—'} · '
                            '${result.country ?? '—'}',
                        icon: Icons.flag_outlined,
                      ),
                    ],
                    MetricRow(
                      label: 'DNSSEC',
                      value: result.secureDns == null
                          ? 'Não informado'
                          : result.secureDns!
                          ? 'Assinado'
                          : 'Não assinado',
                      icon: Icons.enhanced_encryption_outlined,
                      valueColor: result.secureDns == true
                          ? AppColors.success
                          : result.secureDns == false
                          ? AppColors.warning
                          : null,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              if (result.status.isNotEmpty) ...[
                const SizedBox(height: 12),
                WifexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        title: 'Status',
                        subtitle: 'Estado no registro',
                      ),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final status in result.status)
                            AppChip(
                              label: status,
                              selected: true,
                              accent: AppColors.cyan,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (result.events.isNotEmpty) ...[
                const SizedBox(height: 12),
                WifexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        title: 'Eventos',
                        subtitle: 'Criação, atualização e expiração',
                      ),
                      for (final event in result.events)
                        MetricRow(
                          label: event.action,
                          value: _eventDate(event.date),
                          icon: Icons.event_outlined,
                        ),
                    ],
                  ),
                ),
              ],
              if (result.nameservers.isNotEmpty) ...[
                const SizedBox(height: 12),
                WifexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: 'Nameservers',
                        subtitle: '${result.nameservers.length} servidor(es)',
                      ),
                      for (final nameserver in result.nameservers)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: SelectableText(
                            nameserver,
                            style: const TextStyle(
                              fontSize: 11,
                              fontFamily: 'monospace',
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: 14),
          ],
          const InfoNote(
            title: 'Registro público',
            text:
                'RDAP é o sucessor estruturado do WHOIS. Os dados vêm do '
                'registro autoritativo e podem estar parcialmente ocultos por '
                'políticas de privacidade. Use apenas para fins legítimos.',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }

  String _eventDate(String value) {
    final parsed = DateTime.tryParse(value);
    return parsed == null ? value : Formatters.dateTime(parsed);
  }
}
