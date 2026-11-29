import 'package:intl/intl.dart';

abstract final class Formatters {
  static final DateFormat _dateTime = DateFormat('dd/MM/yyyy HH:mm:ss');
  static final DateFormat _date = DateFormat('dd/MM/yyyy');
  static final DateFormat _time = DateFormat('HH:mm:ss');

  static String dateTime(DateTime value) => _dateTime.format(value.toLocal());
  static String date(DateTime value) => _date.format(value.toLocal());
  static String time(DateTime value) => _time.format(value.toLocal());

  static String dbm(int? rssi) => rssi == null ? '—' : '$rssi dBm';

  static int signalPercent(int? rssi) {
    if (rssi == null) return 0;
    final percent = ((rssi + 100) / 70 * 100).round();
    return percent.clamp(0, 100);
  }

  static String signalLabel(int? rssi) {
    if (rssi == null) return 'Não disponível';
    if (rssi >= -55) return 'Excelente';
    if (rssi >= -67) return 'Boa';
    if (rssi >= -75) return 'Razoável';
    if (rssi >= -85) return 'Fraca';
    return 'Crítica';
  }

  static int? frequencyToChannel(int? frequencyMhz) {
    if (frequencyMhz == null) return null;
    if (frequencyMhz == 2484) return 14;
    if (frequencyMhz >= 2412 && frequencyMhz <= 2472) {
      return ((frequencyMhz - 2407) / 5).round();
    }
    if (frequencyMhz >= 5000 && frequencyMhz < 5925) {
      return ((frequencyMhz - 5000) / 5).round();
    }
    if (frequencyMhz >= 5925 && frequencyMhz <= 7125) {
      return ((frequencyMhz - 5950) / 5).round();
    }
    return null;
  }

  static String band(int? frequencyMhz) {
    if (frequencyMhz == null) return 'Não disponível';
    if (frequencyMhz < 2500) return '2.4 GHz';
    if (frequencyMhz < 5925) return '5 GHz';
    return '6 GHz';
  }

  static String bandShort(int? frequencyMhz) {
    if (frequencyMhz == null) return '—';
    if (frequencyMhz < 2500) return '2.4G';
    if (frequencyMhz < 5925) return '5G';
    return '6G';
  }

  static String mbps(double? value, {int decimals = 1}) {
    if (value == null || value.isNaN || value.isInfinite) return '—';
    return '${value.toStringAsFixed(decimals)} Mbps';
  }

  static String ms(num? value, {int decimals = 0}) {
    if (value == null) return '—';
    return '${value.toStringAsFixed(decimals)} ms';
  }

  static String percent(num? value, {int decimals = 1}) {
    if (value == null) return '—';
    return '${value.toStringAsFixed(decimals)}%';
  }

  static String bytes(int value) {
    if (value < 1024) return '$value B';
    if (value < 1024 * 1024) {
      return '${(value / 1024).toStringAsFixed(1)} KB';
    }
    if (value < 1024 * 1024 * 1024) {
      return '${(value / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(value / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  static String linkSpeed(int? mbpsValue) {
    if (mbpsValue == null || mbpsValue <= 0) return '—';
    return '$mbpsValue Mbps';
  }

  static String compactDuration(Duration duration) {
    if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m';
    }
    if (duration.inMinutes > 0) {
      return '${duration.inMinutes}m ${duration.inSeconds.remainder(60)}s';
    }
    return '${duration.inSeconds}s';
  }

  static String rssiWidth(int? widthMhz) {
    if (widthMhz == null || widthMhz <= 0) return '—';
    return '${widthMhz} MHz';
  }
}
