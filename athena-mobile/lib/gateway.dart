import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

const native = MethodChannel('athena/local');
String chatId() => List.generate(16, (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0')).join();

class Gateway {
  Gateway(this.url, this.fingerprint, [this.token = '']);
  final String url, fingerprint;
  String token;
  static Gateway parse(String text) {
    final data = jsonDecode(text) as Map<String, dynamic>;
    final uri = Uri.parse(data['url'] as String);
    final fp = data['fingerprint'] as String;
    if (uri.scheme != 'https' || !uri.hasPort || uri.userInfo.isNotEmpty || uri.path.isNotEmpty || uri.hasQuery || uri.hasFragment || !RegExp(r'^[a-f0-9]{64}$').hasMatch(fp)) {
      throw const FormatException('Invalid private pairing details.');
    }
    final ip = InternetAddress.tryParse(uri.host);
    if (ip == null || ip.type != InternetAddressType.IPv4) throw const FormatException('Use the Mac private VPN IPv4 address.');
    final a = ip.rawAddress;
    if (!(a[0] == 100 && a[1] >= 64 && a[1] <= 127 || a[0] == 10 || a[0] == 192 && a[1] == 168 || a[0] == 172 && a[1] >= 16 && a[1] <= 31)) throw const FormatException('Public addresses are not supported.');
    return Gateway(uri.toString(), fp, data['token'] as String? ?? '');
  }
  Future<Map<String, dynamic>> call(String route, Map<String, dynamic> body) async {
    // No CA fallback: trust only the exact out-of-band certificate fingerprint.
    final client = HttpClient(context: SecurityContext(withTrustedRoots: false));
    final target = Uri.parse(url);
    client.connectionTimeout = const Duration(seconds: 10);
    client.findProxy = (_) => 'DIRECT';
    client.badCertificateCallback = (cert, host, port) {
      final now = DateTime.now();
      return host == target.host && port == target.port && now.isAfter(cert.startValidity) && now.isBefore(cert.endValidity) && sha256.convert(cert.der).toString() == fingerprint;
    };
    try {
      final req = await client.postUrl(target.resolve('/v1/$route'));
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      if (token.isNotEmpty) req.headers.set('Authorization', 'Bearer $token');
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(minutes: 17));
      final bytes = <int>[];
      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        bytes.addAll(chunk);
        if (bytes.length > 2000000) throw const FormatException('Response too large.');
      }
      final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (res.statusCode != 200) throw StateError(data['error'] ?? 'Private service unavailable.');
      return data;
    } finally { client.close(force: true); }
  }
  static Future<Gateway> pair(String text) async {
    final data = jsonDecode(text) as Map<String, dynamic>;
    final g = parse(text);
    final result = await g.call('pair', {'code': data['code']});
    g.token = result['token'] as String;
    await native.invokeMethod('storePair', jsonEncode({'url': g.url, 'fingerprint': g.fingerprint, 'token': g.token}));
    return g;
  }
}
