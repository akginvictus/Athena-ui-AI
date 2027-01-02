import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/phone_model.dart';
import 'package:athena_mobile/council_context.dart';

void main(){
  test('model index preserves identity, ordering and snapshot isolation',(){
    const a=LocalModel(PhoneProvider.native,'same',1);
    const b=LocalModel(PhoneProvider.ollama,'same',2);
    final rows=[a,b,const LocalModel(PhoneProvider.native,'same',3)];
    final index=LocalModelIndex(rows);rows.clear();
    expect(index.require(a.key),same(a));expect(index.require(b.key),same(b));
    expect(()=>index.require('missing'),throwsStateError);
    expect(()=>index.byKey.clear(),throwsUnsupportedError);
  });
  test('explicit Council probes only selected provider families',()async{
    expect(councilProviders([]),isNull);
    expect(councilProviders(['nano']),isEmpty);
    expect(councilProviders(['nano','native:qwen.gguf']),{PhoneProvider.native});
    expect(councilProviders(['ollama:qwen','llama:local']),{PhoneProvider.ollama,PhoneProvider.llama});
    expect(await PhoneModel().discover(only:{}),isEmpty);
  });
  test('only installed chat-capable Ollama candidates are listed',(){
    final rows=PhoneModel.parseModels(PhoneProvider.ollama,{'models':[
      {'name':'qwen2.5:3b','size':1900000000},
      {'name':'qwen:cloud','size':1},
      {'name':'innocent','size':1,'remote_host':'example.test'},
      {'name':'empty','size':0},
      {'name':'embeddinggemma','size':123},
      {'name':'qwen2.5:3b','size':1900000000},
    ]});
    expect(rows.map((m)=>m.id),['qwen2.5:3b']);
  });
  test('llama compatible catalog excludes remote and embedding entries',(){
    final rows=PhoneModel.parseModels(PhoneProvider.llama,{'data':[{'id':'local.gguf'},{'id':'remote-model'},{'id':'bge-embed'}]});
    expect(rows.map((m)=>m.id),['local.gguf']);
  });
  test('Ollama loopback end-to-end wire protocol, streaming and explicit selection',()async{
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,11434);
    final paths=<String>[]; Map? posted; var vision=false; var limited=false;
    final listen=server.listen((req)async{
      paths.add(req.uri.path);
      req.response.headers.contentType=ContentType.json;
      if(req.uri.path=='/api/tags'){
        req.response.write(jsonEncode({'models':[{'name':'qwen2.5:3b','size':1900000000},{'name':'cloud','size':10}]}));
      }else if(req.uri.path=='/api/show'){
        await req.cast<List<int>>().transform(utf8.decoder).join();
        req.response.write(jsonEncode({'capabilities':['completion',if(vision)'vision',if(limited)'thinking']}));
      }else if(req.uri.path=='/api/chat'){
        posted=jsonDecode(await req.cast<List<int>>().transform(utf8.decoder).join()) as Map;
        req.response.writeln(jsonEncode({'message':{'content':'Hello '},'done':false}));
        req.response.writeln(jsonEncode({'message':{'content':'Zeus!'},'done':false}));
        req.response.writeln(jsonEncode({'done':true,if(limited)'done_reason':'length'}));
      }else{req.response.statusCode=404;}
      await req.response.close();
    });
    try{
      final model=PhoneModel();
      final found=await model.discover();
      final qwen=found.firstWhere((m)=>m.provider==PhoneProvider.ollama);
      final deltas=<String>[];
      expect(await model.answer('hey',[],selected:qwen,onDelta:deltas.add),'Hello Zeus!');
      expect(deltas,['Hello ','Zeus!']);
      expect(posted!['model'],'qwen2.5:3b');
      expect(posted!['stream'],true);
      expect(paths,containsAllInOrder(['/api/tags','/api/show','/api/chat']));
      limited=true;
      await model.answer('Explain TCP.',[],selected:qwen,catalog:found,short:true);
      expect(model.replyLimited,isTrue);expect(posted!['think'],false);expect(model.metrics!['metadataMs'],isA<int>());
      limited=false;
      final shared=councilContext('Question with [D1] evidence',[], 'No quota',[],5200);
      await model.answer('Different fallback question',[],selected:qwen,catalog:found,prepared:shared);
      expect(posted!['messages'],shared.messages);expect(model.replyLimited,isFalse);
      // The capability check runs before reading or transmitting an image.
      final before=paths.where((p)=>p=='/api/chat').length;
      await expectLater(model.answer('image',[],selected:qwen,catalog:found,prepared:shared,imagePath:'/nonexistent.png'),throwsUnsupportedError);
      expect(paths.where((p)=>p=='/api/chat').length,before);
      vision=true;
      final tmp=await Directory.systemTemp.createTemp('athena-vision-test');
      try{
        final image=await File('${tmp.path}/pixel.png').writeAsBytes([1,2,3]);
        await model.answer('image',[],selected:qwen,catalog:found,prepared:shared,imagePath:image.path);
        expect(posted!['messages'].last['images'],['AQID']);
        expect(posted!['messages'].last['content'],shared.messages.last['content']);
      }finally{await tmp.delete(recursive:true);}
      await expectLater(model.answer('private',[],selected:const LocalModel(PhoneProvider.ollama,'missing',0)),throwsStateError);
    }finally{await server.close(force:true);await listen.cancel();}
  });
}
