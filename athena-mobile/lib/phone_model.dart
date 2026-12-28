import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Only accepts a separately installed, trusted offline OpenAI-compatible
/// inference runtime bound to Android loopback (for example llama-server).
/// No arbitrary host, proxies, redirects, or cloud fallback.
class PhoneModel {
  HttpClient? _active; bool _cancelled=false;
  void cancel(){_cancelled=true;_active?.close(force:true);}
  static const base = 'http://127.0.0.1:8080';
  Future<Map<String,dynamic>> _call(String path,[Map<String,dynamic>? body]) async {
    if(_cancelled)throw StateError('Cancelled');
    final client=HttpClient();_active=client;client.findProxy=(_)=>'DIRECT';client.connectionTimeout=const Duration(seconds:3);
    try {
      final uri=Uri.parse('$base$path');
      final req=body==null?await client.getUrl(uri):await client.postUrl(uri);
      req.followRedirects=false;
      if(body!=null){req.headers.contentType=ContentType.json;req.add(utf8.encode(jsonEncode(body)));}
      final response=await req.close().timeout(const Duration(minutes:3));
      final bytes=<int>[];
      await for(final part in response.timeout(const Duration(seconds:30))){
        bytes.addAll(part);if(bytes.length>1000000)throw const FormatException('Phone model output too large.');
      }
      if(response.statusCode!=200)throw StateError('Phone runtime rejected the request.');
      return jsonDecode(utf8.decode(bytes)) as Map<String,dynamic>;
    }finally{_active=null;client.close(force:true);}
  }
  Future<String> model() async {
    final data=await _call('/v1/models');
    final rows=data['data'] as List?;
    if(rows==null||rows.isEmpty)throw StateError('Install and start a trusted local model runtime on port 8080.');
    final id=rows.first['id'];
    if(id is! String||id.isEmpty||id.toLowerCase().contains('cloud'))throw StateError('Select a local model.');
    return id;
  }
  Future<String> answer(String q,List<Map<String,String>> history) async {
    final id=await model();
    final data=await _call('/v1/chat/completions',{'model':id,'stream':false,'max_tokens':256,'temperature':0.3,'messages':[
      {'role':'system','content':'You are Athena on this phone. Be concise and honest. Do not invent unavailable memories, sources or tool actions. No external tools.'},
      ...history.reversed.take(4).toList().reversed.map((e)=>{'role':e['role'],'content':e['content']!.length>600?e['content']!.substring(0,600):e['content']}),
      {'role':'user','content':q}
    ]});
    final answer=data['choices']?[0]?['message']?['content'];
    if(answer is! String||answer.trim().isEmpty)throw StateError('Local runtime returned no text.');
    return answer;
  }
}

