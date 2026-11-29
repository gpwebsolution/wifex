import 'dart:io';

import 'package:flutter/services.dart';

import '../constants/app_constants.dart';
import '../errors/app_exception.dart';
import '../network/oui_lookup.dart';
import '../../shared/models/network_models.dart';
import '../../shared/models/wifi_network.dart';

class NativeBridge {
  NativeBridge({MethodChannel? methods, EventChannel? events})
    : _methods = methods ?? const MethodChannel(AppConstants.nativeChannel),
      _events = events ?? const EventChannel(AppConstants.wifiEventChannel);

  final MethodChannel _methods;
  final EventChannel _events;
  final OuiLookup _oui = const OuiLookup();

  bool get isSupported => !Platform.isAndroid ? false : true;

  void _ensureAndroid() {
    if (!Platform.isAndroid) {
      throw const NativeException(
        'Este recurso usa APIs nativas do Android e não está disponível '
        'nesta plataforma.',
      );
    }
  }

  Future<Map<String, dynamic>> getConnectionInfo() async {
    _ensureAndroid();
    try {
      final result = await _methods.invokeMethod<Map<dynamic, dynamic>>(
        'getConnectionInfo',
      );
      return Map<String, dynamic>.from(result ?? const {});
    } on PlatformException catch (error) {
      throw NativeException(
        error.message ?? 'Falha ao obter informações da conexão.',
        details: error.code,
      );
    }
  }

  Future<Map<String, dynamic>> getCapabilities() async {
    _ensureAndroid();
    try {
      final result = await _methods.invokeMethod<Map<dynamic, dynamic>>(
        'getCapabilities',
      );
      return Map<String, dynamic>.from(result ?? const {});
    } on PlatformException catch (error) {
      throw NativeException(
        error.message ?? 'Falha ao obter capacidades do dispositivo.',
        details: error.code,
      );
    }
  }

  Future<Map<String, dynamic>> scanWifi({bool forceRefresh = true}) async {
    _ensureAndroid();
    try {
      final result = await _methods.invokeMethod<Map<dynamic, dynamic>>(
        'scanWifi',
        {'forceRefresh': forceRefresh},
      );
      return Map<String, dynamic>.from(result ?? const {});
    } on PlatformException catch (error) {
      throw NativeException(
        error.message ?? 'Falha ao executar a varredura Wi-Fi.',
        details: error.code,
      );
    }
  }

  Future<Map<String, dynamic>> getNetworkInterface() async {
    _ensureAndroid();
    try {
      final result = await _methods.invokeMethod<Map<dynamic, dynamic>>(
        'getNetworkInterface',
      );
      return Map<String, dynamic>.from(result ?? const {});
    } on PlatformException catch (error) {
      throw NativeException(
        error.message ?? 'Falha ao obter dados da interface de rede.',
        details: error.code,
      );
    }
  }

  Future<PingReport> ping(
    String host, {
    int count = AppConstants.defaultPingCount,
    int timeoutSeconds = 4,
  }) async {
    _ensureAndroid();
    try {
      final result = await _methods.invokeMethod<Map<dynamic, dynamic>>(
        'ping',
        {'host': host, 'count': count, 'timeoutSeconds': timeoutSeconds},
      );
      return PingReport.fromNative(
        Map<String, dynamic>.from(result ?? const {}),
      );
    } on PlatformException catch (error) {
      return PingReport.failure(
        host,
        error.message ?? 'Falha ao executar ping.',
      );
    }
  }

  Future<TracerouteReport> traceroute(
    String host, {
    int maxHops = AppConstants.defaultTracerouteHops,
    int timeoutSeconds = 1,
  }) async {
    _ensureAndroid();
    try {
      final result = await _methods.invokeMethod<Map<dynamic, dynamic>>(
        'traceroute',
        {'host': host, 'maxHops': maxHops, 'timeoutSeconds': timeoutSeconds},
      );
      return TracerouteReport.fromNative(
        Map<String, dynamic>.from(result ?? const {}),
      );
    } on PlatformException catch (error) {
      throw NativeException(
        error.message ?? 'Falha ao executar traceroute.',
        details: error.code,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getArpTable() async {
    _ensureAndroid();
    try {
      final result = await _methods.invokeMethod<List<dynamic>>('getArpTable');
      return (result ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    } on PlatformException {
      return const [];
    }
  }

  Future<void> openWifiSettings() async {
    _ensureAndroid();
    try {
      await _methods.invokeMethod<void>('openWifiSettings');
    } on PlatformException catch (error) {
      throw NativeException(
        error.message ?? 'Não foi possível abrir as configurações de Wi-Fi.',
      );
    }
  }

  Stream<ConnectionSnapshot> watchConnection() {
    if (!Platform.isAndroid) {
      return Stream.error(
        const NativeException('Monitor de conexão disponível no Android.'),
      );
    }
    return _events.receiveBroadcastStream().map((event) {
      final map = Map<String, dynamic>.from(event as Map);
      return ConnectionSnapshot.fromNative(map);
    });
  }

  WifiNetwork mapWifiNetwork(
    Map<String, dynamic> map, {
    bool connected = false,
  }) {
    final bssid = (map['bssid'] as String?) ?? '';
    return WifiNetwork.fromNative(
      map,
      vendor: _oui.lookup(bssid),
      isConnected: connected,
    );
  }
}
