import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/network/subnet_calculator.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class SubnetPage extends StatefulWidget {
  const SubnetPage({super.key});

  @override
  State<SubnetPage> createState() => _SubnetPageState();
}

class _SubnetPageState extends State<SubnetPage> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController(text: '192.168.1.10/24');
  SubnetInfo? _result;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _calculate() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    try {
      final result = SubnetInfo.parse(_controller.text);
      setState(() {
        _result = result;
        _error = null;
      });
    } catch (error) {
      setState(() {
        _result = null;
        _error = error.toString();
      });
    }
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label copiado')));
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ToolPageScaffold(
      title: 'Subnet Calculator',
      subtitle: 'CIDR · máscara · hosts',
      icon: Icons.calculate_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Form(
            key: _formKey,
            child: WifexCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _controller,
                    validator: Validators.validateCidr,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Endereço CIDR',
                      hintText: '192.168.1.10/24',
                      prefixIcon: Icon(Icons.lan_outlined, size: 19),
                    ),
                    onFieldSubmitted: (_) => _calculate(),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final prefix in [24, 25, 26, 27, 28, 30, 31, 32])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: AppChip(
                              label: '/$prefix',
                              onTap: () {
                                final ip = _controller.text.split('/').first;
                                _controller.text = '$ip/$prefix';
                                _calculate();
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _calculate,
                      icon: const Icon(Icons.calculate_rounded, size: 18),
                      label: const Text('Calcular sub-rede'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_error != null) ...[
            InfoNote(
              title: 'Entrada inválida',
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
                    label: 'Rede',
                    value: result.networkAddress,
                    icon: Icons.hub_outlined,
                    accent: AppColors.cyan,
                    footnote: 'Prefixo /${result.prefix}',
                    onTap: () => _copy('Rede', result.networkAddress),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatTile(
                    label: 'Broadcast',
                    value: result.broadcastAddress,
                    icon: Icons.campaign_outlined,
                    accent: AppColors.warning,
                    onTap: () => _copy('Broadcast', result.broadcastAddress),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Hosts utilizáveis',
                    value: '${result.hostCount}',
                    icon: Icons.devices_other_rounded,
                    accent: AppColors.success,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatTile(
                    label: 'Tipo',
                    value: result.isPrivate ? 'Privada' : 'Pública',
                    icon: Icons.public_rounded,
                    accent: result.isPrivate
                        ? AppColors.info
                        : AppColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            WifexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    title: 'Detalhes da sub-rede',
                    subtitle: 'Cálculo determinístico IPv4',
                  ),
                  MetricRow(
                    label: 'Endereço informado',
                    value: result.ipAddress,
                    icon: Icons.computer_rounded,
                  ),
                  MetricRow(
                    label: 'Máscara de sub-rede',
                    value: result.mask,
                    icon: Icons.grid_on_rounded,
                  ),
                  MetricRow(
                    label: 'Wildcard',
                    value: result.wildcard,
                    icon: Icons.blur_on_rounded,
                  ),
                  MetricRow(
                    label: 'CIDR da rede',
                    value: result.cidr,
                    icon: Icons.tag_rounded,
                  ),
                  MetricRow(
                    label: 'Primeiro host',
                    value: result.firstHost,
                    icon: Icons.first_page_rounded,
                  ),
                  MetricRow(
                    label: 'Último host',
                    value: result.lastHost,
                    icon: Icons.last_page_rounded,
                  ),
                  MetricRow(
                    label: 'Faixa de hosts',
                    value: result.hostRange,
                    icon: Icons.swap_horiz_rounded,
                    showDivider: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            InfoNote(
              title: 'Notas de cálculo',
              text: result.prefix == 32
                  ? 'Um prefixo /32 representa um único endereço, sem rede de '
                        'hosts convencional.'
                  : result.prefix == 31
                  ? 'Um prefixo /31 possui 2 endereços, normalmente usados '
                        'em links ponto a ponto (RFC 3021).'
                  : 'Hosts utilizáveis = 2^(32-${result.prefix}) - 2, '
                        'excluindo endereço de rede e broadcast.',
              icon: Icons.info_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}
