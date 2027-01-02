import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/main.dart';
import 'package:athena_mobile/native_inference.dart';
import 'package:athena_mobile/exact_math.dart';
import 'package:athena_mobile/gateway.dart';
import 'package:athena_mobile/web_search.dart';
void main(){
  test('exact numeric contract matches desktop',(){
    expect(exactMath('100 + 70'),'170');
    expect(exactMath('1 8 who is bigger'),'8 is larger.');
    expect(exactMath('Which is larger, -2 or -8?'),'-2 is larger.');
    expect(exactMath('Compare that with 8'),isNull);
    expect(exactMath('1+2 and search web'),isNull);
  });
  testWidgets('direct utility works without a model or Mac connection', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final calls=<String>[];final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(native,(call)async{calls.add(call.method);return call.method=='tasks'?'[]':null;});
    messenger.setMockMethodCallHandler(NativeInference.channel,(call)async{calls.add(call.method);return call.method=='catalog'?[]:null;});
    addTearDown(()=>messenger.setMockMethodCallHandler(NativeInference.channel,null));
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'What is 47 times 13?');
    await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
    expect(find.text('611',findRichText:true),findsOneWidget);
    expect(calls, isNot(contains('nanoAnswer')));
    expect(calls, isNot(contains('answer')));
    expect(tester.takeException(),isNull);
  });
  testWidgets('Talk uses current chat and drops cancelled recognition', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final pending=Completer<String?>(); int listens=0; int speaks=0; String? saved;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(native,(call)async{
      if(call.method=='loadWorkspace')return saved;
      if(call.method=='storeWorkspace'){saved=call.arguments as String;return null;}
      if(call.method=='tasks')return '[]';
      if(call.method=='listen'){listens++;return listens==1?'hello':await pending.future;}
      if(call.method=='speak'){speaks++;return 'offline UK';}
      if(call.method=='voicePlaying')return false;
      return null;
    });
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.tap(find.text('Talk'));await tester.pumpAndSettle();
    expect(find.text('Ready to talk'),findsOneWidget);
    expect(find.byTooltip('Stop voice turn'),findsOneWidget);
    expect(find.byType(AthenaActivity),findsNothing);
    await tester.tap(find.byTooltip('Start voice turn'));await tester.pump();
    await tester.pump(const Duration(seconds:1));await tester.pumpAndSettle();
    expect(speaks,1);expect(saved,contains('Hello! How can I help?'));
    await tester.tap(find.byTooltip('Start voice turn'));await tester.pump();
    expect(find.text('Listening…'),findsOneWidget);
    await tester.tap(find.byTooltip('End voice'));await tester.pumpAndSettle();
    pending.complete('stale voice');await tester.pumpAndSettle();
    expect(saved,isNot(contains('stale voice')));
    expect(find.text('Hello! How can I help?',findRichText:true),findsOneWidget);
    expect(tester.takeException(),isNull);
  });

  testWidgets('Talk reports delayed playback failure and clears speaking state', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(native,(call)async{
      if(call.method=='tasks')return '[]';
      if(call.method=='listen')return 'hello';
      if(call.method=='speak')return 'offline UK';
      if(call.method=='voicePlaying')throw PlatformException(code:'VOICE',message:'Playback failed');
      return null;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(native,null));
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.tap(find.text('Talk'));await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Start voice turn'));await tester.pump();
    await tester.pump(const Duration(seconds:1));await tester.pumpAndSettle();
    expect(find.text('Offline speech playback failed. Check your selected voice.'),findsOneWidget);
    expect(find.text('Ready to talk'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });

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
  testWidgets('failed local inference preserves request in encrypted workspace before and after the call', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(393,900);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    String? saved;bool pendingWasStored=false;
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(native,(call)async{
      if(call.method=='loadWorkspace')return saved;
      if(call.method=='storeWorkspace'){saved=call.arguments as String;return null;}
      if(call.method=='nanoStatus')return 'available';
      if(call.method=='nanoAnswer'){pendingWasStored=saved?.contains('"pending":true')==true;throw PlatformException(code:'TEST',message:'Inference interrupted');}
      if(call.method=='tasks')return '[]';
      return null;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(native,null));
    await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
    await tester.tap(find.text('General chat'));await tester.pumpAndSettle();
    await tester.tap(find.text('Gemini Nano · on device'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'Describe a synthetic test scenario.');
    await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
    expect(pendingWasStored,true);
    final rows=(jsonDecode(saved!)['chats'] as List).single['messages'] as List;
    expect(rows.single['content'],'Describe a synthetic test scenario.');
    expect(rows.single['incomplete'],true);
    expect(rows.single['pending'],isNull);
    expect(find.text('Request failed · retry manually'),findsOneWidget);
    expect(tester.takeException(),isNull);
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
  testWidgets('single local Nano Council falls back without Mac and records actual model', (tester) async {
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(NativeInference.channel,(call)async=>call.method=='catalog'?[]:null);
    addTearDown(()=>messenger.setMockMethodCallHandler(NativeInference.channel,null));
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
      await tester.tap(find.text('Hub').last);await tester.pumpAndSettle();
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

