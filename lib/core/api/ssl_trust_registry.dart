import 'dart:io';

/// Tracks hostnames for which the user explicitly enabled "Allow self-signed HTTPS".
class SslTrustRegistry {
  SslTrustRegistry._();

  static final Set<String> _trustedHosts = <String>{};

  static void syncFromUrls(Iterable<String> insecureServerUrls) {
    _trustedHosts.clear();
    for (final raw in insecureServerUrls) {
      final host = Uri.tryParse(raw)?.host.toLowerCase();
      if (host != null && host.isNotEmpty) {
        _trustedHosts.add(host);
      }
    }
  }

  static void addUrl(String raw) {
    final host = Uri.tryParse(raw)?.host.toLowerCase();
    if (host != null && host.isNotEmpty) {
      _trustedHosts.add(host);
    }
  }

  static bool isTrusted(String host) =>
      _trustedHosts.contains(host.toLowerCase());
}

class KinoHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.badCertificateCallback = (X509Certificate cert, String host, int port) {
      return SslTrustRegistry.isTrusted(host);
    };
    return client;
  }
}
