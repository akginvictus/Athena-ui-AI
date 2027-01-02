import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'conversation_context.dart';
import 'native_inference.dart';

enum PhoneProvider { native, ollama, llama }
class LocalModel {
  const LocalModel(this.provider,this.id,this.bytes);
  final PhoneProvider provider;
  final String id;
  final int bytes;
  String get key => '${provider.name}:$id';
  String get label => '${provider==PhoneProvider.ollama?'Ollama':provider==PhoneProvider.native?'Native CPU':'llama.cpp'} · $id';
}

/// Immutable per-discovery snapshot; O(n) creation, average O(1) lookups.
class LocalModelIndex {
  LocalModelIndex(Iterable<LocalModel> source): models=List.unmodifiable(source){
    final entries=<String,LocalModel>{};
    for(final model in models){entries.putIfAbsent(model.key,()=>model);}
    byKey=Map.unmodifiable(entries);
  }
  final List<LocalModel> models;
  late final Map<String,LocalModel> byKey;
  LocalModel require(String key)=>byKey[key]??(throw StateError('Selected model is not available.'));
}

/// Only probe providers explicitly selected; automatic discovery stays available.
Set<PhoneProvider>? councilProviders(List<String> selected){
  if(selected.isEmpty)return null;
  final keys=selected.toSet();
  return {for(final provider in PhoneProvider.values)if(keys.any((key)=>key.startsWith('${provider.name}:')))provider};
}

