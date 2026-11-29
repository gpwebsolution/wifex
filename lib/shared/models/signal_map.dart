class FloorMap {
  const FloorMap({
    this.id,
    required this.name,
    required this.imagePath,
    required this.width,
    required this.height,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String imagePath;
  final int width;
  final int height;
  final DateTime createdAt;

  double get aspectRatio => height == 0 ? 1 : width / height;

  factory FloorMap.fromDbMap(Map<String, dynamic> map) {
    return FloorMap(
      id: (map['id'] as num?)?.toInt(),
      name: (map['name'] as String?) ?? '',
      imagePath: (map['image_path'] as String?) ?? '',
      width: (map['width'] as num?)?.toInt() ?? 0,
      height: (map['height'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}

class SignalPoint {
  const SignalPoint({
    this.id,
    required this.mapId,
    required this.x,
    required this.y,
    required this.rssi,
    this.label = '',
    required this.createdAt,
  });

  final int? id;
  final int mapId;
  final double x;
  final double y;
  final int rssi;
  final String label;
  final DateTime createdAt;

  factory SignalPoint.fromDbMap(Map<String, dynamic> map) {
    return SignalPoint(
      id: (map['id'] as num?)?.toInt(),
      mapId: (map['map_id'] as num?)?.toInt() ?? 0,
      x: (map['x'] as num?)?.toDouble() ?? 0,
      y: (map['y'] as num?)?.toDouble() ?? 0,
      rssi: (map['rssi'] as num?)?.toInt() ?? -100,
      label: (map['label'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}
