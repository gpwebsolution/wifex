import 'dart:convert';

import 'package:collection/collection.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import '../wifi_scanner/wifi_scanner_controller.dart';

class _ChecklistItem {
  const _ChecklistItem({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
}

class RouterAssistantPage extends ConsumerStatefulWidget {
  const RouterAssistantPage({super.key});

  @override
  ConsumerState<RouterAssistantPage> createState() =>
      _RouterAssistantPageState();
}

class _RouterAssistantPageState extends ConsumerState<RouterAssistantPage> {
  static const _checklistKey = 'router_assistant_checklist';

  static const _items = [
    _ChecklistItem(
      id: 'admin-password',
      title: 'Alterar a senha do painel',
      description:
          'Troque a senha padrão do roteador por uma credencial longa '
          'e única. Não reutilize a senha do Wi-Fi.',
      icon: Icons.password_rounded,
    ),
    _ChecklistItem(
      id: 'wpa3',
      title: 'Usar WPA2-AES ou WPA3',
      description:
          'Prefira WPA3 ou modo WPA2/WPA3. Evite WEP, WPA/TKIP e '
          'redes abertas sem OWE.',
      icon: Icons.lock_rounded,
    ),
    _ChecklistItem(
      id: 'wps-off',
      title: 'Desativar WPS',
      description:
          'O WPS por PIN tem histórico de vulnerabilidades. Desative '
          'o recurso se não estiver usando.',
      icon: Icons.lock_open_rounded,
    ),
    _ChecklistItem(
      id: 'firmware',
      title: 'Atualizar o firmware',
      description:
          'Verifique atualizações no painel do fabricante e acompanhe '
          'avisos de segurança do modelo.',
      icon: Icons.system_update_rounded,
    ),
    _ChecklistItem(
      id: 'remote-admin',
      title: 'Desativar administração remota',
      description:
          'Impeça acesso ao painel pela WAN. Se precisar, use VPN e '
          'restrinja por IP.',
      icon: Icons.public_off_rounded,
    ),
    _ChecklistItem(
      id: 'guest-network',
      title: 'Criar rede de convidados',
      description:
          'Isole visitantes e dispositivos IoT da rede principal. '
          'Ative isolamento de clientes quando possível.',
      icon: Icons.groups_outlined,
    ),
    _ChecklistItem(
      id: 'dns',
      title: 'Revisar DNS',
      description:
          'Use resolvedores confiáveis e, se possível, DNS privado '
          '(DoT/DoH) no Android ou no roteador.',
      icon: Icons.dns_outlined,
    ),
    _ChecklistItem(
      id: 'backup',
      title: 'Salvar backup da configuração',
      description:
          'Exporte a configuração após ajustar a segurança e guarde o '
          'arquivo em local protegido.',
      icon: Icons.save_outlined,
    ),
  ];

  final Set<String> _done = {};
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadChecklist());
  }

