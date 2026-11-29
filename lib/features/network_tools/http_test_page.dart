import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/http_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class HttpTestPage extends ConsumerStatefulWidget {
  const HttpTestPage({super.key});

  @override
  ConsumerState<HttpTestPage> createState() => _HttpTestPageState();
}

class _HttpTestPageState extends ConsumerState<HttpTestPage> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController(text: 'https://example.com');
  String _method = 'GET';
  bool _loading = false;
  HttpTestResult? _result;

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
      _result = null;
    });
    final result = await ref
        .read(httpServiceProvider)
        .testUrl(_urlController.text.trim(), method: _method);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = result;
    });
    if (result.error == null) {
      await ref
          .read(databaseProvider)
          .insertHistory(
            HistoryEntry(
              kind: HistoryKind.diagnostic,
              title: 'HTTP Test · ${result.finalUrl}',
              subtitle: 'HTTP ${result.statusCode} · ${result.durationMs} ms',
              payload: {
                'url': result.url,
                'finalUrl': result.finalUrl,
                'method': result.method,
                'statusCode': result.statusCode,
                'durationMs': result.durationMs,
                'server': result.server,
                'sizeBytes': result.sizeBytes,
                'redirected': result.redirected,
              },
              createdAt: DateTime.now(),
            ),
          );
    }
  }

  Color _statusColor(int code) {
    if (code >= 200 && code < 400) return AppColors.success;
    if (code >= 400 && code < 500) return AppColors.warning;
    if (code >= 500) return AppColors.danger;
    return AppColors.textMuted;
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ToolPageScaffold(
      title: 'HTTP Test',
      subtitle: 'Disponibilidade e resposta',
      icon: Icons.http_rounded,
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _method,
                          decoration: const InputDecoration(
                            labelText: 'Método',
                          ),
                          items: const ['GET', 'HEAD']
                              .map(
                                (method) => DropdownMenuItem(
                                  value: method,
                                  child: Text(method),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: _loading
                              ? null
                              : (value) {
                                  if (value != null) {
                                    setState(() => _method = value);
                                  }
                                },
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 54,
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
                              : const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Testar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (result != null) ...[
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Status HTTP',
                      value: result.statusCode == 0
                          ? 'Falha'
                          : '${result.statusCode}',
                      icon: Icons.check_circle_outline_rounded,
                      accent: _statusColor(result.statusCode),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: 'Tempo total',
                      value: result.durationMs.toString(),
                      unit: 'ms',
                      icon: Icons.timer_outlined,
                      accent: AppColors.cyan,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              WifexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: result.success ? 'Resposta recebida' : 'Falha',
                      subtitle: result.method,
                    ),
                    if (result.error != null) ...[
                      InfoNote(
                        title: 'Erro',
                        text: result.error!,
                        color: AppColors.danger,
                        icon: Icons.error_outline_rounded,
                      ),
                      const SizedBox(height: 10),
                    ],
                    MetricRow(
                      label: 'URL final',
                      value: result.finalUrl,
                      icon: Icons.link_rounded,
                    ),
                    MetricRow(
                      label: 'Redirecionamento',
                      value: result.redirected ? 'Sim' : 'Não',
                      icon: Icons.alt_route_rounded,
                    ),
                    MetricRow(
                      label: 'Servidor',
                      value: result.server ?? 'Não informado',
                      icon: Icons.dns_outlined,
                    ),
                    MetricRow(
                      label: 'Tamanho lido',
                      value: Formatters.bytes(result.sizeBytes),
                      icon: Icons.data_usage_rounded,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (result.headers.isNotEmpty)
                WifexCard(
                  padding: const EdgeInsets.all(0),
                  child: ExpansionTile(
                    shape: const Border(),
                    collapsedShape: const Border(),
                    iconColor: AppColors.cyan,
                    collapsedIconColor: AppColors.textMuted,
                    title: const Text(
                      'Cabeçalhos HTTP',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${result.headers.length} cabeçalhos',
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    children: [
                      for (final entry in result.headers.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 110,
                                child: Text(
                                  entry.key,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontFamily: 'monospace',
                                    color: AppColors.cyan,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  entry.value.join(', '),
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontFamily: 'monospace',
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
              const SizedBox(height: 14),
            ],
            const InfoNote(
              title: 'Sobre o teste',
              text:
                  'A requisição é feita pelo próprio aplicativo com validação '
                  'TLS padrão. Até 2 MB do corpo são lidos para medir o tempo '
                  'total. O WIFEX não ignora erros de certificado. Sites com '
                  'bloqueio geográfico, WAF ou exigência de autenticação podem '
                  'retornar códigos diferentes do esperado.',
              icon: Icons.info_outline_rounded,
            ),
          ],
        ),
      ),
    );
  }
}
