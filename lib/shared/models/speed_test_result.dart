class SpeedTestResult {
  const SpeedTestResult({
    required this.downloadMbps,
    required this.uploadMbps,
    required this.pingMs,
    required this.jitterMs,
    required this.lossPercent,
    required this.server,
    required this.createdAt,
    this.serverLocation,
    this.downloadSamples = const [],
    this.uploadSamples = const [],
    this.durationMs = 0,
  });

  final double downloadMbps;
  final double uploadMbps;
  final double pingMs;
  final double jitterMs;
  final double lossPercent;
  final String server;
  final String? serverLocation;
  final DateTime createdAt;
  final List<double> downloadSamples;
  final List<double> uploadSamples;
  final int durationMs;

  Map<String, dynamic> toDbMap() => {
    'download_mbps': downloadMbps,
    'upload_mbps': uploadMbps,
    'ping_ms': pingMs,
    'jitter_ms': jitterMs,
    'loss_percent': lossPercent,
    'server': server,
    'server_location': serverLocation,
    'download_samples': downloadSamples.join(','),
    'upload_samples': uploadSamples.join(','),
    'duration_ms': durationMs,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory SpeedTestResult.fromDbMap(Map<String, dynamic> map) {
    List<double> parseSamples(dynamic raw) {
      if (raw is! String || raw.isEmpty) return const [];
      return raw
          .split(',')
          .map((e) => double.tryParse(e))
          .whereType<double>()
          .toList(growable: false);
    }

    return SpeedTestResult(
      downloadMbps: (map['download_mbps'] as num?)?.toDouble() ?? 0,
      uploadMbps: (map['upload_mbps'] as num?)?.toDouble() ?? 0,
      pingMs: (map['ping_ms'] as num?)?.toDouble() ?? 0,
      jitterMs: (map['jitter_ms'] as num?)?.toDouble() ?? 0,
      lossPercent: (map['loss_percent'] as num?)?.toDouble() ?? 0,
      server: (map['server'] as String?) ?? '',
      serverLocation: map['server_location'] as String?,
      downloadSamples: parseSamples(map['download_samples']),
      uploadSamples: parseSamples(map['upload_samples']),
      durationMs: (map['duration_ms'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'downloadMbps': downloadMbps,
    'uploadMbps': uploadMbps,
    'pingMs': pingMs,
    'jitterMs': jitterMs,
    'lossPercent': lossPercent,
    'server': server,
    'serverLocation': serverLocation,
    'createdAt': createdAt.toIso8601String(),
    'durationMs': durationMs,
  };
}

enum SpeedTestPhase { idle, meta, latency, download, upload, finished, error }

class SpeedTestProgress {
  const SpeedTestProgress({
    required this.phase,
    this.fraction = 0,
    this.currentMbps = 0,
    this.downloadMbps = 0,
    this.uploadMbps = 0,
    this.pingMs = 0,
    this.jitterMs = 0,
    this.lossPercent = 0,
    this.message = '',
  });

  final SpeedTestPhase phase;
  final double fraction;
  final double currentMbps;
  final double downloadMbps;
  final double uploadMbps;
  final double pingMs;
  final double jitterMs;
  final double lossPercent;
  final String message;
}
