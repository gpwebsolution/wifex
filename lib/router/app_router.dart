import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/channel_analyzer/channel_analyzer_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/device_scanner/device_scanner_page.dart';
import '../features/history/history_page.dart';
import '../features/network_tools/dns_page.dart';
import '../features/network_tools/http_test_page.dart';
import '../features/network_tools/ip_checker_page.dart';
import '../features/network_tools/ping_page.dart';
import '../features/network_tools/port_scanner_page.dart';
import '../features/network_tools/subnet_page.dart';
import '../features/network_tools/tools_page.dart';
import '../features/monitoring/monitor_page.dart';
import '../features/offensive/cve_lookup_page.dart';
import '../features/offensive/dns_recon_page.dart';
import '../features/offensive/hash_toolkit_page.dart';
import '../features/offensive/jwt_inspector_page.dart';
import '../features/offensive/password_lab_page.dart';
import '../features/offensive/rdap_page.dart';
import '../features/offensive/security_headers_page.dart';
import '../features/offensive/tls_inspector_page.dart';
import '../features/network_tools/traceroute_page.dart';
import '../features/reports/reports_page.dart';
import '../features/router_assistant/router_assistant_page.dart';
import '../features/security/security_page.dart';
import '../features/signal_mapper/signal_mapper_page.dart';
import '../features/speed_test/speed_test_page.dart';
import '../features/splash/boot_splash_page.dart';
import '../features/wifi_scanner/wifi_scanner_page.dart';
import 'app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    routes: [
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/splash',
        builder: (context, state) => const BootSplashPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/scanner',
                builder: (context, state) => const WifiScannerPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/devices',
                builder: (context, state) => const DeviceScannerPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tools',
                builder: (context, state) => const ToolsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/security',
                builder: (context, state) => const SecurityPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/channels',
        builder: (context, state) => const ChannelAnalyzerPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/ping',
        builder: (context, state) => const PingPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/traceroute',
        builder: (context, state) => const TraceroutePage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/dns',
        builder: (context, state) => const DnsPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/ip',
        builder: (context, state) => const IpCheckerPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/ports',
        builder: (context, state) => const PortScannerPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/subnet',
        builder: (context, state) => const SubnetPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/http',
        builder: (context, state) => const HttpTestPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/tls',
        builder: (context, state) => const TlsInspectorPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/headers',
        builder: (context, state) => const SecurityHeadersPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/dnsrecon',
        builder: (context, state) => const DnsReconPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/hash',
        builder: (context, state) => const HashToolkitPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/jwt',
        builder: (context, state) => const JwtInspectorPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/password',
        builder: (context, state) => const PasswordLabPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/cve',
        builder: (context, state) => const CveLookupPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/rdap',
        builder: (context, state) => const RdapPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/speedtest',
        builder: (context, state) => const SpeedTestPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/mapper',
        builder: (context, state) => const SignalMapperPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/monitor',
        builder: (context, state) => const MonitorPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/router',
        builder: (context, state) => const RouterAssistantPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/history',
        builder: (context, state) => const HistoryPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/reports',
        builder: (context, state) => const ReportsPage(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
