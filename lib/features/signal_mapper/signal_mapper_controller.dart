import 'dart:io';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/errors/app_exception.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/signal_map.dart';
import '../../shared/providers/core_providers.dart';

class SignalMapperState {
  const SignalMapperState({
    this.maps = const [],
    this.selectedMap,
    this.points = const [],
    this.loading = false,
    this.saving = false,
    this.error,
  });

  final List<FloorMap> maps;
  final FloorMap? selectedMap;
  final List<SignalPoint> points;
  final bool loading;
  final bool saving;
  final String? error;

  bool get hasMap => selectedMap != null;

  SignalMapperState copyWith({
    List<FloorMap>? maps,
    FloorMap? selectedMap,
    bool clearSelectedMap = false,
    List<SignalPoint>? points,
    bool? loading,
    bool? saving,
    String? error,
    bool clearError = false,
  }) {
    return SignalMapperState(
      maps: maps ?? this.maps,
      selectedMap: clearSelectedMap ? null : (selectedMap ?? this.selectedMap),
      points: points ?? this.points,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final signalMapperProvider =
    NotifierProvider<SignalMapperController, SignalMapperState>(
      SignalMapperController.new,
    );

class SignalMapperController extends Notifier<SignalMapperState> {
  @override
  SignalMapperState build() => const SignalMapperState();

  Future<void> loadMaps() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final maps = await ref.read(databaseProvider).getMaps();
      state = state.copyWith(maps: maps, loading: false);
      if (maps.isNotEmpty && state.selectedMap == null) {
        await selectMap(maps.first);
      }
    } catch (error) {
      state = state.copyWith(loading: false, error: describeError(error));
    }
  }

  Future<void> selectMap(FloorMap map) async {
    state = state.copyWith(
      selectedMap: map,
      points: const [],
      clearError: true,
    );
    final id = map.id;
    if (id == null) return;
    try {
      final points = await ref.read(databaseProvider).getSignalPoints(id);
      state = state.copyWith(points: points);
    } catch (error) {
      state = state.copyWith(error: describeError(error));
    }
  }

  Future<FloorMap?> createMap({
    required String name,
    required String sourcePath,
    required int width,
    required int height,
  }) async {
    if (state.saving) return null;
    state = state.copyWith(saving: true, clearError: true);
    try {
      final directory = await getApplicationDocumentsDirectory();
      final mapsDirectory = Directory(p.join(directory.path, 'wifex_maps'));
      if (!await mapsDirectory.exists()) {
        await mapsDirectory.create(recursive: true);
      }
      final extension = p.extension(sourcePath).isEmpty
          ? '.jpg'
          : p.extension(sourcePath).toLowerCase();
      final destination = p.join(
        mapsDirectory.path,
        'map_${DateTime.now().microsecondsSinceEpoch}$extension',
      );
      await File(sourcePath).copy(destination);

      final map = FloorMap(
        name: name.trim().isEmpty ? 'Mapa sem nome' : name.trim(),
        imagePath: destination,
        width: width,
        height: height,
        createdAt: DateTime.now(),
      );
      final id = await ref.read(databaseProvider).insertMap(map);
      final created = FloorMap(
        id: id,
        name: map.name,
        imagePath: map.imagePath,
        width: map.width,
        height: map.height,
        createdAt: map.createdAt,
      );
      final maps = await ref.read(databaseProvider).getMaps();
      state = state.copyWith(maps: maps, saving: false);
      await selectMap(created);
      return created;
    } catch (error) {
      state = state.copyWith(saving: false, error: describeError(error));
      return null;
    }
  }

  Future<bool> addPoint({
    required double x,
    required double y,
    required int rssi,
    String label = '',
  }) async {
    final map = state.selectedMap;
    final mapId = map?.id;
    if (map == null || mapId == null) {
      state = state.copyWith(error: 'Selecione ou crie um mapa primeiro.');
      return false;
    }
    state = state.copyWith(saving: true, clearError: true);
    try {
      final point = SignalPoint(
        mapId: mapId,
        x: x.clamp(0.0, 1.0),
        y: y.clamp(0.0, 1.0),
        rssi: rssi,
        label: label,
        createdAt: DateTime.now(),
      );
      await ref.read(databaseProvider).insertSignalPoint(point);
      final points = await ref.read(databaseProvider).getSignalPoints(mapId);
      state = state.copyWith(points: points, saving: false);
      await ref
          .read(databaseProvider)
          .insertHistory(
            HistoryEntry(
              kind: HistoryKind.signalMap,
              title: 'Mapa de sinal · ${map.name}',
              subtitle: '$rssi dBm · ponto registrado',
              payload: {
                'mapId': mapId,
                'mapName': map.name,
                'x': point.x,
                'y': point.y,
                'rssi': point.rssi,
                'points': points.length,
              },
              createdAt: point.createdAt,
            ),
          );
      return true;
    } catch (error) {
      state = state.copyWith(saving: false, error: describeError(error));
      return false;
    }
  }

  Future<void> deletePoint(int id) async {
    try {
      await ref.read(databaseProvider).deleteSignalPoint(id);
      final mapId = state.selectedMap?.id;
      if (mapId == null) return;
      final points = await ref.read(databaseProvider).getSignalPoints(mapId);
      state = state.copyWith(points: points);
    } catch (error) {
      state = state.copyWith(error: describeError(error));
    }
  }

  Future<void> deleteMap(int id) async {
    try {
      final map = state.maps.where((item) => item.id == id).firstOrNull;
      await ref.read(databaseProvider).deleteMap(id);
      if (map != null) {
        try {
          final file = File(map.imagePath);
          if (await file.exists()) await file.delete();
        } catch (_) {
          // A imagem pode ter sido removida externamente.
        }
      }
      final maps = await ref.read(databaseProvider).getMaps();
      state = state.copyWith(
        maps: maps,
        clearSelectedMap: true,
        points: const [],
      );
      if (maps.isNotEmpty) {
        await selectMap(maps.first);
      }
    } catch (error) {
      state = state.copyWith(error: describeError(error));
    }
  }

  void clearError() {
    if (state.error != null) state = state.copyWith(clearError: true);
  }
}
