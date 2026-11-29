import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/cve_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class CveLookupPage extends ConsumerStatefulWidget {
  const CveLookupPage({super.key});

  @override
  ConsumerState<CveLookupPage> createState() => _CveLookupPageState();
}

class _CveLookupPageState extends ConsumerState<CveLookupPage> {
  final _controller = TextEditingController(text: 'CVE-2021-44228');
  bool _loading = false;
  CveSearchResult? _result;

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
    final result = await ref.read(cveServiceProvider).search(_controller.text);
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
      title: 'CVE Lookup',
      subtitle: 'NVD, CVSS e referências',
      icon: Icons.bug_report_outlined,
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
                    labelText: 'CVE ou palavra-chave',
                    hintText: 'CVE-2021-44228 · apache log4j',
                    prefixIcon: Icon(Icons.search_rounded, size: 19),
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
                        : const Icon(Icons.travel_explore_rounded, size: 18),
                    label: Text(_loading ? 'Consultando...' : 'Consultar NVD'),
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
            else if (result.entries.isEmpty)
              const InfoNote(
                title: 'Nenhum CVE',
                text: 'Nenhum registro corresponde à consulta.',
                color: AppColors.info,
                icon: Icons.inbox_outlined,
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _Summary(
                      label: 'Resultados',
                      value: '${result.entries.length}',
                      icon: Icons.list_alt_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Summary(
                      label: 'Total NVD',
                      value: '${result.total}',
                      icon: Icons.storage_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final entry in result.entries) ...[
                _CveCard(entry: entry),
                const SizedBox(height: 10),
              ],
            ],
            const SizedBox(height: 14),
          ],
          const InfoNote(
            title: 'Fonte e limites',
            text:
                'Dados públicos do NVD (NIST). Sem chave de API, o NVD '
                'limita a aproximadamente 5 consultas a cada 30 segundos. No '
                'navegador, o CORS do NVD pode bloquear a requisição; prefira '
                'o app Android. O WIFEX não explora a vulnerabilidade.',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.cyan),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CveCard extends StatelessWidget {
  const _CveCard({required this.entry});

  final CveEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = _severityColor(entry.severity);
    return WifexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: entry.id,
            subtitle: entry.published == null
                ? 'Data de publicação indisponível'
                : 'Publicado em ${Formatters.date(entry.published!)}',
            trailing: StatusPill(
              label: entry.score > 0
                  ? '${entry.severity} ${entry.score.toStringAsFixed(1)}'
                  : entry.severity,
              color: color,
              showDot: false,
            ),
          ),
          SelectableText(
            entry.description,
            style: const TextStyle(
              fontSize: 11,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          if (entry.references.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'REFERÊNCIAS',
              style: TextStyle(
                fontSize: 8.5,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            for (final reference in entry.references.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: SelectableText(
                  reference,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1.4,
                    color: AppColors.info,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Color _severityColor(String severity) {
    switch (severity.toUpperCase()) {
      case 'CRITICAL':
        return AppColors.danger;
      case 'HIGH':
        return const Color(0xFFFF7043);
      case 'MEDIUM':
        return AppColors.warning;
      case 'LOW':
        return AppColors.info;
      default:
        return AppColors.textMuted;
    }
  }
}
