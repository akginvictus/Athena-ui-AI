import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:html/parser.dart' as html;

/// Explicit public query only. No documents, profile, history or arbitrary URLs.
class PublicSearch {
  static Uri endpoint(String query) => Uri.https('api.search.brave.com',
      '/res/v1/web/search', {'q': query, 'count': '5', 'text_decorations': 'false'});
  static String plain(Object? value, int limit) {
    final s=(value is String?value:'').replaceAll(RegExp(r'[\r\n\x00-\x1f]'),' ').replaceAll(RegExp(r'<[^>]*>'),'').trim();
    return s.length>limit?s.substring(0,limit):s;
  }
  static String format(Map<String,dynamic> data) {
    final rows=(data['web'] is Map?(data['web'] as Map)['results']:null);
    if(rows is! List)return 'No public web results returned.';
    final lines=<String>[];
    for(final item in rows.take(5)){
      if(item is! Map)continue;
      final url=Uri.tryParse(item['url'] is String?item['url']:'');
      if(url==null||url.scheme!='https'||url.host.isEmpty||url.userInfo.isNotEmpty)continue;
      final title=plain(item['title'],180),desc=plain(item['description'],500);
      if(title.isEmpty)continue;
      lines.add('[${lines.length+1}] $title\n$desc\n$url');
    }
    return lines.isEmpty?'No usable HTTPS results returned.':lines.join('\n\n');
  }
  static List<Map<String,dynamic>> normalRows(String body){
    final doc=html.parse(body);final rows=<Map<String,dynamic>>[];
    for(final a in doc.querySelectorAll('a.result__a').take(15)){
      var url=Uri.tryParse(a.attributes['href']??'');
      if(url==null)continue;
      if(url.path.startsWith('/l/')&&(url.host.isEmpty||url.host=='duckduckgo.com'||url.host=='html.duckduckgo.com'))url=Uri.tryParse(url.queryParameters['uddg']??'');
      if(url==null||url.scheme!='https'||url.host.isEmpty||url.userInfo.isNotEmpty)continue;
      final snippet=a.parent?.parent?.parent?.querySelector('.result__snippet')?.text??'';
      if(rows.any((r)=>r['url']==url.toString()))continue;
      rows.add({'title':a.text,'url':url.toString(),'description':snippet});
      if(rows.length==5)break;
    }
    return rows;
  }
  static Future<String> get(Uri uri,{String key=''})async{
    final client=HttpClient()..connectionTimeout=const Duration(seconds:8)..findProxy=(_)=>'DIRECT';
    try{
      final request=await client.getUrl(uri).timeout(const Duration(seconds:10));
      request.followRedirects=false;
      request.headers.set('User-Agent','AthenaLocal/12.4 (public search)');
      if(key.isNotEmpty)request.headers.set('X-Subscription-Token',key);
      final response=await request.close().timeout(const Duration(seconds:12));
      if(response.statusCode!=200)throw StateError('Search returned HTTP ${response.statusCode}.');
      final bytes=<int>[];
      await for(final part in response.timeout(const Duration(seconds:8))){
        bytes.addAll(part);if(bytes.length>1000000)throw StateError('Response too large.');
      }
      return utf8.decode(bytes,allowMalformed:true);
    }finally{client.close(force:true);}
  }
  static Future<String> search(String query,String key)async{
    if(query.isEmpty||query.length>600||query.split(RegExp(r'\s+')).length>75)throw StateError('Use a shorter public query (maximum 600 characters and 75 words).');
    if(key.isNotEmpty){
      if(key.length>256||RegExp(r'[\r\n]').hasMatch(key))throw StateError('Invalid Brave key.');
      final response=await get(endpoint(query),key:key);
      return 'Brave Search · snippets\n\n'+format(jsonDecode(response) as Map<String,dynamic>);
    }
    try{
      final body=await get(Uri.https('html.duckduckgo.com','/html/',{'q':query}));
      final rows=normalRows(body);
      if(rows.isNotEmpty)return 'DuckDuckGo search excerpts\n\n'+format({'web':{'results':rows}});
    }catch(_){}
    try{
      final response=await get(Uri.https('en.wikipedia.org','/w/api.php',{'action':'query','list':'search','srsearch':query,'srlimit':'5','format':'json','utf8':'1'}));
      final data=jsonDecode(response) as Map;final found=(data['query'] as Map)['search'] as List;
      final rows=found.whereType<Map>().where((r)=>r['title'] is String).map((r)=>{'title':r['title'],'url':'https://en.wikipedia.org/wiki/'+Uri.encodeComponent((r['title'] as String).replaceAll(' ','_')),'description':r['snippet']}).toList();
      if(rows.isNotEmpty)return 'Wikipedia fallback · encyclopedia only, not current web/news\n\n'+format({'web':{'results':rows}});
    }catch(_){}
    throw StateError('Public search unavailable or blocked. No results invented.');
  }
}
