import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/models/network_models.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';

class IpCheckerPage extends ConsumerStatefulWidget {
  const IpCheckerPage({super.key});

  @override
  ConsumerState<IpCheckerPage> createState() => _IpCheckerPageState();
}

class _IpCheckerPageState extends ConsumerState<IpCheckerPage> {
  bool _loading = true;
  String? _error;
  NetworkInterfaceInfo? _network;
  DeviceCapabilities? _capabilities;
  String? _publicIp;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final network = await ref.read(wifiRepositoryProvider).networkInterface();
      final publicIp = await ref.read(httpServiceProvider).fetchPublicIp();
      DeviceCapabilities? capabilities;
      try {
        capabilities = await ref.read(wifiRepositoryProvider).capabilities();
      } catch (_) {
        capabilities = null;
      }
      if (!mounted) return;
      setState(() {
        _network = network;
        _publicIp = publicIp;
        _capabilities = capabilities;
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

  void _copy(String label, String? value) {
    if (value == null || value.isEmpty) return;
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label copiado')));
  }

  @override
  Widget build(BuildContext context) {
    final network = _network;
    return ToolPageScaffold(
      title: 'IP Checker',
      subtitle: 'Endereçamento e interface',
      icon: Icons.public_rounded,
      actions: [
        IconButton(
          tooltip: 'Atualizar',
          onPressed: _loading ? null : _load,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded, size: 21),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ...[
            InfoNote(
              title: 'Falha ao consultar',
              text: _error!,
              color: AppColors.danger,
              icon: Icons.error_outline_rounded,
            ),
            const SizedBox(height: 14),
          ],
          WifexCard(
            gradient: AppColors.heroGradient,
            borderColor: AppColors.primary.withValues(alpha: 0.25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'IP PÚBLICO',
                  style: TextStyle(
                    fontSize: 8.5,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.cyan,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _publicIp ??
                            (_loading ? 'Consultando...' : 'Indisponível'),
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: AppColors.textPrimary,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _copy('IP público', _publicIp),
                      icon: const Icon(Icons.copy_rounded, size: 17),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Obtido via api.ipify.org · não representa localização física',
                  style: TextStyle(fontSize: 9, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'IP local',
                  value: network?.ipAddress ?? '—',
                  icon: Icons.lan_outlined,
                  accent: AppColors.cyan,
                  footnote: network?.cidr,
                  onTap: () => _copy('IP local', network?.ipAddress),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Gateway',
                  value: network?.gateway ?? '—',
                  icon: Icons.router_outlined,
                  accent: AppColors.info,
                  onTap: () => _copy('Gateway', network?.gateway),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Máscara',
                  value: network?.subnetMask ?? '—',
                  icon: Icons.grid_on_rounded,
                  accent: AppColors.warning,
                  onTap: () => _copy('Máscara', network?.subnetMask),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Interface',
                  value: network?.interfaceName ?? '—',
                  icon: Icons.settings_ethernet_rounded,
                  accent: AppColors.success,
                  footnote: network?.isWifi == true ? 'Wi-Fi' : 'Outra',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          WifexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(title: 'Detalhes da conexão'),
                MetricRow(
                  label: 'Prefixo',
                  value: network?.prefixLength == null
                      ? '—'
                      : '/${network!.prefixLength}',
                  icon: Icons.numbers_rounded,
                ),
                MetricRow(
                  label: 'Endereço MAC local',
                  value: network?.macAddress?.isNotEmpty == true
                      ? network!.macAddress!
                      : 'Restrito pelo Android',
                  icon: Icons.fingerprint_rounded,
                ),
                MetricRow(
                  label: 'Wi-Fi habilitado',
                  value: _capabilities == null
                      ? '—'
                      : (_capabilities!.wifiEnabled ? 'Sim' : 'Não'),
                  icon: Icons.wifi_rounded,
                ),
                MetricRow(
                  label: 'Localização ativa',
                  value: _capabilities == null
                      ? '—'
                      : (_capabilities!.locationEnabled ? 'Sim' : 'Não'),
                  icon: Icons.location_on_outlined,
                ),
                MetricRow(
                  label: 'Android SDK',
                  value: _capabilities == null
                      ? '—'
                      : '${_capabilities!.sdkInt} · '
                            '${_capabilities!.release}',
                  icon: Icons.android_rounded,
                  showDivider: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          WifexCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Servidores DNS',
                  subtitle: 'Configurados na interface ativa',
                ),
                if (network == null || network.dnsServers.isEmpty)
                  const Text(
                    'Nenhum servidor DNS reportado.',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  )
                else
                  for (final dns in network.dnsServers)
                    MetricRow(
                      label: 'Resolvedor',
                      value: dns,
                      icon: Icons.dns_outlined,
                      showDivider: dns != network.dnsServers.last,
                    ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const InfoNote(
            title: 'Limitações',
            text:
                'O Android pode ocultar o MAC da interface Wi-Fi e retornar '
                'endereços randomizados. O IP público é obtido por um serviço '
                'externo e depende da disponibilidade da internet.',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    );
  }
}
