abstract final class AppConstants {
  static const String appName = 'WIFEX';
  static const String tagline = 'ADVANCED NETWORK SUITE';
  static const String version = '1.0.0';
  static const String buildLabel = 'BUILD 001';

  static const String nativeChannel = 'com.wifex/native';
  static const String wifiEventChannel = 'com.wifex/wifi_stream';

  static const List<String> defaultDnsResolvers = ['1.1.1.1', '8.8.8.8'];

  static const String defaultSpeedTestServer = 'https://speed.cloudflare.com';
  static const int speedTestDownloadBytes = 10 * 1024 * 1024;
  static const int speedTestUploadBytes = 5 * 1024 * 1024;

  static const int defaultPingCount = 4;
  static const int maxPingCount = 30;
  static const int maxTracerouteHops = 30;
  static const int defaultTracerouteHops = 20;

  static const int maxPortScanRange = 1024;
  static const int maxPortScanConcurrency = 100;
  static const int defaultPortScanConcurrency = 50;
  static const int defaultPortScanTimeoutMs = 700;

  static const int maxDeviceScanHosts = 254;
  static const int defaultDeviceScanConcurrency = 40;

  static const Duration monitorInterval = Duration(seconds: 5);
  static const int monitorHistoryPoints = 60;

  static const Duration scanThrottle = Duration(seconds: 30);

  static const String legalNotice =
      'Use o WIFEX somente em redes e dispositivos pelos quais você é '
      'responsável ou possui autorização escrita. O aplicativo não quebra '
      'senhas, não realiza desautenticação, não captura credenciais e não '
      'explora redes de terceiros.';

  static const String wifiLimitations =
      'O Android limita a varredura Wi-Fi: resultados podem vir do cache do '
      'sistema, o SSID/BSSID pode ser ocultado e varreduras são limitadas a '
      '4 a cada 2 minutos em primeiro plano. Informações indisponíveis são '
      'exibidas como "não disponível", nunca inventadas.';
}
