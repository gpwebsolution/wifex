import '../errors/app_exception.dart';
import '../permissions/permission_service.dart';
import '../../shared/models/network_models.dart';
import '../../shared/models/wifi_network.dart';
import 'native_bridge.dart';

class WifiRepository {
  WifiRepository({
    required NativeBridge bridge,
    required PermissionService permissions,
  }) : _bridge = bridge,
       _permissions = permissions;

  final NativeBridge _bridge;
  final PermissionService _permissions;

  Future<WifiPermissionResult> ensurePermissions() =>
      _permissions.requestWifiPermissions();

  Future<bool> hasPermissions() => _permissions.hasWifiPermissions();

  Future<ConnectionSnapshot> connection() async {
    final map = await _bridge.getConnectionInfo();
    return ConnectionSnapshot.fromNative(map);
  }

  Future<DeviceCapabilities> capabilities() async {
    final map = await _bridge.getCapabilities();
    return DeviceCapabilities.fromNative(map);
  }

  Stream<ConnectionSnapshot> watchConnection() => _bridge.watchConnection();

  Future<WifiScanResponse> scan({bool forceRefresh = true}) async {
    final permission = await _permissions.requestWifiPermissions();
    if (!permission.granted) {
      throw PermissionException(
        'Permissões Wi-Fi não concedidas.',
        details: permission.message,
      );
    }

    ConnectionSnapshot? current;
    try {
      current = await connection();
    } catch (_) {
      current = null;
    }

    final raw = await _bridge.scanWifi(forceRefresh: forceRefresh);
    final listRaw = raw['networks'];
    final networks = <WifiNetwork>[];
    if (listRaw is List) {
      for (final item in listRaw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final bssid = (map['bssid'] as String?) ?? '';
        final connected =
            current != null &&
            ((current.bssid.isNotEmpty && bssid == current.bssid) ||
                (current.ssid.isNotEmpty &&
                    (map['ssid'] as String?) == current.ssid));
        networks.add(_bridge.mapWifiNetwork(map, connected: connected));
      }
    }
    networks.sort((a, b) => b.rssi.compareTo(a.rssi));
    return WifiScanResponse(
      networks: networks,
      scanStarted: (raw['scanStarted'] as bool?) ?? false,
      fromCache: (raw['fromCache'] as bool?) ?? true,
      error: raw['error'] as String?,
    );
  }

  Future<NetworkInterfaceInfo> networkInterface() async {
    final map = await _bridge.getNetworkInterface();
    return NetworkInterfaceInfo.fromNative(map);
  }

  Future<List<Map<String, dynamic>>> arpTable() => _bridge.getArpTable();

  Future<void> openWifiSettings() => _bridge.openWifiSettings();

  Future<PingReport> ping(
    String host, {
    int count = 4,
    int timeoutSeconds = 4,
  }) => _bridge.ping(host, count: count, timeoutSeconds: timeoutSeconds);

  Future<TracerouteReport> traceroute(String host, {int maxHops = 20}) =>
      _bridge.traceroute(host, maxHops: maxHops);
}
