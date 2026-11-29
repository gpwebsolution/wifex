import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../constants/app_constants.dart';
import '../errors/app_exception.dart';
import '../../shared/models/speed_test_result.dart';
import 'http_service.dart';

class SpeedTestMeta {
  const SpeedTestMeta({this.city, this.country, this.colo, this.asn});

  final String? city;
  final String? country;
  final String? colo;
  final String? asn;

  String? get label {
    final parts = <String>[];
    if (city != null && city!.isNotEmpty) parts.add(city!);
    if (country != null && country!.isNotEmpty) parts.add(country!);
    if (colo != null && colo!.isNotEmpty) parts.add('colo $colo');
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class SpeedTestCancelled implements Exception {
  const SpeedTestCancelled();
}

class SpeedTestService {
  SpeedTestService({required HttpService http}) : _http = http;

  final HttpService _http;

  String normalizeServer(String value) {
    var server = value.trim();
    if (server.isEmpty) return AppConstants.defaultSpeedTestServer;
    if (!server.startsWith('http://') && !server.startsWith('https://')) {
      server = 'https://$server';
    }
    while (server.endsWith('/')) {
      server = server.substring(0, server.length - 1);
    }
    final uri = Uri.tryParse(server);
    if (uri == null || uri.host.isEmpty) {
      throw const ValidationException('Servidor de speed test inválido.');
    }
    return server;
  }

  Future<SpeedTestMeta> fetchMeta(String server) async {
    try {
      final response = await _http.dio.get<Map<String, dynamic>>(
        '$server/meta',
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final data = response.data ?? const {};
      return SpeedTestMeta(
        city: data['city'] as String?,
        country: data['country'] as String?,
        colo: data['colo'] as String?,
        asn: data['asOrganization'] as String?,
      );
    } catch (_) {
      return const SpeedTestMeta();
    }
  }

  Future<SpeedTestResult> run({
    String server = AppConstants.defaultSpeedTestServer,
    void Function(SpeedTestProgress progress)? onProgress,
    bool Function()? isCancelled,
    CancelToken? cancelToken,
  }) async {
    final base = normalizeServer(server);
    final stopwatch = Stopwatch()..start();
    final token = cancelToken ?? CancelToken();

    void checkCancelled() {
      if (isCancelled?.call() ?? false) {
        if (!token.isCancelled) {
          token.cancel('Cancelado pelo usuário');
        }
        throw const SpeedTestCancelled();
      }
    }

    onProgress?.call(
      const SpeedTestProgress(phase: SpeedTestPhase.meta, message: 'Servidor'),
    );
    final meta = await fetchMeta(base);
    checkCancelled();

    onProgress?.call(
      const SpeedTestProgress(
        phase: SpeedTestPhase.latency,
        message: 'Medindo latência',
      ),
    );
    final latency = await _measureLatency(base, token, checkCancelled);

    onProgress?.call(
      SpeedTestProgress(
        phase: SpeedTestPhase.download,
        pingMs: latency.pingMs,
        jitterMs: latency.jitterMs,
        lossPercent: latency.lossPercent,
        message: 'Testando download',
      ),
    );
    final download = await _measureDownload(
      base,
      token,
      checkCancelled,
      onProgress,
      latency,
    );

    onProgress?.call(
      SpeedTestProgress(
        phase: SpeedTestPhase.upload,
        downloadMbps: download.mbps,
        pingMs: latency.pingMs,
        jitterMs: latency.jitterMs,
        lossPercent: latency.lossPercent,
        message: 'Testando upload',
      ),
    );
    final upload = await _measureUpload(
      base,
      token,
      checkCancelled,
      onProgress,
      latency,
      download,
    );

    stopwatch.stop();
    final result = SpeedTestResult(
      downloadMbps: download.mbps,
      uploadMbps: upload.mbps,
      pingMs: latency.pingMs,
      jitterMs: latency.jitterMs,
      lossPercent: latency.lossPercent,
      server: base,
      serverLocation: meta.label,
      downloadSamples: download.samples,
      uploadSamples: upload.samples,
      durationMs: stopwatch.elapsedMilliseconds,
      createdAt: DateTime.now(),
    );
    onProgress?.call(
      SpeedTestProgress(
        phase: SpeedTestPhase.finished,
        fraction: 1,
        downloadMbps: result.downloadMbps,
        uploadMbps: result.uploadMbps,
        pingMs: result.pingMs,
        jitterMs: result.jitterMs,
        lossPercent: result.lossPercent,
        message: 'Concluído',
      ),
    );
    return result;
  }

  Future<_Latency> _measureLatency(
    String base,
    CancelToken token,
    void Function() checkCancelled,
  ) async {
    final samples = <double>[];
    var failures = 0;
    const attempts = 8;
    for (var i = 0; i < attempts; i++) {
      checkCancelled();
      final stopwatch = Stopwatch()..start();
      try {
        await _http.dio.get<List<int>>(
          '$base/__down',
          queryParameters: {'bytes': 0},
          cancelToken: token,
          options: Options(
            responseType: ResponseType.bytes,
            receiveTimeout: const Duration(seconds: 5),
            headers: const {'Cache-Control': 'no-store'},
          ),
        );
        stopwatch.stop();
        samples.add(stopwatch.elapsedMicroseconds / 1000.0);
      } catch (error) {
        if (error is DioException && error.type == DioExceptionType.cancel) {
          throw const SpeedTestCancelled();
        }
        failures++;
      }
    }
    if (samples.isEmpty) {
      throw const NetworkException(
        'Não foi possível medir a latência do servidor de speed test.',
      );
    }
    final avg = samples.reduce((a, b) => a + b) / samples.length;
    var jitterSum = 0.0;
    for (var i = 1; i < samples.length; i++) {
      jitterSum += (samples[i] - samples[i - 1]).abs();
    }
    final jitter = samples.length > 1 ? jitterSum / (samples.length - 1) : 0.0;
    return _Latency(
      pingMs: avg,
      jitterMs: jitter,
      lossPercent: failures / attempts * 100,
    );
  }

  Future<_Transfer> _measureDownload(
    String base,
    CancelToken token,
    void Function() checkCancelled,
    void Function(SpeedTestProgress)? onProgress,
    _Latency latency,
  ) async {
    const bytes = AppConstants.speedTestDownloadBytes;
    final stopwatch = Stopwatch()..start();
    var received = 0;
    var lastBytes = 0;
    var lastMs = 0;
    final samples = <double>[];

    final response = await _http.dio.get<ResponseBody>(
      '$base/__down',
      queryParameters: {'bytes': bytes},
      cancelToken: token,
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(seconds: 60),
        headers: const {'Cache-Control': 'no-store'},
      ),
    );
    final body = response.data;
    if (body == null) {
      throw const NetworkException('Servidor não retornou dados de download.');
    }

    await for (final chunk in body.stream) {
      checkCancelled();
      received += chunk.length;
      final now = stopwatch.elapsedMilliseconds;
      if (now - lastMs >= 250) {
        final deltaBytes = received - lastBytes;
        final deltaSeconds = (now - lastMs) / 1000.0;
        if (deltaSeconds > 0) {
          final mbps = deltaBytes * 8 / deltaSeconds / 1000000.0;
          samples.add(mbps);
          onProgress?.call(
            SpeedTestProgress(
              phase: SpeedTestPhase.download,
              fraction: (received / bytes).clamp(0, 1).toDouble(),
              currentMbps: mbps,
              pingMs: latency.pingMs,
              jitterMs: latency.jitterMs,
              lossPercent: latency.lossPercent,
              message: 'Download em andamento',
            ),
          );
        }
        lastBytes = received;
        lastMs = now;
      }
    }
    stopwatch.stop();
    final seconds = max(stopwatch.elapsedMicroseconds / 1000000.0, 0.001);
    final mbps = received * 8 / seconds / 1000000.0;
    return _Transfer(mbps: mbps, samples: samples);
  }

  Future<_Transfer> _measureUpload(
    String base,
    CancelToken token,
    void Function() checkCancelled,
    void Function(SpeedTestProgress)? onProgress,
    _Latency latency,
    _Transfer download,
  ) async {
    const bytes = AppConstants.speedTestUploadBytes;
    final payload = _randomBytes(bytes);
    final stopwatch = Stopwatch()..start();
    final samples = <double>[];
    var lastSent = 0;
    var lastMs = 0;

    await _http.dio.post<void>(
      '$base/__up',
      data: payload,
      cancelToken: token,
      options: Options(
        responseType: ResponseType.plain,
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 30),
        headers: const {
          Headers.contentTypeHeader: 'application/octet-stream',
          'Cache-Control': 'no-store',
        },
      ),
      onSendProgress: (sent, total) {
        final now = stopwatch.elapsedMilliseconds;
        if (now - lastMs >= 250) {
          final deltaBytes = sent - lastSent;
          final deltaSeconds = (now - lastMs) / 1000.0;
          if (deltaSeconds > 0) {
            final mbps = deltaBytes * 8 / deltaSeconds / 1000000.0;
            samples.add(mbps);
            onProgress?.call(
              SpeedTestProgress(
                phase: SpeedTestPhase.upload,
                fraction: total > 0 ? (sent / total).clamp(0, 1).toDouble() : 0,
                currentMbps: mbps,
                downloadMbps: download.mbps,
                pingMs: latency.pingMs,
                jitterMs: latency.jitterMs,
                lossPercent: latency.lossPercent,
                message: 'Upload em andamento',
              ),
            );
          }
          lastSent = sent;
          lastMs = now;
        }
      },
    );
    checkCancelled();
    stopwatch.stop();
    final seconds = max(stopwatch.elapsedMicroseconds / 1000000.0, 0.001);
    final mbps = bytes * 8 / seconds / 1000000.0;
    return _Transfer(mbps: mbps, samples: samples);
  }

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    final data = Uint8List(length);
    for (var i = 0; i < length; i++) {
      data[i] = random.nextInt(256);
    }
    return data;
  }
}

class _Latency {
  const _Latency({
    required this.pingMs,
    required this.jitterMs,
    required this.lossPercent,
  });

  final double pingMs;
  final double jitterMs;
  final double lossPercent;
}

class _Transfer {
  const _Transfer({required this.mbps, required this.samples});

  final double mbps;
  final List<double> samples;
}
