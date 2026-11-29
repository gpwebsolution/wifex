import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../errors/app_exception.dart';

class HttpTestResult {
  const HttpTestResult({
    required this.url,
    required this.finalUrl,
    required this.method,
    required this.durationMs,
    required this.statusCode,
    required this.headers,
    this.sizeBytes = 0,
    this.server,
    this.error,
    this.redirected = false,
  });

  final String url;
  final String finalUrl;
  final String method;
  final int durationMs;
  final int statusCode;
  final Map<String, List<String>> headers;
  final int sizeBytes;
  final String? server;
  final String? error;
  final bool redirected;

  bool get success => error == null && statusCode >= 200 && statusCode < 400;
}

class HttpService {
  HttpService({Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 25),
              sendTimeout: const Duration(seconds: 25),
              headers: const {
                'User-Agent': 'WIFEX/1.0 (Advanced Network Suite)',
                'Accept': '*/*',
              },
              followRedirects: true,
              validateStatus: (_) => true,
            ),
          );

  final Dio dio;

  Future<String?> fetchPublicIp() async {
    try {
      final response = await dio.get<String>(
        'https://api.ipify.org',
        queryParameters: {'format': 'json'},
        options: Options(responseType: ResponseType.plain),
      );
      final data = response.data;
      if (data == null || data.trim().isEmpty) return null;
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map && decoded['ip'] is String) {
          return decoded['ip'] as String;
        }
      } catch (_) {
        final value = data.trim();
        if (RegExp(r'^[0-9a-fA-F:.]+$').hasMatch(value)) return value;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<HttpTestResult> testUrl(
    String url, {
    String method = 'GET',
    int maxBodyBytes = 2 * 1024 * 1024,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final response = await dio.request<ResponseBody>(
        url,
        options: Options(
          method: method,
          responseType: ResponseType.stream,
          followRedirects: true,
        ),
      );
      var size = 0;
      final body = response.data;
      if (body != null) {
        await for (final chunk in body.stream) {
          size += chunk.length;
          if (size >= maxBodyBytes) break;
        }
      }
      stopwatch.stop();
      final requestUri = Uri.tryParse(url);
      final finalUri = response.realUri;
      return HttpTestResult(
        url: url,
        finalUrl: finalUri.toString(),
        method: method,
        durationMs: stopwatch.elapsedMilliseconds,
        statusCode: response.statusCode ?? 0,
        headers: response.headers.map,
        sizeBytes: size,
        server: response.headers.value('server'),
        redirected:
            requestUri != null &&
            (requestUri.host != finalUri.host ||
                requestUri.path != finalUri.path),
      );
    } on DioException catch (error) {
      stopwatch.stop();
      return HttpTestResult(
        url: url,
        finalUrl: url,
        method: method,
        durationMs: stopwatch.elapsedMilliseconds,
        statusCode: 0,
        headers: const {},
        error: _describeDio(error),
      );
    }
  }

  String _describeDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        return 'Tempo de conexão esgotado.';
      case DioExceptionType.receiveTimeout:
        return 'Tempo de resposta esgotado.';
      case DioExceptionType.sendTimeout:
        return 'Tempo de envio esgotado.';
      case DioExceptionType.connectionError:
        return 'Não foi possível conectar ao servidor.';
      case DioExceptionType.badCertificate:
        return 'Certificado TLS inválido.';
      case DioExceptionType.cancel:
        return 'Requisição cancelada.';
      case DioExceptionType.badResponse:
        return 'Resposta HTTP inválida.';
      case DioExceptionType.transformTimeout:
        return 'Tempo esgotado ao processar a resposta.';
      case DioExceptionType.unknown:
        return error.message ?? 'Falha de rede.';
    }
  }

  Future<Uint8List> downloadBytes(
    String url, {
    int maxBytes = 8 * 1024 * 1024,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await dio.get<List<int>>(
        url,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {'Cache-Control': 'no-store'},
        ),
      );
      final bytes = response.data;
      if (bytes == null) {
        throw const NetworkException('Resposta vazia do servidor.');
      }
      if (bytes.length > maxBytes) {
        return Uint8List.fromList(bytes.sublist(0, maxBytes));
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (error) {
      throw NetworkException(_describeDio(error));
    }
  }
}
