import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/signal_map.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/signal_indicator.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import 'signal_mapper_controller.dart';

class SignalMapperPage extends ConsumerStatefulWidget {
  const SignalMapperPage({super.key});

  @override
  ConsumerState<SignalMapperPage> createState() => _SignalMapperPageState();
}

class _SignalMapperPageState extends ConsumerState<SignalMapperPage> {
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(signalMapperProvider.notifier).loadMaps();
    });
  }

  Future<void> _createMap() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final width = frame.image.width;
      final height = frame.image.height;
      frame.image.dispose();
      codec.dispose();

      if (!mounted) return;
      final nameController = TextEditingController(
        text: p.basenameWithoutExtension(file.path),
      );
      final name = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Nome do mapa'),
          content: TextField(
            controller: nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Ex.: Planta do apartamento',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(nameController.text.trim()),
              child: const Text('Criar mapa'),
            ),
          ],
        ),
      );
      nameController.dispose();
      if (name == null || name.isEmpty || !mounted) return;

      await ref
          .read(signalMapperProvider.notifier)
          .createMap(
            name: name,
            sourcePath: file.path,
            width: width,
            height: height,
          );
      if (!mounted) return;
      final error = ref.read(signalMapperProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível criar o mapa: $error')),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _addPoint(double x, double y) async {
    final rssi = ref.read(connectionProvider).value?.rssi;
    if (rssi == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'RSSI indisponível. Conecte-se a uma rede Wi-Fi e tente novamente.',
          ),
        ),
      );
      return;
    }
    final ok = await ref
        .read(signalMapperProvider.notifier)
        .addPoint(x: x, y: y, rssi: rssi);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ponto registrado: $rssi dBm')));
    } else {
      final error = ref.read(signalMapperProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      }
    }
  }

  Future<void> _deleteMap(FloorMap map) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir mapa?'),
        content: Text(
          'O mapa "${map.name}" e seus pontos de sinal serão removidos do '
          'dispositivo. A imagem copiada pelo WIFEX também será apagada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final id = map.id;
    if (id == null) return;
    await ref.read(signalMapperProvider.notifier).deleteMap(id);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(signalMapperProvider);
    final map = state.selectedMap;
    final rssi = ref.watch(connectionProvider).value?.rssi;

    return ToolPageScaffold(
      title: 'Signal Mapper',
      subtitle: 'Heatmap de cobertura por ambiente',
      icon: Icons.map_rounded,
      actions: [
        IconButton(
          tooltip: 'Novo mapa',
          onPressed: _creating ? null : _createMap,
          icon: _creating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_photo_alternate_outlined, size: 22),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.error != null) ...[
            InfoNote(
              title: 'Atenção',
              text: state.error!,
              icon: Icons.error_outline_rounded,
              color: AppColors.danger,
            ),
            const SizedBox(height: 12),
          ],
          if (state.loading && state.maps.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.maps.isEmpty)
            EmptyState(
              icon: Icons.map_outlined,
              title: 'Nenhum mapa criado',
              message:
                  'Importe uma planta, foto ou desenho do ambiente. Depois '
                  'toque em diferentes posições para registrar o RSSI atual e '
                  'formar o heatmap de cobertura.',
              action: FilledButton.icon(
                onPressed: _creating ? null : _createMap,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text('Criar mapa'),
              ),
            )
          else ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in state.maps) ...[
                    AppChip(
                      label: item.name,
                      selected: item.id == map?.id,
                      icon: Icons.map_outlined,
                      onTap: () => ref
                          .read(signalMapperProvider.notifier)
                          .selectMap(item),
                    ),
                    const SizedBox(width: 7),
                  ],
                  AppChip(
                    label: 'Novo',
                    icon: Icons.add_rounded,
                    onTap: _creating ? null : _createMap,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (map != null) ...[
              WifexCard(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                map.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${state.points.length} ponto(s) · '
                                '${map.width}×${map.height}px',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Excluir mapa',
                          onPressed: () => _deleteMap(map),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final height = width / math.max(map.aspectRatio, 0.2);
                        return GestureDetector(
                          onTapDown: (details) {
                            final x = details.localPosition.dx / width;
                            final y = details.localPosition.dy / height;
                            _addPoint(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: width,
                              height: height,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.file(
                                    File(map.imagePath),
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stack) {
                                      return Container(
                                        color: AppColors.surfaceHigh,
                                        alignment: Alignment.center,
                                        child: const Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.broken_image_outlined,
                                              color: AppColors.textMuted,
                                            ),
                                            SizedBox(height: 6),
                                            Text(
                                              'Imagem não encontrada',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  CustomPaint(
                                    painter: _HeatmapPainter(
                                      points: state.points,
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    right: 8,
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.background
                                                .withValues(alpha: 0.78),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: AppColors.border,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SignalDot(rssi: rssi, size: 7),
                                              const SizedBox(width: 6),
                                              Text(
                                                rssi == null
                                                    ? 'RSSI indisponível'
                                                    : '$rssi dBm',
                                                style: const TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.background
                                                .withValues(alpha: 0.78),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: AppColors.border,
                                            ),
                                          ),
                                          child: const Text(
                                            'TOQUE PARA MEDIR',
                                            style: TextStyle(
                                              fontSize: 7.5,
                                              letterSpacing: 1,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.cyan,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Toque em um ponto do mapa para registrar o RSSI atual. '
                      'Repita em vários locais para melhorar a estimativa.',
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.45,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _MapStats(points: state.points),
              const SizedBox(height: 14),
              const SectionHeader(
                title: 'Legenda do heatmap',
                subtitle: 'Qualidade estimada a partir do RSSI registrado',
              ),
              const _Legend(),
              const SizedBox(height: 16),
              SectionHeader(
                title: 'Pontos registrados',
                subtitle: '${state.points.length} medição(ões)',
              ),
              if (state.points.isEmpty)
                const InfoNote(
                  text:
                      'Nenhum ponto registrado neste mapa. Toque na imagem '
                      'para adicionar a primeira medição.',
                  icon: Icons.touch_app_outlined,
                )
              else
                WifexCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (
                        var index = 0;
                        index < state.points.length;
                        index++
                      ) ...[
                        _PointRow(
                          point: state.points[index],
                          index: index,
                          onDelete: state.points[index].id == null
                              ? null
                              : () => ref
                                    .read(signalMapperProvider.notifier)
                                    .deletePoint(state.points[index].id!),
                        ),
                        if (index < state.points.length - 1)
                          const Divider(height: 1, indent: 16, endIndent: 16),
                      ],
                    ],
                  ),
                ),
            ],
          ],
          const SizedBox(height: 16),
          const InfoNote(
            title: 'Como o heatmap é calculado',
            text:
                'Cada ponto recebe uma mancha radial proporcional à qualidade '
                'do RSSI. A imagem é apenas uma referência visual: paredes, '
                'móveis e interferência não são modelados. Para uma medição '
                'confiável, registre vários pontos no mesmo ambiente e evite '
                'movimentar o roteador durante a coleta.',
            icon: Icons.science_outlined,
          ),
        ],
      ),
    );
  }
}

class _MapStats extends StatelessWidget {
  const _MapStats({required this.points});

  final List<SignalPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }
    final values = points.map((point) => point.rssi).toList()..sort();
    final average = values.reduce((a, b) => a + b) / values.length;
    final best = values.last;
    final worst = values.first;
    return Row(
      children: [
        Expanded(
          child: StatTile(
            label: 'Média',
            value: average.toStringAsFixed(0),
            unit: 'dBm',
            icon: Icons.analytics_outlined,
            accent: AppColors.signalColor(average.round()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: StatTile(
            label: 'Melhor',
            value: '$best',
            unit: 'dBm',
            icon: Icons.trending_up_rounded,
            accent: AppColors.signalColor(best),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: StatTile(
            label: 'Pior',
            value: '$worst',
            unit: 'dBm',
            icon: Icons.trending_down_rounded,
            accent: AppColors.signalColor(worst),
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    const items = [
      ('Excelente', -50),
      ('Boa', -62),
      ('Razoável', -72),
      ('Fraca', -82),
      ('Crítica', -95),
    ];
    return WifexCard(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          for (final item in items)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.signalColor(item.$2),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '${item.$1} (${item.$2})',
                  style: const TextStyle(
                    fontSize: 9,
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

class _PointRow extends StatelessWidget {
  const _PointRow({
    required this.point,
    required this.index,
    required this.onDelete,
  });

  final SignalPoint point;
  final int index;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      child: Row(
        children: [
          SignalBars(rssi: point.rssi),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ponto ${index + 1} · ${point.rssi} dBm',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'x ${(point.x * 100).toStringAsFixed(0)}% · '
                  'y ${(point.y * 100).toStringAsFixed(0)}% · '
                  '${Formatters.time(point.createdAt)}',
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Excluir ponto',
            onPressed: onDelete,
            icon: const Icon(
              Icons.close_rounded,
              size: 17,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  const _HeatmapPainter({required this.points});

  final List<SignalPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    for (final point in points) {
      final center = Offset(point.x * size.width, point.y * size.height);
      final radius = math.min(size.width, size.height) * 0.18;
      final color = AppColors.signalColor(point.rssi);
      final rect = Rect.fromCircle(center: center, radius: radius);
      final shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.48),
          color.withValues(alpha: 0.18),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = shader
          ..blendMode = BlendMode.screen,
      );
      canvas.drawCircle(center, 4.5, Paint()..color = color);
      canvas.drawCircle(
        center,
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeatmapPainter oldDelegate) {
    if (oldDelegate.points.length != points.length) return true;
    for (var index = 0; index < points.length; index++) {
      final a = oldDelegate.points[index];
      final b = points[index];
      if (a.id != b.id || a.x != b.x || a.y != b.y || a.rssi != b.rssi) {
        return true;
      }
    }
    return false;
  }
}
