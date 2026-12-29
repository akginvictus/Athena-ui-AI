import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/main.dart';
import 'package:athena_mobile/gateway.dart';
import 'package:athena_mobile/web_search.dart';
void main(){
  test('private IPv4 and exact certificate fingerprint required',(){
    final fingerprint=List.filled(64,'a').join();
    expect(Gateway.parse('{"url":"https://100.64.1.2:18443","fingerprint":"$fingerprint"}').url,'https://100.64.1.2:18443');
    expect(()=>Gateway.parse('{"url":"http://100.64.1.2:18443","fingerprint":"$fingerprint"}'),throwsFormatException);
    expect(()=>Gateway.parse('{"url":"https://8.8.8.8:18443","fingerprint":"$fingerprint"}'),throwsFormatException);
  });
  test('private connection code round trip',(){
    final fingerprint=List.filled(64,'a').join();
    final json=jsonEncode({'url':'https://100.64.1.2:18443','fingerprint':fingerprint,'code':'test'});
    final code='athena-pair:${base64Url.encode(utf8.encode(json)).replaceAll('=','')}';
    expect(Gateway.parse(code).fingerprint,fingerprint);
    expect(()=>Gateway.parse('athena-pair:bad!'),throwsA(isA<FormatException>()));
  });
  test('public search sends only query and formats HTTPS sources',(){
    final uri=PublicSearch.endpoint('Paris news');
    expect(uri.host,'api.search.brave.com');expect(uri.queryParameters['q'],'Paris news');expect(uri.queryParameters.keys.toSet(),{'q','count','text_decorations'});
    final result=PublicSearch.format({'web':{'results':[{'url':'https://example.org','title':'Example','description':'Update'},{'url':'file:///secret','title':'Forbidden'}]}});
    expect(result,contains('https://example.org'));expect(result,isNot(contains('Forbidden')));
  });
  test('keyless HTML sources and deterministic verification code',(){
    final rows=PublicSearch.normalRows('<div><div><div><a class="result__a" href="https://example.org">Example</a></div></div><a class="result__snippet">Evidence</a></div>');
    expect(rows.single['url'],'https://example.org');
    expect(Gateway.verification(List.filled(64,'a').join(),List.filled(64,'b').join(),List.filled(64,'c').join()),'MIMJZ');
  });
  testWidgets('restored web answer reaches Gemini Nano follow-up', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    const id='00000000000000000000000000000001';
    final prior='Public search result: '+List.filled(800,'x').join()+' ORION-729';
    String? sent;
    final saved=jsonEncode({'active':id,'chats':[{'id':id,'title':'Web result','messages':[
      {'role':'user','content':'Find project code','local':true},
      {'role':'assistant','content':prior,'local':true,'web':true,'webQuestion':'Find project code'}
    ],'updated':1}],'memory':'','speak':false});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(native,(call)async{
      if(call.method=='loadWorkspace')return saved;
      if(call.method=='nanoStatus')return 'available';
      if(call.method=='nanoAnswer'){sent=call.arguments as String;return 'ORION-729';}
      if(call.method=='tasks')return '[]';
      return null;
    });
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.tap(find.text('General chat'));await tester.pumpAndSettle();
    await tester.tap(find.text('Gemini Nano · on device'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'Summarise it.');
    await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
    expect(sent, isNotNull);
    expect(sent,contains('ORION-729'));
    expect(sent,contains('Summarise it.'));
    expect(tester.takeException(),isNull);
  });
  testWidgets('restored local document is available for Nano follow-up without Mac', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    const id='00000000000000000000000000000002';
    String? sent;
    final saved=jsonEncode({'active':id,'chats':[{'id':id,'title':'Document','messages':[
      {'role':'user','content':'Read report','local':true,'document':{'name':'report.pdf','method':'Local text','sections':[{'location':'page 89','text':'ORION budget is 950000 euros'}]}},
      {'role':'assistant','content':'I read a document.','local':true}
    ],'updated':1}],'memory':'','speak':false});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(native,(call)async{
      if(call.method=='loadWorkspace')return saved;
      if(call.method=='nanoStatus')return 'available';
      if(call.method=='nanoAnswer'){sent=call.arguments as String;return '950000 [D1]';}
      if(call.method=='tasks')return '[]';
      return null;
    });
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.tap(find.text('General chat'));await tester.pumpAndSettle();
    await tester.tap(find.text('Gemini Nano · on device'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'What is ORION budget?');
    await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
    expect(sent,contains('page 89'));expect(sent,contains('950000 euros'));expect(sent,contains('[D1]'));
    expect(tester.takeException(),isNull);
  });
  testWidgets('saved personal fact reaches Nano from a different conversation', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    String? sent;String? persisted;
    final saved=jsonEncode({'active':'new','chats':[
      {'id':'old','title':'Project Orion','updated':1,'messages':[{'role':'user','content':'Remember fictional Project Orion budget EUR 23,750 and purple elephant.','local':true},{'role':'assistant','content':'Acknowledged','local':true}]},
      {'id':'new','title':'New','updated':2,'messages':[]}
    ],'memory':List.filled(8000,'x').join(),'speak':false});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(native,(call)async{
      if(call.method=='loadWorkspace')return saved;
      if(call.method=='storeWorkspace'){persisted=call.arguments as String;return null;}
      if(call.method=='nanoStatus')return 'available';
      if(call.method=='nanoAnswer'){sent=call.arguments as String;return 'EUR 23,750 and purple elephant';}
      if(call.method=='tasks')return '[]';
      return null;
    });
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.tap(find.text('General chat'));await tester.pumpAndSettle();
    await tester.tap(find.text('Gemini Nano · on device'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'What is Project Orion budget?');
    await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
    expect(sent,contains('23,750'));expect(sent,contains('purple elephant'));expect(utf8.encode(sent!).length,lessThanOrEqualTo(5200));
    expect(persisted,contains('contextManifest'));expect(persisted,contains('chat:old:0'));expect(tester.takeException(),isNull);
  });
  testWidgets('single local Nano Council falls back without Mac and records actual model', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(native,(call)async{
      if(call.method=='nanoStatus')return 'available';
      if(call.method=='nanoAnswer')return 'Local answer';
      if(call.method=='tasks')return '[]';
      return null;
    });
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.tap(find.text('General chat'));await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Council · Phone compare'),120,scrollable:find.byType(Scrollable).last);
    await tester.tap(find.text('Council · Phone compare'));await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Use local Council'),120,scrollable:find.byType(Scrollable).last);
    await tester.tap(find.text('Use local Council'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'Explain photosynthesis');
    await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
    expect(find.textContaining('Council did not run',findRichText:true),findsWidgets);
    expect(tester.takeException(),isNull);
  });
  for(final size in [const Size(320,800),const Size(393,900),const Size(720,840),const Size(840,720)]){
    testWidgets('adaptive workspace $size',(tester)async{
      tester.view.devicePixelRatio=1;tester.view.physicalSize=size;
      addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
      String? saved;final scheduled=<Map<String,dynamic>>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(native,(call)async{if(call.method=='storeWorkspace'){saved=call.arguments as String;return null;}if(call.method=='loadWorkspace')return saved;if(call.method=='schedule'){scheduled.add(Map<String,dynamic>.from(call.arguments as Map)..['exact']=false);return 'Reminder saved';}return call.method=='tasks'?jsonEncode(scheduled):null;});
      await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
      expect(find.text('Athena'),findsOneWidget);
      expect(find.text('What can I do for you?'),findsOneWidget);
      expect(tester.takeException(),isNull);
      await tester.tap(find.text('Life').last);await tester.pumpAndSettle();
      expect(find.text('New reminder'),findsOneWidget);
      await tester.tap(find.text('New reminder'));await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField),'Test reminder');
      await tester.tap(find.text('Repeat daily'));await tester.pumpAndSettle();
      await tester.tap(find.text('Schedule'));await tester.pumpAndSettle();
      expect(scheduled.single['title'],'Test reminder');expect(scheduled.single['daily'],true);
      expect(find.text('Test reminder'),findsOneWidget);
      await tester.pump(const Duration(seconds:5));await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
      expect(tester.takeException(),isNull);
      await tester.tap(find.text('Settings').last);await tester.pumpAndSettle();
      expect(find.text('Private pairing JSON'),findsNothing);
      await tester.tap(find.text('Ask').last);await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField),'hello');
      await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
      expect(find.text('Hello! How can I help?',findRichText:true),findsOneWidget);
      await tester.tap(find.byTooltip('Attach document or photo'));await tester.pumpAndSettle();
      expect(find.text('Add to conversation'),findsOneWidget);
      expect(find.text('Audio'),findsOneWidget);
      await tester.tapAt(const Offset(10,10));await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Chat history'));await tester.pumpAndSettle();
      expect(find.text('Conversations'),findsOneWidget);
      expect(find.text('hello',findRichText:true),findsWidgets);
      expect(saved,isNotNull);
      await tester.pumpWidget(const SizedBox());await tester.pumpAndSettle();
      await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
      expect(find.text('Hello! How can I help?',findRichText:true),findsOneWidget);
      expect(tester.takeException(),isNull);
    });
  }
}

