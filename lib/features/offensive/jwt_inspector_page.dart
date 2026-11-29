import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jwt_utils.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class JwtInspectorPage extends StatefulWidget {
  const JwtInspectorPage({super.key});

  @override
  State<JwtInspectorPage> createState() => _JwtInspectorPageState();
}

class _JwtInspectorPageState extends State<JwtInspectorPage> {
  final _controller = TextEditingController();
  JwtInspection? _inspection;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _inspect() {
    FocusScope.of(context).unfocus();
    setState(() {
      _inspection = JwtUtils.inspect(_controller.text);
    });
  }

  @override
  Widget build(BuildContext context) {
    final inspection = _inspection;
    return ToolPageScaffold(
      title: 'JWT Inspector',
      subtitle: 'Header, payload e riscos',
      icon: Icons.badge_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            child: Column(
              children: [
                TextField(
                  controller: _controller,
                  minLines: 3,
                  maxLines: 8,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    height: 1.5,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Token JWT',
                    hintText: 'eyJhbGciOi...',
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(bottom: 52),
                      child: Icon(Icons.key_rounded, size: 19),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _inspect,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Inspecionar'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (inspection != null) ...[
            if (inspection.error != null)
              InfoNote(
                title: 'Token inválido',
                text: inspection.error!,
                color: AppColors.danger,
                icon: Icons.error_outline_rounded,
              )
            else ...[
              WifexCard(
                gradient: AppColors.heroGradient,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Resumo',
                      subtitle:
                          'Somente decodificação, sem verificar assinatura',
                      trailing: StatusPill(
                        label: inspection.expired ? 'expirado' : 'decodificado',
                        color: inspection.expired
                            ? AppColors.warning
                            : AppColors.success,
                      ),
                    ),
                    MetricRow(
                      label: 'Algoritmo',
                      value: inspection.header?['alg']?.toString() ?? '—',
                      icon: Icons.lock_outline_rounded,
                    ),
                    MetricRow(
                      label: 'Tipo',
                      value: inspection.header?['typ']?.toString() ?? '—',
                      icon: Icons.category_outlined,
                    ),
                    MetricRow(
                      label: 'Expira em',
                      value: inspection.expiresAt == null
                          ? 'Sem exp'
                          : Formatters.dateTime(inspection.expiresAt!),
                      icon: Icons.event_busy_outlined,
                      valueColor: inspection.expired
                          ? AppColors.danger
                          : AppColors.success,
                    ),
                    MetricRow(
                      label: 'Emitido em',
                      value: inspection.issuedAt == null
                          ? '—'
                          : Formatters.dateTime(inspection.issuedAt!),
                      icon: Icons.event_available_outlined,
                    ),
                    MetricRow(
                      label: 'Emissor (iss)',
                      value: inspection.payload?['iss']?.toString() ?? '—',
                      icon: Icons.apartment_rounded,
                    ),
                    MetricRow(
                      label: 'Audiência (aud)',
                      value: inspection.payload?['aud']?.toString() ?? '—',
                      icon: Icons.groups_outlined,
                    ),
                    MetricRow(
                      label: 'Sujeito (sub)',
                      value: inspection.payload?['sub']?.toString() ?? '—',
                      icon: Icons.person_outline_rounded,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (inspection.warnings.isNotEmpty)
                WifexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        title: 'Pontos de atenção',
                        subtitle: 'Revise antes de confiar no token',
                      ),
                      for (final warning in inspection.warnings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 15,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  warning,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.45,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              if (inspection.warnings.isNotEmpty) const SizedBox(height: 12),
              _JsonCard(title: 'Header', json: inspection.headerJson ?? ''),
              const SizedBox(height: 10),
              _JsonCard(title: 'Payload', json: inspection.payloadJson ?? ''),
            ],
            const SizedBox(height: 14),
          ],
          const InfoNote(
            title: 'Sem verificação de assinatura',
            text:
                'O WIFEX decodifica header e payload, mas não valida a '
                'assinatura nem a chave. Nunca use este resultado como prova de '
                'autenticidade. Tokens colados aqui não são armazenados.',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }
}

class _JsonCard extends StatelessWidget {
  const _JsonCard({required this.title, required this.json});

  final String title;
  final String json;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: title, subtitle: 'JSON decodificado'),
          SelectableText(
            json,
            style: const TextStyle(
              fontSize: 10,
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
