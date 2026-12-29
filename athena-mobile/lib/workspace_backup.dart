import 'dart:convert';
import 'memory_sources.dart';

/// Validate the full restored workspace before changing a single stored record.
/// Only portable conversation data and preferences are accepted; no credentials
/// or executable schedules can be imported.
Map<String,dynamic> validatedWorkspace(String raw){
  if(raw.length>1500000)throw const FormatException('Workspace exceeds current storage limit');
  final data=jsonDecode(raw);
  if(data is! Map<String,dynamic>||data['chats'] is! List||data['memory'] is! String)throw const FormatException('Invalid workspace');
  if((data['memory'] as String).length>1500)throw const FormatException('Invalid memory');
  final ids=<String>{};
  for(final c in data['chats']){
    if(c is! Map||c['id'] is! String||!(c['id'] as String).isNotEmpty||!ids.add(c['id'])||c['title'] is! String||c['updated'] is! int||c['messages'] is! List)throw const FormatException('Invalid conversation');
    for(final m in c['messages']){
      if(m is! Map||!['user','assistant','error'].contains(m['role'])||m['content'] is! String)throw const FormatException('Invalid message');
      for(final key in ['warning','engine','webQuestion']){if(m[key]!=null&&m[key] is! String)throw const FormatException('Invalid message metadata');}
      if(m['createdAt']!=null&&(m['createdAt'] is! int||m['createdAt']<0))throw const FormatException('Invalid message timestamp');
      if(m['elapsedMs']!=null&&m['elapsedMs'] is! int)throw const FormatException('Invalid duration');
      if(m['contextAudit']!=null){
        final a=m['contextAudit'];
        if(a is! Map||a['schemaVersion']!=1||a['model'] is! String||a['tokenCountMethod']!='utf8_json_bytes')throw const FormatException('Invalid context manifest');
        for(final key in ['estimatedBytes','byteBudget','firstTurn','totalTurns','omittedTurns']){if(a[key] is! int||a[key]<0)throw const FormatException('Invalid context count');}
        if(a['estimatedBytes']>a['byteBudget']||a['firstTurn']>a['totalTurns']||a['compressed'] is! bool)throw const FormatException('Invalid context bounds');
        for(final key in ['recallIncluded','recallExcluded']){final list=a[key];if(list is! List||list.length>12)throw const FormatException('Invalid recall references');for(final r in list){if(r is! Map||r['reason'] is! String||r['refs'] is! List||r['refs'].length>8||r['refs'].any((x)=>x is! String||x.length>256))throw const FormatException('Invalid recall record');}}
      }
      if(m['sources']!=null){if(m['sources'] is! List)throw const FormatException('Invalid source');for(final source in m['sources']){if(source is! Map||(source['location']!=null&&source['location'] is! String))throw const FormatException('Invalid source');}}
      if(m['document']!=null){
        final d=m['document'];
        if(d is! Map||d['name'] is! String||d['sections'] is! List||d['method'] is! String)throw const FormatException('Invalid document');
        for(final section in d['sections']){if(section is! Map||section['text'] is! String||section['location'] is! String)throw const FormatException('Invalid evidence');}
      }
    }
  }
  final active=data['active'];
  if(active!=null&&active is! String)throw const FormatException('Invalid active conversation');
  return {'active':active,'chats':data['chats'],'memory':data['memory'],'memorySources':validateMemorySources(data['memorySources']),'savedRecall':data['savedRecall']==true,'speak':data['speak']==true,
    'councilMembers':(data['councilMembers'] is List?(data['councilMembers'] as List).whereType<String>().take(4).toList():<String>[]),
    'councilSynth':data['councilSynth'] is String?data['councilSynth']:'nano'};
}
