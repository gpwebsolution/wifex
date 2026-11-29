import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../shared/models/wifi_network.dart';
import '../../shared/providers/core_providers.dart';

enum WifiBandFilter {
  all('Todas'),
  ghz24('2.4 GHz'),
  ghz5('5 GHz'),
  ghz6('6 GHz');

  const WifiBandFilter(this.label);

  final String label;
}

enum WifiSecurityFilter {
  all('Todas'),
  open('Abertas'),
  legacy('Legadas'),
  wpa2('WPA2'),
  wpa3('WPA3'),
  enterprise('Empresarial');

  const WifiSecurityFilter(this.label);

  final String label;
}

enum WifiSortMode {
  signal('Sinal'),
  name('Nome'),
  channel('Canal');

  const WifiSortMode(this.label);

  final String label;
}

class WifiScannerState {
  const WifiScannerState({
    this.networks = const [],
    this.loading = false,
    this.error,
    this.lastScan,
    this.fromCache = false,
    this.scanStarted = false,
    this.needsPermission = false,
    this.band = WifiBandFilter.all,
    this.security = WifiSecurityFilter.all,
    this.sort = WifiSortMode.signal,
    this.query = '',
    this.compareBssids = const {},
  });

  final List<WifiNetwork> networks;
  final bool loading;
  final String? error;
  final DateTime? lastScan;
  final bool fromCache;
  final bool scanStarted;
  final bool needsPermission;
  final WifiBandFilter band;
  final WifiSecurityFilter security;
  final WifiSortMode sort;
  final String query;
  final Set<String> compareBssids;

  List<WifiNetwork> get filtered {
    var list = networks.where((network) {
      final bandMatch = switch (band) {
        WifiBandFilter.all => true,
        WifiBandFilter.ghz24 => network.frequencyMhz < 2500,
        WifiBandFilter.ghz5 =>
          network.frequencyMhz >= 2500 && network.frequencyMhz < 5925,
        WifiBandFilter.ghz6 => network.frequencyMhz >= 5925,
      };
      if (!bandMatch) return false;

      final securityMatch = switch (security) {
        WifiSecurityFilter.all => true,
        WifiSecurityFilter.open =>
          network.security == WifiSecurity.open ||
              network.security == WifiSecurity.owe,
        WifiSecurityFilter.legacy => network.security.isLegacy,
        WifiSecurityFilter.wpa2 =>
          network.security == WifiSecurity.wpa2 ||
              network.security == WifiSecurity.wpa2Wpa3,
        WifiSecurityFilter.wpa3 =>
          network.security == WifiSecurity.wpa3 ||
              network.security == WifiSecurity.wpa2Wpa3,
        WifiSecurityFilter.enterprise =>
          network.security == WifiSecurity.enterprise,
      };
      if (!securityMatch) return false;

      if (query.trim().isEmpty) return true;
      final term = query.trim().toLowerCase();
      return network.ssid.toLowerCase().contains(term) ||
          network.bssid.toLowerCase().contains(term) ||
          network.vendor.toLowerCase().contains(term);
    }).toList();

    switch (sort) {
      case WifiSortMode.signal:
        list.sort((a, b) => b.rssi.compareTo(a.rssi));
      case WifiSortMode.name:
        list.sort(
          (a, b) => a.displaySsid.toLowerCase().compareTo(
            b.displaySsid.toLowerCase(),
          ),
        );
      case WifiSortMode.channel:
        list.sort((a, b) {
          final bandCompare = a.frequencyMhz.compareTo(b.frequencyMhz);
          if (bandCompare != 0) return bandCompare;
          return (a.channel ?? 0).compareTo(b.channel ?? 0);
        });
    }
    return list;
  }

  List<WifiNetwork> get compareSelection => networks
      .where((network) => compareBssids.contains(network.bssid))
      .toList(growable: false);

  WifiScannerState copyWith({
    List<WifiNetwork>? networks,
    bool? loading,
    String? error,
    bool clearError = false,
    DateTime? lastScan,
    bool? fromCache,
    bool? scanStarted,
    bool? needsPermission,
    WifiBandFilter? band,
    WifiSecurityFilter? security,
    WifiSortMode? sort,
    String? query,
    Set<String>? compareBssids,
  }) {
    return WifiScannerState(
      networks: networks ?? this.networks,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      lastScan: lastScan ?? this.lastScan,
      fromCache: fromCache ?? this.fromCache,
      scanStarted: scanStarted ?? this.scanStarted,
      needsPermission: needsPermission ?? this.needsPermission,
      band: band ?? this.band,
      security: security ?? this.security,
      sort: sort ?? this.sort,
      query: query ?? this.query,
      compareBssids: compareBssids ?? this.compareBssids,
    );
  }
}

final wifiScannerProvider =
    NotifierProvider<WifiScannerController, WifiScannerState>(
      WifiScannerController.new,
    );

class WifiScannerController extends Notifier<WifiScannerState> {
  @override
  WifiScannerState build() => const WifiScannerState();

  Future<void> refresh({bool forceRefresh = true}) async {
    if (state.loading) return;
    state = state.copyWith(
      loading: true,
      clearError: true,
      needsPermission: false,
    );
    try {
      final response = await ref
          .read(wifiRepositoryProvider)
          .scan(forceRefresh: forceRefresh);
      state = state.copyWith(
        networks: response.networks,
        loading: false,
        lastScan: response.scannedAt,
        fromCache: response.fromCache,
        scanStarted: response.scanStarted,
        error: response.error,
        clearError: response.error == null,
      );
    } on AppException catch (error) {
      state = state.copyWith(
        loading: false,
        error: describeError(error),
        needsPermission: error is PermissionException,
      );
    } catch (error) {
      state = state.copyWith(loading: false, error: describeError(error));
    }
  }

  void setBand(WifiBandFilter band) {
    state = state.copyWith(band: band);
  }

  void setSecurity(WifiSecurityFilter security) {
    state = state.copyWith(security: security);
  }

  void setSort(WifiSortMode sort) {
    state = state.copyWith(sort: sort);
  }

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void toggleCompare(String bssid) {
    final current = Set<String>.from(state.compareBssids);
    if (current.contains(bssid)) {
      current.remove(bssid);
    } else {
      if (current.length >= 3) return;
      current.add(bssid);
    }
    state = state.copyWith(compareBssids: current);
  }

  void clearCompare() {
    state = state.copyWith(compareBssids: const {});
  }
}
