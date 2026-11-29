import 'package:flutter_test/flutter_test.dart';
import 'package:wifex/core/errors/app_exception.dart';
import 'package:wifex/core/network/subnet_calculator.dart';

void main() {
  group('SubnetInfo.parse', () {
    test('calcula rede /24 corretamente', () {
      final info = SubnetInfo.parse('192.168.1.10/24');
      expect(info.networkAddress, '192.168.1.0');
      expect(info.broadcastAddress, '192.168.1.255');
      expect(info.mask, '255.255.255.0');
      expect(info.firstHost, '192.168.1.1');
      expect(info.lastHost, '192.168.1.254');
      expect(info.hostCount, 254);
      expect(info.cidr, '192.168.1.0/24');
      expect(info.isPrivate, isTrue);
    });

    test('calcula rede /30 corretamente', () {
      final info = SubnetInfo.parse('10.0.0.5/30');
      expect(info.networkAddress, '10.0.0.4');
      expect(info.broadcastAddress, '10.0.0.7');
      expect(info.firstHost, '10.0.0.5');
      expect(info.lastHost, '10.0.0.6');
      expect(info.hostCount, 2);
    });

    test('trata /31 e /32 como casos especiais', () {
      final slash31 = SubnetInfo.parse('192.168.0.0/31');
      expect(slash31.hostCount, 2);
      expect(slash31.firstHost, '192.168.0.0');
      expect(slash31.lastHost, '192.168.0.1');

      final slash32 = SubnetInfo.parse('192.168.0.7/32');
      expect(slash32.hostCount, 1);
      expect(slash32.firstHost, '192.168.0.7');
      expect(slash32.lastHost, '192.168.0.7');
    });

    test('rejeita CIDR inválido', () {
      expect(
        () => SubnetInfo.parse('192.168.1.10'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => SubnetInfo.parse('192.168.1.10/33'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => SubnetInfo.parse('999.1.1.1/24'),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('conversão de IP', () {
    test('ipToInt e intToIp são inversos', () {
      const ip = '172.16.254.1';
      expect(SubnetInfo.intToIp(SubnetInfo.ipToInt(ip)), ip);
    });

    test('hostsInRange respeita o limite', () {
      final hosts = SubnetInfo.hostsInRange('192.168.1.1', '192.168.1.3');
      expect(hosts, ['192.168.1.1', '192.168.1.2', '192.168.1.3']);
      expect(
        () => SubnetInfo.hostsInRange('10.0.0.1', '10.0.1.1', limit: 10),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
