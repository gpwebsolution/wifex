import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/network/oui_lookup.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/lan_device.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/tab_header.dart';
import '../../shared/widgets/wifex_backdrop.dart';
import '../../shared/widgets/wifex_card.dart';
import 'device_scanner_controller.dart';

enum _DeviceFilter {
  all('Todos'),
  online('Online'),
  unknown('Desconhecidos'),
  known('Conhecidos');

  const _DeviceFilter(this.label);

  final String label;
}

class DeviceScannerPage extends ConsumerStatefulWidget {
  const DeviceScannerPage({super.key});

  @override
  ConsumerState<DeviceScannerPage> createState() => _DeviceScannerPageState();
}

class _DeviceScannerPageState extends ConsumerState<DeviceScannerPage> {
  _DeviceFilter _filter = _DeviceFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(deviceScannerProvider.notifier).loadSaved();
    });
  }

  Future<void> _export(DeviceScannerState state, bool json) async {
    if (state.devices.isEmpty) return;
    final notifier = ref.read(deviceScannerProvider.notifier);
    final content = json ? notifier.buildJson() : notifier.buildCsv();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '')
        .replaceAll('-', '')
        .split('.')
        .first;
    final filename = 'wifex_dispositivos_$stamp.${json ? 'json' : 'csv'}';
    final directory = await getTemporaryDirectory();
    final file = File(p.join(directory.path, filename));
    await file.writeAsString(content);
    if (!mounted) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(file.path, mimeType: json ? 'application/json' : 'text/csv'),
        ],
        subject: 'WIFEX — Dispositivos da rede',
      ),
    );
  }

  List<LanDevice> _filtered(DeviceScannerState state) {
    final list = state.devices
        .where((device) {
          return switch (_filter) {
            _DeviceFilter.all => true,
            _DeviceFilter.online => device.isOnline,
            _DeviceFilter.unknown => !device.isKnown,
            _DeviceFilter.known => device.isKnown,
          };
        })
        .toList(growable: false);
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(deviceScannerProvider);
    final devices = _filtered(state);
    return WifexBackdrop(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
          children: [
            TabHeader(
              eyebrow: 'WIFEX · DISCOVERY',
              title: 'Dispositivos',
              subtitle: '${state.devices.length} dispositivos no histórico',
              actions: [
                PopupMenuButton<bool>(
                  enabled: state.devices.isNotEmpty,
                  tooltip: 'Exportar',
                  color: AppColors.surfaceHigh,
                  onSelected: (json) => _export(state, json),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: false, child: Text('Exportar CSV')),
                    PopupMenuItem(value: true, child: Text('Exportar JSON')),
                  ],
                  icon: const Icon(Icons.ios_share_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Nova varredura',
                  onPressed: state.loading
                      ? null
                      : () => ref.read(deviceScannerProvider.notifier).scan(),
                  icon: state.loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.radar_rounded, size: 22),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _NetworkSummaryCard(
              state: state,
              onScan: state.loading
                  ? null
                  : () => ref.read(deviceScannerProvider.notifier).scan(),
            ),
            if (state.loading) ...[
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
                            state.progressTotal == 0
                                ? 'Preparando varredura da rede...'
                                : 'Testando ${state.progressDone} de '
                                      '${state.progressTotal} hosts',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              ref.read(deviceScannerProvider.notifier).cancel(),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: state.progressTotal == 0 ? null : state.progress,
                        minHeight: 4,
                        backgroundColor: AppColors.surfaceHigh,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (state.error != null) ...[
              const SizedBox(height: 12),
              WifexCard(
                borderColor: AppColors.danger.withValues(alpha: 0.35),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.error!,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (state.limitedToSlash24) ...[
              const SizedBox(height: 10),
              const InfoNote(
                title: 'Varredura limitada a /24',
                text:
                    'A rede atual possui prefixo maior que /24. Para evitar '
                    'varreduras excessivas, o WIFEX verifica apenas os 254 '
                    'endereços ao redor do IP local.',
                color: AppColors.warning,
                icon: Icons.speed_rounded,
              ),
            ],
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final filter in _DeviceFilter.values) ...[
                    AppChip(
                      label: filter.label,
                      selected: _filter == filter,
                      onTap: () => setState(() => _filter = filter),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (devices.isEmpty)
              EmptyState(
                icon: Icons.devices_other_rounded,
                title: state.loading
                    ? 'Varredura em andamento'
                    : 'Nenhum dispositivo listado',
                message: state.loading
                    ? 'Aguarde enquanto o WIFEX testa os hosts da rede local.'
                    : 'Execute uma varredura para descobrir dispositivos. '
                          'Alguns dispositivos podem não responder a testes TCP.',
                action: state.loading
                    ? null
                    : FilledButton.icon(
                        onPressed: () =>
                            ref.read(deviceScannerProvider.notifier).scan(),
                        icon: const Icon(Icons.radar_rounded, size: 18),
                        label: const Text('Escanear rede'),
                      ),
              )
            else
              for (final device in devices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _DeviceTile(
                    device: device,
                    onTap: () => _showEdit(context, device),
                  ),
                ),
            const SizedBox(height: 12),
            const InfoNote(
              title: 'Descoberta autorizada',
              text:
                  'O scanner envia conexões TCP curtas para portas comuns e '
                  'consulta a tabela ARP do sistema. Use apenas na sua própria '
                  'rede ou em redes com autorização. Endereços MAC podem estar '
                  'indisponíveis ou randomizados no Android; o WIFEX informa '
                  'quando o dado não pode ser obtido.',
              icon: Icons.security_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEdit(BuildContext context, LanDevice device) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _DeviceEditSheet(device: device),
    );
  }
}

class _NetworkSummaryCard extends StatelessWidget {
  const _NetworkSummaryCard({required this.state, this.onScan});

  final DeviceScannerState state;
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final network = state.networkInfo;
    return WifexCard(
      gradient: AppColors.heroGradient,
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Value(
                value: '${state.onlineCount}',
                label: 'ONLINE',
                color: AppColors.success,
              ),
              _divider(),
              _Value(
                value: '${state.devices.length}',
                label: 'HISTÓRICO',
                color: AppColors.textPrimary,
              ),
              _divider(),
              _Value(
                value: '${state.unknownCount}',
                label: 'DESCONHECIDOS',
                color: state.unknownCount > 0
                    ? AppColors.warning
                    : AppColors.textPrimary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),
          MetricRow(
            label: 'Rede local',
            value: network?.cidr ?? 'Não disponível',
            icon: Icons.lan_outlined,
            showDivider: true,
          ),
          MetricRow(
            label: 'Gateway',
            value: network?.gateway ?? 'Não disponível',
            icon: Icons.router_outlined,
            showDivider: true,
          ),
          MetricRow(
            label: 'Última varredura',
            value: state.lastScan == null
                ? 'Nunca executada'
                : Formatters.dateTime(state.lastScan!),
            icon: Icons.schedule_rounded,
            showDivider: false,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onScan,
              icon: const Icon(Icons.radar_rounded, size: 18),
              label: const Text('Iniciar varredura'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
    width: 1,
    height: 30,
    margin: const EdgeInsets.symmetric(horizontal: 12),
    color: AppColors.border,
  );
}

class _Value extends StatelessWidget {
  const _Value({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: color,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 8,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({required this.device, required this.onTap});

  final LanDevice device;
  final VoidCallback onTap;

  IconData get _icon {
    if (device.isGateway) return Icons.router_rounded;
    if (device.openPorts.contains(9100)) return Icons.print_rounded;
    if (device.openPorts.contains(62078)) return Icons.phone_iphone_rounded;
    if (device.openPorts.contains(554) ||
        device.openPorts.contains(8008) ||
        device.openPorts.contains(32400)) {
      return Icons.tv_rounded;
    }
    final vendor = (device.vendor ?? '').toLowerCase();
    if (vendor.contains('espressif') ||
        vendor.contains('tuya') ||
        vendor.contains('philips')) {
      return Icons.sensors_rounded;
    }
    if (vendor.contains('apple') ||
        vendor.contains('samsung') ||
        vendor.contains('xiaomi') ||
        vendor.contains('motorola') ||
        vendor.contains('huawei')) {
      return Icons.smartphone_rounded;
    }
    if (vendor.contains('dell') ||
        vendor.contains('hp') ||
        vendor.contains('lenovo') ||
        vendor.contains('intel') ||
        vendor.contains('asus')) {
      return Icons.laptop_mac_rounded;
    }
    return Icons.devices_other_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      borderColor: device.isGateway
          ? AppColors.cyan.withValues(alpha: 0.35)
          : AppColors.borderSoft,
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Icon(_icon, size: 20, color: AppColors.cyan),
                  ),
                  Positioned(
                    right: 1,
                    bottom: 1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: device.isOnline
                            ? AppColors.success
                            : AppColors.textMuted,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            device.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (device.isGateway) ...[
                          const SizedBox(width: 5),
                          const StatusPill(
                            label: 'gateway',
                            color: AppColors.cyan,
                            showDot: false,
                          ),
                        ],
                        if (!device.isKnown) ...[
                          const SizedBox(width: 5),
                          const StatusPill(
                            label: 'novo',
                            color: AppColors.warning,
                            showDot: false,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${device.ip} · ${device.displayVendor}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    if (device.mac != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        OuiLookup.formatMac(device.mac),
                        style: const TextStyle(
                          fontSize: 9,
                          fontFamily: 'monospace',
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    device.isOnline ? 'ONLINE' : 'OFFLINE',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: device.isOnline
                          ? AppColors.success
                          : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    device.rttMs == null ? '—' : Formatters.ms(device.rttMs),
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (device.openPorts.isNotEmpty) ...[
            const SizedBox(height: 9),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 5,
                runSpacing: 4,
                children: [
                  for (final port in device.openPorts.take(5))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        ':$port',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.info,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeviceEditSheet extends ConsumerStatefulWidget {
  const _DeviceEditSheet({required this.device});

  final LanDevice device;

  @override
  ConsumerState<_DeviceEditSheet> createState() => _DeviceEditSheetState();
}

class _DeviceEditSheetState extends ConsumerState<_DeviceEditSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;
  late bool _known;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.device.customName ?? '',
    );
    _notesController = TextEditingController(text: widget.device.notes ?? '');
    _known = widget.device.isKnown;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref
        .read(deviceScannerProvider.notifier)
        .updateDevice(
          widget.device.ip,
          customName: _nameController.text.trim(),
          notes: _notesController.text.trim(),
          isKnown: _known,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover dispositivo?'),
        content: Text(
          '${widget.device.displayName} (${widget.device.ip}) será removido '
          'do histórico local.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref
        .read(deviceScannerProvider.notifier)
        .deleteDevice(widget.device.ip);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final device = widget.device;
    return Container(
      padding: EdgeInsets.fromLTRB(
        18,
        18,
        18,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.displayName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${device.ip} · ${device.displayVendor}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nome personalizado',
                hintText: 'Ex.: TV da sala',
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Observações',
                hintText: 'Anotações sobre este dispositivo',
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Dispositivo conhecido',
                style: TextStyle(fontSize: 13),
              ),
              subtitle: const Text(
                'Dispositivos desconhecidos aparecem nos alertas de segurança.',
                style: TextStyle(fontSize: 10, color: AppColors.textMuted),
              ),
              value: _known,
              onChanged: (value) => setState(() => _known = value),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Salvar'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(
                      color: AppColors.danger.withValues(alpha: 0.4),
                    ),
                  ),
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  label: const Text('Excluir'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
