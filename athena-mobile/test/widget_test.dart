import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/main.dart';
import 'package:athena_mobile/gateway.dart';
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
  for(final size in [const Size(320,800),const Size(393,900),const Size(720,840),const Size(840,720)]){
    testWidgets('adaptive workspace $size',(tester)async{
      tester.view.devicePixelRatio=1;tester.view.physicalSize=size;
      addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(native,(call)async=>call.method=='tasks'?'[]':null);
      await tester.pumpWidget(const AthenaApp());await tester.pumpAndSettle();
      expect(find.text('Athena'),findsOneWidget);
      expect(find.text('What can I do for you?'),findsOneWidget);
      expect(tester.takeException(),isNull);
      await tester.tap(find.text('Life').last);await tester.pumpAndSettle();
      expect(find.text('New reminder'),findsOneWidget);
      expect(tester.takeException(),isNull);
      await tester.tap(find.text('Settings').last);await tester.pumpAndSettle();
      expect(find.text('Private pairing JSON'),findsNothing);
      await tester.tap(find.text('Ask').last);await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField),'hello');
      await tester.tap(find.byTooltip('Send'));await tester.pumpAndSettle();
      expect(find.text('Choose your intelligence'),findsOneWidget);
      await tester.tap(find.text('Not now'));await tester.pumpAndSettle();
      expect(find.text('hello'),findsOneWidget);
      expect(tester.takeException(),isNull);
    });
  }
}

