import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/native_inference.dart';
import 'package:athena_mobile/phone_model.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(()=>messenger.setMockMethodCallHandler(NativeInference.channel,null));
  test('native catalog has priority without reaching Termux',()async{
    messenger.setMockMethodCallHandler(NativeInference.channel,(call)async{
      expect(call.method,'catalog');
      return [{'id':'fixture.gguf','size':1024}];
    });
    final models=await PhoneModel().discover(only:{PhoneProvider.native});
    expect(models.single.provider,PhoneProvider.native);
  });
  test('native stream preserves UTF-8, context, metrics and no HTTP transport',()async{
    messenger.setMockMethodCallHandler(NativeInference.channel,(call)async{
      expect(call.method,'answer');
      final args=call.arguments as Map;
      expect(args['scope'],'test-chat');
      expect(args['messages'].last['content'],'Summarise it.');
      expect(args['messages'][2]['content'],'Earlier full answer');
      final request=args['request'];
      Future<void> emit(List<int> data)async{
        await messenger.handlePlatformMessage(NativeInference.channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall('delta',{'request':request,'bytes':Uint8List.fromList(data)})),(_){});
      }
      await emit([0xe2,0x82]);await emit([0xac,0x21]);
      return {'eval_count':2,'eval_duration':500000000,'load_duration':1000};
    });
    final model=PhoneModel();
    const local=LocalModel(PhoneProvider.native,'fixture.gguf',1024);
    final deltas=<String>[];
    final result=await model.answer('Summarise it.',[{'role':'user','content':'Question'},{'role':'assistant','content':'Earlier full answer'}],catalog:[local],cacheScope:"test-chat",onDelta:deltas.add);
    expect(result,'€!');expect(deltas.join(),'€!');expect(model.metrics!['tokensPerSecond'],4.0);
    await expectLater(model.answer('image',[],catalog:[local],imagePath:'ignored'),throwsUnsupportedError);
  });
  test('resource metrics allow only numeric samples',(){
    final m=performanceMetrics({'appPssBeforeKiB':1024,'appPssAfterKiB':2048,'thermalBefore':1,'thermalAfter':2,'secret':'private','eval_count':2,'eval_duration':500000000},10,510);
    expect(m['appPssBeforeKiB'],1024);expect(m['thermalAfter'],2);
    expect(m['tokensPerSecond'],4.0);expect(m.containsKey('secret'),false);
  });
  test('performance receipt excludes arbitrary data and division by zero',(){
    expect(performanceMetrics({'eval_count':42,'eval_duration':0,'prompt':'secret'},12,40),{'requestMs':40,'firstTextMs':12,'eval_count':42,'eval_duration':0});
  });
}
