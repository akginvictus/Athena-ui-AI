import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/conversation_context.dart';
void main(){
 final cases=jsonDecode(File('test/context_dna_cases.json').readAsStringSync()) as List;
 for(final c in cases){test('DNA ${c['name']}',(){
  final result=selectRecall(c['query'] as String,(c['history'] as List? ?? []).map((r)=>Map<String,String>.from(r as Map)).toList(),(c['chats'] as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList(),activeId:'active',enabled:c['enabled']!=false);
  expect(result.where((r)=>r.excludedReason==null).expand((r)=>r.refs).toList()..sort(),(List<String>.from(c['included'])..sort()));
  expect(result.where((r)=>r.excludedReason!=null).expand((r)=>r.refs).toList()..sort(),(List<String>.from(c['excluded'])..sort()));
 });}
}
