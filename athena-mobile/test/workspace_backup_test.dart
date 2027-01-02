import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/workspace_backup.dart';
void main(){
 test('portable workspace retains raw messages but never imports credentials',(){
  final data={'active':'a','memory':'private','savedRecall':true,'chats':[{'id':'a','title':'Example','updated':1,'messages':[{'role':'user','content':'ORION-729'},{'role':'assistant','content':'Yes'}]}],'pair':'secret','tasks':[{'task':'external action'}]};
  final restored=validatedWorkspace(jsonEncode(data));
  expect(restored['chats'],data['chats']);expect(restored['memory'],'private');expect(restored['savedRecall'],true);
  expect(restored.containsKey('pair'),false);expect(restored.containsKey('tasks'),false);
 });
 test('restores valid native and Ollama timing fields without accepting arbitrary metadata',(){
  final performance={'requestMs':500,'firstTextMs':100,'cached_prompt_tokens':40,'requested_offload_layers':0,'metadataMs':25,'tokensPerSecond':29.0};
  final message={'role':'assistant','content':'Answer','performance':performance};
  final data={'memory':'','chats':[{'id':'a','title':'Example','updated':1,'messages':[message]}]};
  expect(validatedWorkspace(jsonEncode(data))['chats'],data['chats']);
  performance['private_unknown']=1;
  expect(()=>validatedWorkspace(jsonEncode(data)),throwsFormatException);
 });
 test('duplicate chat and malformed evidence fail before persistence',(){
  final chat={'id':'a','title':'Test','updated':1,'messages':[]};
  expect(()=>validatedWorkspace(jsonEncode({'memory':'','chats':[chat,chat]})),throwsFormatException);
  expect(()=>validatedWorkspace(jsonEncode({'memory':'','chats':[{'id':'b','title':'bad','updated':1,'messages':[{'role':'user','content':'x','document':{'sections':[{}]}}]}]})),throwsFormatException);
 });
}
