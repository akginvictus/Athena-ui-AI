import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/memory_sources.dart';
import 'package:athena_mobile/conversation_context.dart';
import 'package:athena_mobile/workspace_backup.dart';

Map<String,dynamic> source(String text,{String id='a',String kind='folder'})=>{'id':List.filled(64,id).join(),'name':'Personal','kind':kind,'updated':1,'skipped':0,'limited':false,'documents':[{'name':'orion.txt','truncated':false,'sections':[{'text':text,'location':'lines 1-3'}]}]};
void main(){
 test('file and folder snapshots are eligible only on relevant queries',(){
   final rows=validateMemorySources([source('Project Orion budget is 23750 euros.'),source('Project Nebula code is BLUE-47.',id:'b',kind:'file')]);
   final candidates=memoryCandidates('Orion budget?',[],rows);
   expect(candidates.single.text,contains('23750'));
   expect(memoryCandidates('giraffe?',[],rows),isEmpty);
   final result=packContext(phonePolicy,'Orion budget?',[],byteBudget:5200,recall:candidates);
   expect(jsonEncode(result.messages),contains('23750'));
   expect(result.recallIncluded.single['reason'],'matched_personal_source');
   expect(result.messages.first['content'],phonePolicy);
 });
 test('replacement and deletion do not retrieve old snapshot',(){
   final old=source('Orion budget 23750');
   final replacement=source('Orion budget 45678');
   expect(memoryCandidates('Orion budget',[],validateMemorySources([old])).single.text,contains('23750'));
   expect(memoryCandidates('Orion budget',[],validateMemorySources([replacement])).single.text,isNot(contains('23750')));
   expect(memoryCandidates('Orion budget',[],[]),isEmpty);
   expect(()=>validateMemorySources([old,replacement]),throwsFormatException);
 });
 test('workspace backup restores allowed snapshots and excludes unrelated fields',(){
   final rows=[source('Orion budget 23750')];
   final restored=validatedWorkspace(jsonEncode({'chats':[],'memory':'','memorySources':rows,'credentials':'secret'}));
   expect(restored['memorySources'],rows);
   expect(restored.containsKey('credentials'),false);
   expect(()=>validateMemorySources([{'id':'invalid'}]),throwsFormatException);
 });
}
