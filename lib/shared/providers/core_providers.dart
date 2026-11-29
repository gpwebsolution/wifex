import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/network/dns_client.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/services/cve_service.dart';
import '../../core/services/device_discovery_service.dart';
import '../../core/services/dns_recon_service.dart';
import '../../core/services/export_service.dart';
import '../../core/services/http_service.dart';
import '../../core/services/native_bridge.dart';
import '../../core/services/port_scanner_service.dart';
import '../../core/services/rdap_service.dart';
import '../../core/services/speed_test_service.dart';
import '../../core/services/tls_inspector_service.dart';
import '../../core/services/wifi_repository.dart';
import '../models/network_models.dart';

final nativeBridgeProvider = Provider<NativeBridge>((ref) => NativeBridge());

final permissionServiceProvider = Provider<PermissionService>(
  (ref) => PermissionService(),
);

final wifiRepositoryProvider = Provider<WifiRepository>((ref) {
  return WifiRepository(
    bridge: ref.watch(nativeBridgeProvider),
    permissions: ref.watch(permissionServiceProvider),
  );
});

final httpServiceProvider = Provider<HttpService>((ref) => HttpService());

final dnsClientProvider = Provider<DnsClient>((ref) => DnsClient());

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final deviceDiscoveryServiceProvider = Provider<DeviceDiscoveryService>((ref) {
  return DeviceDiscoveryService(
    native: ref.watch(nativeBridgeProvider),
    dns: ref.watch(dnsClientProvider),
  );
});

final portScannerServiceProvider = Provider<PortScannerService>(
  (ref) => PortScannerService(),
);

final exportServiceProvider = Provider<ExportService>(
  (ref) => const ExportService(),
);

final speedTestServiceProvider = Provider<SpeedTestService>((ref) {
  return SpeedTestService(http: ref.watch(httpServiceProvider));
});

final dnsReconServiceProvider = Provider<DnsReconService>((ref) {
  return DnsReconService(client: ref.watch(dnsClientProvider));
});

final tlsInspectorServiceProvider = Provider<TlsInspectorService>(
  (ref) => TlsInspectorService(),
);

final cveServiceProvider = Provider<CveService>((ref) => CveService());

final rdapServiceProvider = Provider<RdapService>((ref) => RdapService());

final connectionProvider = FutureProvider<ConnectionSnapshot>((ref) async {
  return ref.watch(wifiRepositoryProvider).connection();
});

final connectionStreamProvider = StreamProvider<ConnectionSnapshot>((ref) {
  return ref.watch(wifiRepositoryProvider).watchConnection();
});

final capabilitiesProvider = FutureProvider<DeviceCapabilities>((ref) async {
  return ref.watch(wifiRepositoryProvider).capabilities();
});

final publicIpProvider = FutureProvider<String?>((ref) async {
  return ref.watch(httpServiceProvider).fetchPublicIp();
});