  Future<void> _loadChecklist() async {
    try {
      final raw = await ref.read(databaseProvider).getSetting(_checklistKey);
      if (!mounted) return;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _done.addAll(decoded.map((e) => e.toString()));
        }
      }
    } catch (_) {
      // Checklist corrompido é ignorado.
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _toggle(_ChecklistItem item, bool value) async {
    setState(() {
      if (value) {
        _done.add(item.id);
      } else {
        _done.remove(item.id);
      }
    });
    _saving = true;
    try {
      await ref
          .read(databaseProvider)
          .setSetting(_checklistKey, jsonEncode(_done.toList()));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar o checklist.')),
      );
    } finally {
      _saving = false;
    }
  }

  Future<void> _openRouterPanel(String gateway) async {
    final uri = Uri.tryParse('http://$gateway');
    if (uri == null) return;
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nenhum navegador disponível para abrir o painel.'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir o painel: $error')),
      );
    }
  }

  Future<void> _openWifiSettings() async {
    try {
      await ref.read(wifiRepositoryProvider).openWifiSettings();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível abrir as configurações: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final connection = ref.watch(connectionProvider).value;
    final scanner = ref.watch(wifiScannerProvider);
    final publicIp = ref.watch(publicIpProvider).value;
    final gateway = connection?.gateway;
    final connectedNetwork = scanner.networks
        .where(
          (network) =>
              network.isConnected ||
              (connection?.bssid.isNotEmpty == true &&
                  network.bssid.toUpperCase() ==
                      connection!.bssid.toUpperCase()),
        )
        .firstOrNull;
    final security = connectedNetwork?.security;
    final done = _done.length;

    return ToolPageScaffold(
      title: 'Router Assistant',
      subtitle: 'Diagnóstico e boas práticas do roteador',
      icon: Icons.router_rounded,
      actions: [
        if (_saving)
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            gradient: AppColors.heroGradient,
            borderColor: AppColors.primary.withValues(alpha: 0.28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.cyan.withValues(alpha: 0.28),
                        ),
                      ),
                      child: const Icon(
                        Icons.router_outlined,
                        color: AppColors.cyan,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            gateway == null || gateway.isEmpty
                                ? 'Gateway não identificado'
                                : gateway,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            connection?.displaySsid ?? 'Sem leitura da rede',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(
                      label: connection?.isConnected == true
                          ? 'Conectado'
                          : 'Offline',
                      color: connection?.isConnected == true
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    if (security != null)
                      AppChip(
                        label: security.label,
                        icon: Icons.lock_outline_rounded,
                        accent: security.isSecure
                            ? AppColors.success
                            : security.isLegacy
                            ? AppColors.danger
                            : AppColors.warning,
                      ),
                    if (connection?.band != null)
                      AppChip(
                        label: connection!.band,
                        icon: Icons.wifi_rounded,
                      ),
                    if (connection?.channel != null)
                      AppChip(
                        label: 'Canal ${connection!.channel}',
                        icon: Icons.settings_input_antenna_rounded,
                      ),
                    if (publicIp != null)
                      AppChip(label: publicIp, icon: Icons.public_rounded),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openWifiSettings,
                        icon: const Icon(Icons.wifi_rounded, size: 17),
                        label: const Text('Wi-Fi'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: gateway == null || gateway.isEmpty
                            ? null
                            : () => _openRouterPanel(gateway),
                        icon: const Icon(Icons.open_in_new_rounded, size: 17),
                        label: const Text('Painel'),
                      ),
                    ),
                  ],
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
                  value: connection?.ipAddress ?? '—',
                  icon: Icons.lan_outlined,
                  accent: AppColors.cyan,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'DNS',
                  value: connection?.dnsServers.isNotEmpty == true
                      ? connection!.dnsServers.first
                      : '—',
                  icon: Icons.dns_outlined,
                  accent: AppColors.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: 'Checklist de segurança',
            subtitle: '$done de ${_items.length} itens concluídos',
            trailing: Text(
              '${(_items.isEmpty ? 0 : done / _items.length * 100).round()}%',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.cyan,
              ),
            ),
          ),
          if (!_loaded)
            const LinearProgressIndicator(minHeight: 2)
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _items.isEmpty ? 0 : done / _items.length,
                minHeight: 6,
                backgroundColor: AppColors.surfaceHigh,
              ),
            ),
            const SizedBox(height: 12),
            WifexCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var index = 0; index < _items.length; index++) ...[
                    _ChecklistTile(
                      item: _items[index],
                      value: _done.contains(_items[index].id),
                      onChanged: (value) => _toggle(_items[index], value),
                    ),
                    if (index < _items.length - 1)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'Próximos passos',
            subtitle: 'Ferramentas relacionadas no WIFEX',
          ),
          Row(
            children: [
              Expanded(
                child: _ActionCard(
                  icon: Icons.door_front_door_outlined,
                  title: 'Portas',
                  subtitle: 'Serviços no gateway',
                  color: AppColors.warning,
                  onTap: () => context.push('/ports'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionCard(
                  icon: Icons.shield_outlined,
                  title: 'Auditoria',
                  subtitle: 'Score e riscos',
                  color: AppColors.info,
                  onTap: () => context.go('/security'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ActionCard(
                  icon: Icons.speed_rounded,
                  title: 'Speed Test',
                  subtitle: 'Desempenho',
                  color: AppColors.success,
                  onTap: () => context.push('/speedtest'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionCard(
                  icon: Icons.devices_rounded,
                  title: 'Dispositivos',
                  subtitle: 'Inventário',
                  color: AppColors.cyan,
                  onTap: () => context.go('/devices'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          WifexCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                MetricRow(
                  label: 'Gateway',
                  value: gateway ?? '—',
                  icon: Icons.router_outlined,
                ),
                MetricRow(
                  label: 'DNS primário',
                  value: connection?.dnsServers.isNotEmpty == true
                      ? connection!.dnsServers.first
                      : '—',
                  icon: Icons.dns_outlined,
                ),
                MetricRow(
                  label: 'Interface',
                  value: connection?.interfaceName ?? '—',
                  icon: Icons.settings_ethernet_rounded,
                ),
                MetricRow(
                  label: 'Link',
                  value: connection?.linkSpeedMbps == null
                      ? '—'
                      : '${connection!.linkSpeedMbps} Mbps',
                  icon: Icons.speed_rounded,
                  showDivider: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const InfoNote(
            title: 'Acesso ao roteador',
            text:
                'O WIFEX não tenta adivinhar senhas nem explorar o painel. '
                'Abra o endereço do gateway no navegador e autentique-se com as '
                'credenciais do administrador. As etapas do checklist são '
                'salvas localmente e não são enviadas para servidores.',
            icon: Icons.admin_panel_settings_outlined,
          ),
        ],
      ),
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.item,
    required this.value,
    required this.onChanged,
  });

  final _ChecklistItem item;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: value,
      onChanged: (selected) => onChanged(selected ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.cyan,
      checkColor: AppColors.background,
      contentPadding: const EdgeInsets.fromLTRB(10, 2, 12, 2),
      secondary: Icon(
        item.icon,
        size: 18,
        color: value ? AppColors.success : AppColors.textMuted,
      ),
      title: Text(
        item.title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: value ? AppColors.textMuted : AppColors.textPrimary,
          decoration: value ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          item.description,
          style: const TextStyle(
            fontSize: 9.5,
            height: 1.4,
            color: AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
        ],
      ),
    );
  }
}