/// Local-only transport: fixed loopback endpoints, no redirects, proxies, or
/// automatic downloads. The user must trust the runtime and disable its cloud mode.
class PhoneModel {
  HttpClient? _active;
  bool _cancelled=false;
  Map<String,dynamic>? metrics;
  bool _nativeActive=false;
  bool replyLimited=false;
  void cancel(){_cancelled=true;_active?.close(force:true);if(_nativeActive)unawaited(NativeInference.cancel());}
  static const ollama='http://127.0.0.1:11434';
  static const llama='http://127.0.0.1:8080';
  String _base(PhoneProvider p)=>p==PhoneProvider.ollama?ollama:llama;
  static bool safeId(Object? name)=>name is String && name.isNotEmpty && name.length<=240 &&
    !RegExp(r'cloud|remote|embed|minilm|nomic|bge-|rerank',caseSensitive:false).hasMatch(name);
  static bool remote(Map row)=>['remote_model','remote_host','cloud'].any((k){
    final v=row[k];return v!=null && v!=false && v!='';
  });
  static List<LocalModel> parseModels(PhoneProvider provider,Map<String,dynamic> data){
    final rows=data[provider==PhoneProvider.ollama?'models':'data'];
    if(rows is! List)return [];
    final found=<String,LocalModel>{};
    for(final row in rows.take(100)){
      if(row is! Map||remote(row))continue;
      final id=provider==PhoneProvider.ollama?(row['name']??row['model']):row['id'];
      final size=row['size'];
      if(!safeId(id))continue;
      if(provider==PhoneProvider.ollama&&(size is! int||size<=0))continue;
      final item=LocalModel(provider,id as String,size is int?size:0);
      found[item.key]=item;
    }
    return found.values.toList();
  }
  Future<T> _request<T>(PhoneProvider provider,String path,Map<String,dynamic>? body,
      Future<T> Function(HttpClientResponse) consume,{Duration timeout=const Duration(minutes:4)}) async {
    if(_cancelled)throw StateError('Cancelled');
    final client=HttpClient();_active=client;
    client.findProxy=(_)=>'DIRECT';client.connectionTimeout=const Duration(seconds:3);
    try{
      final uri=Uri.parse('${_base(provider)}$path');
      final req=body==null?await client.getUrl(uri):await client.postUrl(uri);
      req.followRedirects=false;
      if(body!=null){req.headers.contentType=ContentType.json;req.add(utf8.encode(jsonEncode(body)));}
      final response=await req.close().timeout(timeout);
      if(response.statusCode!=200)throw StateError('Local runtime rejected the request (${response.statusCode}).');
      return await consume(response).timeout(timeout);
    }finally{_active=null;client.close(force:true);}
  }
  Future<Map<String,dynamic>> _json(PhoneProvider p,String path,[Map<String,dynamic>? body,Duration timeout=const Duration(minutes:4)])=>
    _request(p,path,body,(response)async{
      final bytes=<int>[];
      await for(final part in response.timeout(const Duration(seconds:45))){
        bytes.addAll(part);if(bytes.length>1000000)throw const FormatException('Phone model output too large.');
      }
      return jsonDecode(utf8.decode(bytes)) as Map<String,dynamic>;
    },timeout:timeout);
  Future<List<LocalModel>> discover({bool preferNative=false,Set<PhoneProvider>? only}) async{
    final found=<LocalModel>[];
    if(only==null||only.contains(PhoneProvider.native))for(final row in await NativeInference.catalog()){
      final id=row['id'],size=row['size'];
      if(id is String&&size is int&&size>0)found.add(LocalModel(PhoneProvider.native,id,size));
    }
    if(only==null&&preferNative&&found.isNotEmpty)return found;
    for(final p in [PhoneProvider.ollama,PhoneProvider.llama]){
      if(only!=null&&!only.contains(p))continue;
      if(_cancelled)throw StateError('Cancelled');
      try{
        final data=await _json(p,p==PhoneProvider.ollama?'/api/tags':'/v1/models',null,const Duration(seconds:4));
        found.addAll(parseModels(p,data));
      }catch(_){if(_cancelled)rethrow;}
    }
    // Prefer a small installed Ollama text model; explicit choice overrides this.
    found.sort((a,b){
      final provider=a.provider.index.compareTo(b.provider.index);
      return provider!=0?provider:a.bytes.compareTo(b.bytes);
    });
    return found;
  }
  Future<String> model() async{
    final models=await discover();
    if(models.isEmpty)throw StateError('No local chat models detected.');
    return models.first.id;
  }
  Future<String> answer(String q,List<Map<String,String>> history,{LocalModel? selected,List<LocalModel>? catalog,LocalModelIndex? catalogIndex,void Function(String)? onDelta,String memory='',bool short=false,bool keepWarm=true,String? imagePath,void Function(ContextManifest)? onContext,List<RecallCandidate> recall=const [],ContextManifest? prepared,String cacheScope=""}) async{
    metrics=null;replyLimited=false;
    final index=catalogIndex??LocalModelIndex(catalog??await discover(preferNative:selected==null||selected.provider==PhoneProvider.native,only:selected==null?null:{selected.provider}));
    if(index.models.isEmpty)throw StateError('No local chat models detected.');
    final chosen=selected==null?index.models.first:index.require(selected.key);
    final capacity=chosen.provider==PhoneProvider.llama?3000:5200;
    final profile=personalProfileContext(memory,q,capacity);
    final policy=phonePolicy+(profile.isEmpty?'':' User-provided personal context: '+profile);
    final manifest=prepared??packContext(policy,q,history,byteBudget:capacity,model:chosen.id,recall:recall);
    if(utf8.encode(jsonEncode(manifest.messages)).length>capacity)throw StateError("Prepared context exceeds model budget.");
    onContext?.call(manifest);
    final messages=manifest.messages.map((m)=>Map<String,dynamic>.from(m)).toList();
    final watch=Stopwatch()..start();int? first;
    final limit=short&&history.isEmpty?64:256;
    void delta(String s){first??=watch.elapsedMilliseconds;onDelta?.call(s);}
    if(chosen.provider==PhoneProvider.native){
      if(imagePath!=null)throw UnsupportedError('Native text model does not support vision');
      _nativeActive=true;
      try{
        final answer=await NativeInference.answer(chosen.id,messages,limit:limit,keep:keepWarm,scope:cacheScope,onDelta:delta);
        if(_cancelled)throw StateError('Cancelled');
        metrics=performanceMetrics(answer.metrics,first,watch.elapsedMilliseconds);
        replyLimited=(answer.metrics['eval_count'] as num? ?? 0)>=limit;
        return answer.text;
      }finally{_nativeActive=false;}
    }
    if(chosen.provider==PhoneProvider.ollama){
      // Check model metadata again before sending any conversation.
      final info=await _json(chosen.provider,'/api/show',{'model':chosen.id},const Duration(seconds:8));
      if(remote(info))throw StateError('Cloud or remote model rejected.');
      final capabilities=info['capabilities'];
      if(capabilities is List&&!capabilities.contains('completion'))throw StateError('Selected model does not support chat.');
      if(imagePath!=null){
        if(capabilities is! List||!capabilities.contains('vision'))throw UnsupportedError('Model has no detected vision capability');
        final file=File(imagePath);if(await file.length()>8*1024*1024)throw StateError('Image exceeds 8 MiB');
        messages.last['images']=[base64Encode(await file.readAsBytes())];
      }
      final metadataMs=watch.elapsedMilliseconds;
      return _request(chosen.provider,'/api/chat',{'model':chosen.id,'messages':messages,'stream':true,
        if(capabilities is List&&capabilities.contains('thinking')&&!chosen.id.toLowerCase().contains('gpt-oss'))'think':false,
        'keep_alive':keepWarm?'5m':0,'options':{'num_ctx':4096,'num_predict':limit,'temperature':0.3}},(res)async{
        final out=StringBuffer();var size=0;var done=false;
        // Bound input before line splitting; never expose hidden thinking tokens.
        final lines=res.timeout(const Duration(seconds:90)).map((bytes){
          size+=bytes.length;if(size>1000000)throw const FormatException('Local response too large.');return bytes;
        }).transform(utf8.decoder).transform(const LineSplitter());
        await for(final line in lines){
          if(line.trim().isEmpty)continue;
          final value=jsonDecode(line) as Map<String,dynamic>;
          if(value['error']!=null)throw StateError('Local inference failed.');
          final delta=value['message']?['content'];
          if(delta is String&&delta.isNotEmpty){out.write(delta);first??=watch.elapsedMilliseconds;onDelta?.call(delta);}
          if(value['done']==true){done=true;replyLimited=value['done_reason']=='length';metrics=performanceMetrics(value,first,watch.elapsedMilliseconds)..['metadataMs']=metadataMs;break;}
        }
        if(!done||out.toString().trim().isEmpty)throw StateError('Local inference did not complete.');
        return out.toString();
      });
    }
    if(imagePath!=null)throw UnsupportedError('Vision not verified for this runtime');
    final data=await _json(chosen.provider,'/v1/chat/completions',{'model':chosen.id,'stream':false,'max_tokens':384,'temperature':0.3,'messages':messages});
    final answer=data['choices']?[0]?['message']?['content'];
    if(answer is! String||answer.trim().isEmpty)throw StateError('Local runtime returned no text.');
    replyLimited=data['choices']?[0]?['finish_reason']=='length';
    metrics=performanceMetrics({},null,watch.elapsedMilliseconds);
    return answer;
  }
}

/// Numeric only; never records prompt, model output or reasoning.
Map<String,dynamic> performanceMetrics(Map raw,int? first,int total){
  final result=<String,dynamic>{'requestMs':total,if(first!=null)'firstTextMs':first};
  for(final key in ['load_duration','prompt_eval_duration','eval_duration','total_duration','first_token_ns']){
    final value=raw[key];if(value is int&&value>=0)result[key]=value;
  }
  for(final key in ['prompt_eval_count','cached_prompt_tokens','requested_offload_layers','eval_count','appPssBeforeKiB','appPssAfterKiB','thermalBefore','thermalAfter']){
    final value=raw[key];if(value is int&&value>=0)result[key]=value;
  }
  final n=result['eval_count'],d=result['eval_duration'];
  if(n is int&&d is int&&d>0)result['tokensPerSecond']=n*1e9/d;
  return result;
}
