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
  final _active=<HttpClient>{};
  void cancel(){for(final client in _active.toList()){client.close(force:true);} _active.clear();}
  static Map<String,dynamic> decodePair(String text){
    if(text.length>4096)throw const FormatException('Connection code too long.');
    if(text.startsWith('athena-pair:'))text=utf8.decode(base64Url.decode(base64Url.normalize(text.substring(12))));
    return jsonDecode(text) as Map<String,dynamic>;
  }
  static Gateway parse(String text) {
    final data = decodePair(text);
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
  Future<Map<String, dynamic>> call(String route, Map<String, dynamic> body, {int limit=2000000, File? attachment}) async {
    // No CA fallback: trust only the exact out-of-band certificate fingerprint.
    final client = HttpClient(context: SecurityContext(withTrustedRoots: false));
    _active.add(client);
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
      if(attachment==null){req.add(utf8.encode(jsonEncode(body)));}else{
        final size=await attachment.length();
        if(size<1||size>64*1024*1024)throw const FormatException('File exceeds 64 MiB.');
        req.headers.contentType=ContentType.binary;
        req.headers.set('X-Athena-Attachment',base64Encode(utf8.encode(jsonEncode(body))));
        req.contentLength=size;
        await req.addStream(attachment.openRead());
      }
      final res = await req.close().timeout(const Duration(minutes: 17));
      final bytes = <int>[];
      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        bytes.addAll(chunk);
        if (bytes.length > limit) throw const FormatException('Response too large.');
      }
      final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (res.statusCode != 200) throw StateError(data['error'] ?? 'Private service unavailable.');
      return data;
    } finally { _active.remove(client); client.close(force: true); }
  }
  static Future<Gateway> pair(String text) async {
    final data = decodePair(text);
    final g = parse(text);
    if(await native.invokeMethod<bool>('pairReady')!=true)throw StateError('Set a device PIN first.');
    if(data['code'] is! String || !RegExp(r'^[A-Za-z0-9_-]{32}$').hasMatch(data['code']))throw const FormatException('Invalid pairing code.');
    final result = await g.call('pair', {'code': data['code']});
    g.token = result['token'] as String;
    await native.invokeMethod('storePair', jsonEncode({'url': g.url, 'fingerprint': g.fingerprint, 'token': g.token}));
    return g;
  }
}

