import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/tls_inspector_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class TlsInspectorPage extends ConsumerStatefulWidget {
  const TlsInspectorPage({super.key});

  @override
  ConsumerState<TlsInspectorPage> createState() => _TlsInspectorPageState();
}

class _TlsInspectorPageState extends ConsumerState<TlsInspectorPage> {
  final _formKey = GlobalKey<FormState>();
  final _hostController = TextEditingController(text: 'example.com');
  final _portController = TextEditingController(text: '443');
  bool _loading = false;
  TlsInspection? _result;

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _result = null;
    });
    final port = int.tryParse(_portController.text.trim()) ?? 443;
    final result = await ref
        .read(tlsInspectorServiceProvider)
        .inspect(_hostController.text.trim(), port: port);
    if (!mounted) return;
    setState(() {
      _result = result;
      _loading = false;
    });
  }

  void _copy(String label, String? value) {
    if (value == null || value.isEmpty) return;
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label copiado')));
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ToolPageScaffold(
      title: 'TLS Inspector',
      subtitle: 'Certificado e validade',
      icon: Icons.verified_user_outlined,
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
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Informe um host';
                      }
                      if (!Validators.isValidHostname(value.trim())) {
                        return 'Host inválido';
                      }
                      return null;
                    },
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Host',
                      hintText: 'example.com',
                      prefixIcon: Icon(Icons.language_rounded, size: 19),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _portController,
                    validator: (value) {
                      final port = int.tryParse(value?.trim() ?? '');
                      if (port == null || !Validators.isValidPort(port)) {
                        return 'Porta entre 1 e 65535';
                      }
                      return null;
                    },
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Porta',
                      hintText: '443',
                      prefixIcon: Icon(
                        Icons.settings_ethernet_rounded,
                        size: 19,
                      ),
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
                      label: Text(
                        _loading ? 'Inspecionando...' : 'Inspecionar',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (result != null) ...[
              if (result.error != null)
                InfoNote(
                  title: 'Falha na inspeção',
                  text: result.error!,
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
                        title: '${result.host}:${result.port}',
                        subtitle: result.alpn == null
                            ? 'ALPN não negociado'
                            : 'ALPN: ${result.alpn}',
                        trailing: StatusPill(
                          label: result.expired
                              ? 'expirado'
                              : result.verificationFailed
                              ? 'não verificado'
                              : 'válido',
                          color: result.expired
                              ? AppColors.danger
                              : result.verificationFailed
                              ? AppColors.warning
                              : AppColors.success,
                        ),
                      ),
                      MetricRow(
                        label: 'Titular (subject)',
                        value: result.subject ?? '—',
                        icon: Icons.badge_outlined,
                      ),
                      MetricRow(
                        label: 'Emissor (issuer)',
                        value: result.issuer ?? '—',
                        icon: Icons.apartment_rounded,
                      ),
                      MetricRow(
                        label: 'Válido de',
                        value: result.validFrom == null
                            ? '—'
                            : Formatters.dateTime(result.validFrom!),
                        icon: Icons.event_available_outlined,
                      ),
                      MetricRow(
                        label: 'Válido até',
                        value: result.validTo == null
                            ? '—'
                            : Formatters.dateTime(result.validTo!),
                        icon: Icons.event_busy_outlined,
                        valueColor: result.daysRemaining < 30
                            ? AppColors.warning
                            : null,
                      ),
                      MetricRow(
                        label: 'Dias restantes',
                        value: '${result.daysRemaining}',
                        icon: Icons.hourglass_bottom_rounded,
                        valueColor: result.daysRemaining < 0
                            ? AppColors.danger
                            : result.daysRemaining < 30
                            ? AppColors.warning
                            : AppColors.success,
                      ),
                      MetricRow(
                        label: 'Autoassinado',
                        value: result.selfSigned ? 'Sim' : 'Não',
                        icon: Icons.fingerprint_rounded,
                        valueColor: result.selfSigned
                            ? AppColors.warning
                            : null,
                      ),
                      MetricRow(
                        label: 'Cadeia confiável',
                        value: result.verificationFailed ? 'Não' : 'Sim',
                        icon: Icons.verified_outlined,
                        valueColor: result.verificationFailed
                            ? AppColors.danger
                            : AppColors.success,
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (result.verificationFailed)
                  const InfoNote(
                    title: 'Cadeia não confiável',
                    text:
                        'O certificado não passou na validação padrão. A '
                        'conexão foi aceita apenas para inspeção; não envie '
                        'dados sensíveis para este host.',
                    color: AppColors.warning,
                    icon: Icons.warning_amber_rounded,
                  ),
                if (result.verificationFailed) const SizedBox(height: 12),
                WifexCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        title: 'Identificadores',
                        subtitle: 'Serial e fingerprints',
                      ),
                      _Fingerprint(
                        label: 'Serial',
                        value: result.serialNumber,
                        onCopy: () => _copy('Serial', result.serialNumber),
                      ),
                      _Fingerprint(
                        label: 'SHA-256',
                        value: result.sha256,
                        onCopy: () => _copy('SHA-256', result.sha256),
                      ),
                      _Fingerprint(
                        label: 'SHA-1',
                        value: result.sha1,
                        onCopy: () => _copy('SHA-1', result.sha1),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
            ],
            const InfoNote(
              title: 'Escopo',
              text:
                  'A inspeção abre uma conexão TLS, lê o certificado e '
                  'encerra. Use apenas em hosts que você administra ou tem '
                  'autorização para testar. O Dart não expõe o número da '
                  'versão TLS nem a cifra negociada; ALPN é mostrado quando '
                  'disponível.',
              icon: Icons.info_outline_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class _Fingerprint extends StatelessWidget {
  const _Fingerprint({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final String? value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Copiar',
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, size: 16),
              ),
            ],
          ),
          SelectableText(
            value ?? '—',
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
