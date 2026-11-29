import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class WifiPermissionResult {
  const WifiPermissionResult({
    required this.granted,
    required this.permanentlyDenied,
    required this.sdkInt,
    required this.message,
  });

  final bool granted;
  final bool permanentlyDenied;
  final int sdkInt;
  final String message;
}

class PermissionService {
  PermissionService({DeviceInfoPlugin? deviceInfo})
    : _deviceInfo = deviceInfo ?? DeviceInfoPlugin();

  final DeviceInfoPlugin _deviceInfo;
  int? _cachedSdk;

  Future<int> androidSdk() async {
    if (_cachedSdk != null) return _cachedSdk!;
    if (!Platform.isAndroid) {
      _cachedSdk = 0;
      return 0;
    }
    final info = await _deviceInfo.androidInfo;
    _cachedSdk = info.version.sdkInt;
    return _cachedSdk!;
  }

  Future<bool> hasWifiPermissions() async {
    if (!Platform.isAndroid) return true;
    final sdk = await androidSdk();
    final location = await Permission.locationWhenInUse.status;
    if (sdk >= 33) {
      final nearby = await Permission.nearbyWifiDevices.status;
      return nearby.isGranted && location.isGranted;
    }
    return location.isGranted;
  }

  Future<WifiPermissionResult> requestWifiPermissions() async {
    if (!Platform.isAndroid) {
      return const WifiPermissionResult(
        granted: true,
        permanentlyDenied: false,
        sdkInt: 0,
        message: 'Plataforma não Android: permissões não necessárias.',
      );
    }
    final sdk = await androidSdk();
    final permissions = <Permission>[
      Permission.locationWhenInUse,
      if (sdk >= 33) Permission.nearbyWifiDevices,
    ];
    final statuses = await permissions.request();
    final granted = statuses.values.every((status) => status.isGranted);
    final permanentlyDenied = statuses.values.any(
      (status) => status.isPermanentlyDenied,
    );
    final String message;
    if (granted) {
      message = sdk >= 33
          ? 'Permissões de dispositivos Wi-Fi próximos e localização concedidas.'
          : 'Permissão de localização concedida.';
    } else if (permanentlyDenied) {
      message =
          'Permissão negada permanentemente. Abra as configurações do Android '
          'e permita Localização e Dispositivos próximos para o WIFEX.';
    } else {
      message =
          'Sem essas permissões o Android oculta SSID, BSSID e resultados de '
          'varredura Wi-Fi.';
    }
    return WifiPermissionResult(
      granted: granted,
      permanentlyDenied: permanentlyDenied,
      sdkInt: sdk,
      message: message,
    );
  }

  Future<bool> openSettings() => openAppSettings();
}
