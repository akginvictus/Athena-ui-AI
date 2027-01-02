import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';

class NativeReply {
  NativeReply(this.text,this.metrics);
  final String text;
  final Map<dynamic,dynamic> metrics;
}
class NativeInference {
  static const channel=MethodChannel('athena/inference');
  static int _serial=0;
  static bool _active=false;
  static Future<List<Map>> catalog()async{
    try{return (await channel.invokeListMethod<Map>('catalog')??[]);}
    catch(_){return [];}
  }
  static Future<void> openModelPage()=>channel.invokeMethod<void>('modelPage');
  static Future<String?> importModel()=>channel.invokeMethod<String>('import');
  static Future<bool> available()async{
    try{return await channel.invokeMethod<bool>('available')??false;}catch(_){return false;}
  }
  static Future<void> clearCache()async{try{await channel.invokeMethod<void>('clearCache');}catch(_){}}
  static Future<void> cancel()async{try{await channel.invokeMethod<void>('cancel');}catch(_){}}
  static Future<NativeReply> answer(String id,List<Map<String,dynamic>> messages,{required int limit,required bool keep,String scope="",void Function(String)? onDelta})async{
    if(_active)throw StateError('Native engine busy');
    _active=true;
    final request=(++_serial).toString();
    final chunks=StreamController<List<int>>();
    final output=StringBuffer();
    final decoded=const Utf8Decoder(allowMalformed:true).bind(chunks.stream).listen((piece){output.write(piece);onDelta?.call(piece);});
    final complete=decoded.asFuture<void>();
    // Register before sending the request. UTF-8 bytes may span model tokens.
    channel.setMethodCallHandler((call)async{
      if(call.method=='delta'&&call.arguments is Map&&call.arguments['request']==request){
        final bytes=call.arguments['bytes'];
        if(bytes is Uint8List&&!chunks.isClosed)chunks.add(bytes);
      }
    });
    try{
      final stats=await channel.invokeMapMethod<dynamic,dynamic>('answer',{'request':request,'id':id,'messages':messages,'limit':limit,'keep':keep,'scope':scope});
      await chunks.close();await complete;
      if(output.toString().trim().isEmpty||stats==null)throw StateError('Native model returned no text');
      return NativeReply(output.toString(),stats);
    }finally{
      channel.setMethodCallHandler(null);
      if(!chunks.isClosed){await chunks.close();await complete.catchError((_){});}
      _active=false;
    }
  }
}
