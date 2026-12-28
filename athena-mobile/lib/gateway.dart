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
      final res = await req.close().timeout(route.startsWith('pair')?const Duration(seconds:15):const Duration(minutes:17));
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
  static Future<Gateway> discover({String address='255.255.255.255'})async{
    final nonce=chatId();
    final socket=await RawDatagramSocket.bind(InternetAddress.anyIPv4,0);
    socket.broadcastEnabled=true;
    final result=Completer<Gateway>();
    final sub=socket.listen((event){
      if(event!=RawSocketEvent.read||result.isCompleted)return;
      final packet=socket.receive();if(packet==null||packet.data.length>1024)return;
      try{
        final data=jsonDecode(utf8.decode(packet.data)) as Map<String,dynamic>;
        if(data['nonce']!=nonce)return;
        final g=parse(jsonEncode(data));
        final uri=Uri.parse(g.url);if(uri.host!=packet.address.address)return;
        result.complete(g);
      }catch(_){}
    },onError:(Object e){if(!result.isCompleted)result.completeError(e);});
    try{
      socket.send(utf8.encode('ATHENA_DISCOVER_V2:$nonce'),InternetAddress(address),18444);
      return await result.future.timeout(const Duration(seconds:6));
    }finally{await sub.cancel();socket.close();}
  }
  static String verification(String fingerprint,String nonce,String server){
    final hash=sha256.convert(utf8.encode('athena-pair-v2:$fingerprint:$nonce:$server')).bytes;
    const alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final value=(hash[0]<<24)|(hash[1]<<16)|(hash[2]<<8)|hash[3];
    return List.generate(5,(i)=>alphabet[(value>>(27-i*5))&31]).join();
  }
  Future<Map<String,String>> shortBegin()async{
    if(await native.invokeMethod<bool>('pairReady')!=true)throw StateError('Set a device PIN first.');
    final nonce=chatId()+chatId();
    final initial=await call('pair-begin',{'commit':sha256.convert(utf8.encode(nonce)).toString()});
    final id=initial['id'] as String,server=initial['server'] as String;
    if(!RegExp(r'^[a-f0-9]{48}$').hasMatch(id)||!RegExp(r'^[a-f0-9]{64}$').hasMatch(server))throw StateError('Invalid pairing challenge.');
    await call('pair-reveal',{'id':id,'nonce':nonce});
    return {'id':id,'code':verification(fingerprint,nonce,server)};
  }
  Future<bool> shortFinish(String id)async{
    final result=await call('pair-finish',{'id':id});
    if(result['waiting']==true)return false;
    token=result['token'] as String;
    await native.invokeMethod('storePair',jsonEncode({'url':url,'fingerprint':fingerprint,'token':token}));
    return true;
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

