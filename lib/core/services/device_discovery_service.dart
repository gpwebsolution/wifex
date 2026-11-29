import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import '../errors/app_exception.dart';
import '../network/dns_client.dart';
import '../network/oui_lookup.dart';
import '../network/subnet_calculator.dart';
import '../../shared/models/lan_device.dart';
import '../../shared/models/network_models.dart';
import 'native_bridge.dart';

class DeviceScanReport {
  const DeviceScanReport({
    required this.devices,
    required this.networkInfo,
    required this.durationMs,
    required this.hostsScanned,
    required this.limitedToSlash24,
    this.cancelled = false,
  });

  final List<LanDevice> devices;
  final NetworkInterfaceInfo networkInfo;
  final int durationMs;
  final int hostsScanned;
  final bool limitedToSlash24;
  final bool cancelled;
}

class DeviceDiscoveryService {
  DeviceDiscoveryService({required NativeBridge native, required DnsClient dns})
    : _native = native,
      _dns = dns;

  final NativeBridge _native;
  final DnsClient _dns;
  final OuiLookup _oui = const OuiLookup();

  static const List<int> _probePorts = [
    80,
    443,
    22,
    53,
    445,
    8080,
    8443,
    62078,
    554,
    8008,
    5000,
    9100,
    32400,
  ];

  Future<NetworkInterfaceInfo> localNetwork() async {
    final map = await _native.getNetworkInterface();
    return NetworkInterfaceInfo.fromNative(map);
  }

  Future<DeviceScanReport> scan({
    int concurrency = 40,
    Duration timeout = const Duration(milliseconds: 450),
    bool resolveHostnames = true,
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final stopwatch = Stopwatch()..start();
    final network = await localNetwork();
    final ip = network.ipAddress;
    final prefix = network.prefixLength;
    if (ip == null || prefix == null) {
      throw const NetworkException(
        'Não foi possível determinar o IP local. Verifique a conexão.',
      );
    }
    final ipInt = SubnetInfo.ipToInt(ip);
    if (!SubnetInfo.isPrivateIp(ipInt)) {
      throw const ValidationException(
        'A rede atual não é privada. O scanner local exige uma rede privada.',
      );
    }

    final effectivePrefix = math.max(prefix, 24);
    final limited = effectivePrefix != prefix;
    final mask = effectivePrefix == 0
        ? 0
        : (0xFFFFFFFF << (32 - effectivePrefix)) & 0xFFFFFFFF;
    final networkInt = ipInt & mask;
    final broadcastInt = networkInt | (~mask & 0xFFFFFFFF);
    final hosts = <String>[];
    for (var value = networkInt + 1; value < broadcastInt; value++) {
      if (value == ipInt) continue;
      hosts.add(SubnetInfo.intToIp(value));
      if (hosts.length >= 254) break;
    }

    final arp = <String, String>{};
    try {
      for (final entry in await _native.getArpTable()) {
        final address = entry['ip'] as String?;
        final mac = entry['mac'] as String?;
        if (address != null && mac != null && mac != '00:00:00:00:00:00') {
          arp[address] = mac;
        }
      }
    } catch (_) {
      // A tabela ARP é restrita em versões recentes do Android.
    }

    final found = <String, LanDevice>{};
    var next = 0;
    var done = 0;
    final total = hosts.length;
    final workerCount = math.min(math.max(concurrency, 1), total);

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() ?? false) return;
        final index = next;
        next++;
        if (index >= hosts.length) return;
        final host = hosts[index];
        final probe = await _probe(host, timeout);
        if (probe != null) {
          found[host] = LanDevice(
            ip: host,
            mac: arp[host],
            rttMs: probe.rttMs,
            openPorts: [probe.port],
            isGateway: host == network.gateway,
            lastSeen: DateTime.now(),
          );
        }
        done++;
        onProgress?.call(done, total);
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));

    for (final entry in arp.entries) {
      if (found.containsKey(entry.key)) continue;
      if (entry.key == ip) continue;
      found[entry.key] = LanDevice(
        ip: entry.key,
        mac: entry.value,
        isGateway: entry.key == network.gateway,
        lastSeen: DateTime.now(),
      );
    }

    if (network.gateway != null && !found.containsKey(network.gateway)) {
      found[network.gateway!] = LanDevice(
        ip: network.gateway!,
        mac: arp[network.gateway],
        isGateway: true,
        lastSeen: DateTime.now(),
      );
    }

    final devices = found.values.toList(growable: false);
    if (resolveHostnames && devices.isNotEmpty) {
      final resolvers = network.dnsServers.isNotEmpty
          ? network.dnsServers.first
          : null;
      final lookupTargets = devices.take(64).toList(growable: false);
      final resolved = <String, String>{};
      var cursor = 0;

      Future<void> resolverWorker() async {
        while (true) {
          final index = cursor;
          cursor++;
          if (index >= lookupTargets.length) return;
          if (isCancelled?.call() ?? false) return;
          final device = lookupTargets[index];
          final hostname = await _resolvePtr(device.ip, resolvers);
          if (hostname != null && hostname.isNotEmpty) {
            resolved[device.ip] = hostname;
          }
        }
      }

      await Future.wait(List.generate(8, (_) => resolverWorker()));
      for (var i = 0; i < devices.length; i++) {
        final hostname = resolved[devices[i].ip];
        if (hostname != null) {
          devices[i] = devices[i].copyWith(hostname: hostname);
        }
      }
    }

    final withVendor = devices
        .map((device) {
          final vendor = _oui.lookup(device.mac);
          return device.copyWith(vendor: vendor);
        })
        .toList(growable: false);

    withVendor.sort((a, b) {
      if (a.isGateway != b.isGateway) return a.isGateway ? -1 : 1;
      return SubnetInfo.ipToInt(a.ip).compareTo(SubnetInfo.ipToInt(b.ip));
    });

    stopwatch.stop();
    return DeviceScanReport(
      devices: withVendor,
      networkInfo: network,
      durationMs: stopwatch.elapsedMilliseconds,
      hostsScanned: total,
      limitedToSlash24: limited,
      cancelled: isCancelled?.call() ?? false,
    );
  }

  Future<_Probe?> _probe(String host, Duration timeout) async {
    for (final port in _probePorts) {
      final stopwatch = Stopwatch()..start();
      try {
        final socket = await Socket.connect(host, port, timeout: timeout);
        stopwatch.stop();
        socket.destroy();
        return _Probe(port, stopwatch.elapsedMilliseconds.toDouble());
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<String?> _resolvePtr(String ip, String? resolver) async {
    try {
      final reversed = ip.split('.').reversed.join('.');
      final result = await _dns.lookup(
        '$reversed.in-addr.arpa',
        DnsRecordType.ptr,
        server: resolver,
        timeout: const Duration(milliseconds: 900),
        allowSystemFallback: false,
      );
      if (result.records.isEmpty) return null;
      return result.records.first.value.replaceAll(RegExp(r'\.$'), '');
    } catch (_) {
      return null;
    }
  }
}

class _Probe {
  const _Probe(this.port, this.rttMs);

  final int port;
  final double rttMs;
}
