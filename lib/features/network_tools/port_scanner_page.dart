import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/services/port_scanner_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class PortScannerPage extends ConsumerStatefulWidget {
  const PortScannerPage({super.key});

  @override
  ConsumerState<PortScannerPage> createState() => _PortScannerPageState();
}

class _PortScannerPageState extends ConsumerState<PortScannerPage> {
  final _formKey = GlobalKey<FormState>();
  final _targetController = TextEditingController();
  final _startController = TextEditingController(text: '1');
  final _endController = TextEditingController(text: '1024');
  final _timeoutController = TextEditingController(text: '700');

  bool _authorized = false;
  bool _running = false;
  bool _cancelRequested = false;
  bool _onlyOpen = true;
  String? _error;
  List<PortScanResult> _results = [];
  int _done = 0;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gateway = ref.read(connectionProvider).value?.gateway;
      if (gateway != null) _targetController.text = gateway;
    });
  }

  @override
  void dispose() {
    _targetController.dispose();
    _startController.dispose();
    _endController.dispose();
    _timeoutController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_authorized) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Confirme que você é responsável pelo dispositivo ou possui '
            'autorização para testá-lo.',
          ),
        ),
      );
      return;
    }
    final target = _targetController.text.trim();
    final start = int.tryParse(_startController.text.trim());
    final end = int.tryParse(_endController.text.trim());
    final timeout = int.tryParse(_timeoutController.text.trim());
    if (start == null || end == null || timeout == null) return;
    if (start < 1 || end > 65535 || start > end) {
      setState(() => _error = 'Intervalo de portas inválido.');
      return;
    }
    if (end - start + 1 > AppConstants.maxPortScanRange) {
      setState(
        () => _error =
            'Intervalo máximo de ${AppConstants.maxPortScanRange} portas.',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _running = true;
      _cancelRequested = false;
      _error = null;
      _results = [];
      _done = 0;
      _total = end - start + 1;
    });

    try {
      final results = await ref
          .read(portScannerServiceProvider)
          .scan(
            target: target,
            startPort: start,
            endPort: end,
            timeoutMs: timeout,
            onResult: (result, done, total) {
              if (!mounted) return;
              setState(() {
                _results = [..._results, result];
                _done = done;
                _total = total;
              });
            },
            isCancelled: () => _cancelRequested,
          );
      if (!mounted) return;
      final open = results
          .where((result) => result.status == PortStatus.open)
          .toList(growable: false);
      setState(() {
        _running = false;
        _results = results;
        _done = results.length;
      });
      await ref
          .read(databaseProvider)
          .insertHistory(
            HistoryEntry(
              kind: HistoryKind.diagnostic,
              title: 'Port scan · $target',
              subtitle: '${open.length} porta(s) aberta(s) · $start-$end',
              payload: {
                'target': target,
                'startPort': start,
                'endPort': end,
                'openPorts': open
                    .map(
                      (result) => {
                        'port': result.port,
                        'service': result.service,
                        'rttMs': result.rttMs,
                      },
                    )
                    .toList(),
                'total': results.length,
              },
              createdAt: DateTime.now(),
            ),
          );
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _export() async {
    if (_results.isEmpty) return;
    final buffer = StringBuffer()..writeln('porta,status,servico,rtt_ms,erro');
    for (final result in _results) {
      buffer.writeln(
        '${result.port},${result.status.label},${result.service ?? ''},'
        '${result.rttMs?.toStringAsFixed(1) ?? ''},'
        '"${(result.error ?? '').replaceAll('"', '""')}"',
      );
    }
    final stamp = ref.read(exportServiceProvider).timestampSlug();
    await ref
        .read(exportServiceProvider)
        .shareTextFile(
          filename: 'wifex_portscan_$stamp.csv',
          content: buffer.toString(),
          mimeType: 'text/csv',
          subject: 'WIFEX — Resultado de port scan',
        );
  }

  @override
  Widget build(BuildContext context) {
    final openResults = _results
        .where((result) => result.status == PortStatus.open)
        .toList(growable: false);
    final visible = _onlyOpen ? openResults : _results;
    return ToolPageScaffold(
      title: 'Port Scanner',
      subtitle: 'TCP connect · escopo autorizado',
      icon: Icons.door_front_door_outlined,
      actions: [
        IconButton(
          tooltip: 'Exportar CSV',
          onPressed: _results.isEmpty ? null : _export,
          icon: const Icon(Icons.ios_share_rounded, size: 20),
        ),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WifexCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _targetController,
                    validator: Validators.validateHost,
                    decoration: const InputDecoration(
                      labelText: 'IP ou host autorizado',
                      hintText: '192.168.1.1',
                      prefixIcon: Icon(Icons.router_outlined, size: 19),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _startController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Porta inicial',
                          ),
                          validator: (value) {
                            final port = int.tryParse(value ?? '');
                            if (port == null || port < 1 || port > 65535) {
                              return '1-65535';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _endController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Porta final',
                          ),
                          validator: (value) {
                            final port = int.tryParse(value ?? '');
                            if (port == null || port < 1 || port > 65535) {
                              return '1-65535';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _timeoutController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Timeout por porta (ms)',
                      helperText: 'Limites: 100 a 5000 ms · concorrência 50',
                    ),
                    validator: (value) {
                      final timeout = int.tryParse(value ?? '');
                      if (timeout == null || timeout < 100 || timeout > 5000) {
                        return 'Use 100-5000 ms';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _authorized,
                    onChanged: _running
                        ? null
                        : (value) =>
                              setState(() => _authorized = value ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      'Tenho autorização para testar este dispositivo',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    subtitle: const Text(
                      'O WIFEX envia conexões TCP para as portas selecionadas. '
                      'Não use em dispositivos de terceiros.',
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.4,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _running ? null : _run,
                      icon: const Icon(Icons.play_arrow_rounded, size: 19),
                      label: Text(_running ? 'Verificando...' : 'Iniciar scan'),
                    ),
                  ),
                ],
              ),
            ),
            if (_running) ...[
              const SizedBox(height: 12),
              WifexCard(
                borderColor: AppColors.primary.withValues(alpha: 0.35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Testando $_done de $_total portas · '
                            '${openResults.length} abertas',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _cancelRequested = true),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _total == 0 ? null : _done / _total,
                        minHeight: 4,
                        backgroundColor: AppColors.surfaceHigh,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              InfoNote(
                title: 'Falha na varredura',
                text: _error!,
                color: AppColors.danger,
                icon: Icons.error_outline_rounded,
              ),
            ],
            if (_results.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  AppChip(
                    label: 'Abertas (${openResults.length})',
                    selected: _onlyOpen,
                    onTap: () => setState(() => _onlyOpen = true),
                  ),
                  const SizedBox(width: 7),
                  AppChip(
                    label: 'Todas (${_results.length})',
                    selected: !_onlyOpen,
                    onTap: () => setState(() => _onlyOpen = false),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              WifexCard(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Resultados',
                      subtitle: _onlyOpen
                          ? 'Somente portas TCP abertas'
                          : 'Abertas, fechadas e sem resposta',
                    ),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          'Nenhuma porta aberta no intervalo testado.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      )
                    else
                      for (final result in visible) _PortRow(result: result),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            const InfoNote(
              title: 'Escopo e limites',
              text:
                  'O scan usa TCP connect com concorrência limitada e no '
                  'máximo ${AppConstants.maxPortScanRange} portas por execução. '
                  'Portas "sem resposta" podem estar filtradas por firewall. '
                  'A identificação de serviço é baseada no número da porta e '
                  'pode não corresponder ao serviço real.',
              icon: Icons.gavel_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class _PortRow extends StatelessWidget {
  const _PortRow({required this.result});

  final PortScanResult result;

  Color get _color {
    switch (result.status) {
      case PortStatus.open:
        return AppColors.success;
      case PortStatus.closed:
        return AppColors.textMuted;
      case PortStatus.filtered:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderSoft)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _color.withValues(alpha: 0.25)),
            ),
            child: Text(
              '${result.port}',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: _color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.service ?? 'Serviço desconhecido',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (result.error != null)
                  Text(
                    result.error!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 8.5,
                      color: AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                result.status.label,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: _color,
                ),
              ),
              if (result.rttMs != null)
                Text(
                  '${result.rttMs!.toStringAsFixed(0)} ms',
                  style: const TextStyle(
                    fontSize: 8.5,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
