import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/security_headers_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class SecurityHeadersPage extends ConsumerStatefulWidget {
  const SecurityHeadersPage({super.key});

  @override
  ConsumerState<SecurityHeadersPage> createState() =>
      _SecurityHeadersPageState();
}

class _SecurityHeadersPageState extends ConsumerState<SecurityHeadersPage> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController(text: 'https://example.com');
  bool _loading = false;
  SecurityHeadersReport? _report;
  String? _error;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _report = null;
      _error = null;
    });
    final result = await ref
        .read(httpServiceProvider)
        .testUrl(_urlController.text.trim(), method: 'GET');
    if (!mounted) return;
    if (result.error != null) {
      setState(() {
        _loading = false;
        _error = result.error;
      });
      return;
    }
    setState(() {
      _loading = false;
      _report = SecurityHeadersAuditor.audit(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return ToolPageScaffold(
      title: 'Security Headers',
      subtitle: 'Auditoria de cabeçalhos HTTP',
      icon: Icons.shield_outlined,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WifexCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _urlController,
                    validator: Validators.validateUrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL',
                      hintText: 'https://example.com',
                      prefixIcon: Icon(Icons.link_rounded, size: 19),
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
                          : const Icon(Icons.fact_check_outlined, size: 18),
                      label: Text(_loading ? 'Auditando...' : 'Auditar'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_error != null) ...[
              InfoNote(
                title: 'Falha na requisição',
                text: _error!,
                color: AppColors.danger,
                icon: Icons.error_outline_rounded,
              ),
              const SizedBox(height: 14),
            ],
            if (report != null) ...[
              WifexCard(
                gradient: AppColors.heroGradient,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: _gradeColor(report.grade)
                                .withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _gradeColor(report.grade)
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              report.grade,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: _gradeColor(report.grade),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${report.score}/100',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                report.finalUrl,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label: 'HTTP ${report.statusCode}',
                          color: report.statusCode < 400
                              ? AppColors.success
                              : AppColors.warning,
                          showDot: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    MetricRow(
                      label: 'URL solicitada',
                      value: report.url,
                      icon: Icons.link_rounded,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              WifexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(
                      title: 'Achados',
                      subtitle: 'Cada cabeçalho é avaliado individualmente',
                    ),
                    for (final finding in report.findings)
                      _FindingTile(finding: finding),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            const InfoNote(
              title: 'Somente leitura',
              text:
                  'A auditoria faz uma requisição GET e analisa os '
                  'cabeçalhos de resposta. Não testa exploração nem altera o '
                  'servidor. Resultados variam conforme CDN, proxy e WAF.',
              icon: Icons.info_outline_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Color _gradeColor(String grade) {
    switch (grade) {
      case 'A':
        return AppColors.success;
      case 'B':
        return AppColors.cyan;
      case 'C':
        return AppColors.warning;
      case 'D':
        return const Color(0xFFFF7043);
      default:
        return AppColors.danger;
    }
  }
}

class _FindingTile extends StatelessWidget {
  const _FindingTile({required this.finding});

  final HeaderFinding finding;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(finding.status);
    final icon = switch (finding.status) {
      HeaderStatus.pass => Icons.check_circle_outline_rounded,
      HeaderStatus.warn => Icons.warning_amber_rounded,
      HeaderStatus.fail => Icons.cancel_outlined,
      HeaderStatus.info => Icons.info_outline_rounded,
    };

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderSoft)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  finding.name,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  finding.detail,
                  style: const TextStyle(
                    fontSize: 10.5,
                    height: 1.45,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (finding.value != null) ...[
                  const SizedBox(height: 5),
                  SelectableText(
                    finding.value!,
                    maxLines: 3,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.4,
                      fontFamily: 'monospace',
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(HeaderStatus status) {
    switch (status) {
      case HeaderStatus.pass:
        return AppColors.success;
      case HeaderStatus.warn:
        return AppColors.warning;
      case HeaderStatus.fail:
        return AppColors.danger;
      case HeaderStatus.info:
        return AppColors.info;
    }
  }
}
