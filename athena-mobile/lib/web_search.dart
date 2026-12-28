import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
  static Future<String> search(String query,String key) async{
    if(query.isEmpty||query.length>600||query.split(RegExp(r'\s+')).length>75)throw StateError('Use a shorter public query (maximum 600 characters and 75 words).');
    if(key.isEmpty||key.length>256||RegExp(r'[\r\n]').hasMatch(key))throw StateError('Set a valid Brave Search API key in Settings.');
    final client=HttpClient()..connectionTimeout=const Duration(seconds:10);
    try{
      final request=await client.getUrl(endpoint(query)).timeout(const Duration(seconds:12));
      request.followRedirects=false;
      request.headers.set('X-Subscription-Token',key);
      request.headers.set('Accept','application/json');
      final response=await request.close().timeout(const Duration(seconds:15));
      if(response.statusCode!=200)throw StateError('Search provider returned HTTP ${response.statusCode}. Check your key or quota.');
      final bytes=<int>[];
      await for(final piece in response.timeout(const Duration(seconds:10))){
        bytes.addAll(piece);if(bytes.length>1000000)throw StateError('Search response too large.');
      }
      return format(jsonDecode(utf8.decode(bytes)) as Map<String,dynamic>);
    }finally{client.close(force:true);}
  }
}
