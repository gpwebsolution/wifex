import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dns_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class DnsPage extends ConsumerStatefulWidget {
  const DnsPage({super.key});

  @override
  ConsumerState<DnsPage> createState() => _DnsPageState();
}

class _DnsPageState extends ConsumerState<DnsPage> {
  final _formKey = GlobalKey<FormState>();
  final _domainController = TextEditingController(text: 'example.com');
  final _resolverController = TextEditingController();
  DnsRecordType _type = DnsRecordType.a;
  bool _loading = false;
  DnsLookupResult? _result;
  String? _error;

  @override
  void dispose() {
    _domainController.dispose();
    _resolverController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final resolver = _resolverController.text.trim();
      final result = await ref
          .read(dnsClientProvider)
          .lookup(
            _domainController.text.trim(),
            _type,
            server: resolver.isEmpty ? null : resolver,
          );
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
      await ref
          .read(databaseProvider)
          .insertHistory(
            HistoryEntry(
              kind: HistoryKind.diagnostic,
              title: 'DNS ${_type.label} · ${result.query}',
              subtitle:
                  '${result.records.length} registro(s) via ${result.server}',
              payload: {
                'query': result.query,
                'type': _type.label,
                'server': result.server,
                'durationMs': result.durationMs,
                'records': result.records
                    .map(
                      (record) => {
                        'name': record.name,
                        'type': record.type.label,
                        'ttl': record.ttl,
                        'value': record.value,
                      },
                    )
                    .toList(),
              },
              createdAt: DateTime.now(),
            ),
          );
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
      title: 'DNS Lookup',
      subtitle: 'Consulta de registros DNS',
      icon: Icons.dns_rounded,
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
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Informe um domínio';
                      }
                      if (!Validators.isValidHostname(value.trim())) {
                        return 'Domínio inválido';
                      }
                      return null;
                    },
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Domínio',
                      hintText: 'example.com',
                      prefixIcon: Icon(Icons.language_rounded, size: 19),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _resolverController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Resolvedor (opcional)',
                      hintText: '1.1.1.1 · vazio usa o padrão',
                      prefixIcon: Icon(Icons.dns_outlined, size: 19),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final type in DnsRecordType.values)
                          if (type != DnsRecordType.ptr) ...[
                            AppChip(
                              label: type.label,
                              selected: _type == type,
                              onTap: () => setState(() => _type = type),
                            ),
                            const SizedBox(width: 6),
                          ],
                      ],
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
                      label: Text(_loading ? 'Consultando...' : 'Consultar'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_error != null) ...[
              InfoNote(
                title: 'Falha na consulta',
                text: _error!,
                color: AppColors.danger,
                icon: Icons.error_outline_rounded,
              ),
              const SizedBox(height: 14),
            ],
            if (result != null) ...[
              WifexCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: '${result.query} · ${result.type.label}',
                      subtitle:
                          '${result.records.length} registro(s) em '
                          '${result.durationMs} ms',
                      trailing: StatusPill(
                        label: result.fromSystem ? 'sistema' : 'dns',
                        color: result.fromSystem
                            ? AppColors.warning
                            : AppColors.success,
                        showDot: false,
                      ),
                    ),
                    for (var index = 0; index < result.records.length; index++)
                      _RecordTile(
                        record: result.records[index],
                        isLast: index == result.records.length - 1,
                      ),
                    const SizedBox(height: 10),
                    MetricRow(
                      label: 'Resolvedor',
                      value: result.server,
                      icon: Icons.dns_outlined,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            const InfoNote(
              title: 'DNS tradicional x criptografado',
              text:
                  'As consultas usam UDP na porta 53 para resolvedores '
                  'públicos (Cloudflare 1.1.1.1 e Google 8.8.8.8) ou para o '
                  'resolvedor informado. Redes que bloqueiam DNS externo podem '
                  'falhar; para A/AAAA há fallback para o resolvedor do '
                  'sistema. DNS privado (DoT/DoH) não é inspecionado pelo '
                  'WIFEX.',
              icon: Icons.lock_outline_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record, required this.isLast});

  final DnsRecord record;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: AppColors.borderSoft)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              record.type.label,
              style: const TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: AppColors.info,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  record.value,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    fontFamily: 'monospace',
                    color: AppColors.textPrimary,
                  ),
                ),
                if (record.ttl > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    'TTL ${record.ttl}s',
                    style: const TextStyle(
                      fontSize: 8.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 15,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: record.value));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Registro copiado')));
            },
            icon: const Icon(Icons.copy_rounded),
          ),
        ],
      ),
    );
  }
}
