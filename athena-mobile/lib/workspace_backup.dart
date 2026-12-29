import 'dart:convert';
import 'conversation_context.dart' show personalMemoryLimit;

/// Validate the full restored workspace before changing a single stored record.
/// Only portable conversation data and preferences are accepted; no credentials
/// or executable schedules can be imported.
Map<String,dynamic> validatedWorkspace(String raw){
  if(raw.length>1500000)throw const FormatException('Workspace exceeds current storage limit');
  final data=jsonDecode(raw);
  if(data is! Map<String,dynamic>||data['chats'] is! List||data['memory'] is! String)throw const FormatException('Invalid workspace');
  if((data['memory'] as String).length>personalMemoryLimit)throw const FormatException('Invalid memory');
  final ids=<String>{};
  for(final c in data['chats']){
    if(c is! Map||c['id'] is! String||!(c['id'] as String).isNotEmpty||!ids.add(c['id'])||c['title'] is! String||c['updated'] is! int||c['messages'] is! List)throw const FormatException('Invalid conversation');
    for(final m in c['messages']){
      if(m is! Map||!['user','assistant','error'].contains(m['role'])||m['content'] is! String)throw const FormatException('Invalid message');
      for(final key in ['warning','engine','webQuestion']){if(m[key]!=null&&m[key] is! String)throw const FormatException('Invalid message metadata');}
      if(m['elapsedMs']!=null&&m['elapsedMs'] is! int)throw const FormatException('Invalid duration');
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
  return {'active':active,'chats':data['chats'],'memory':data['memory'],'recallEnabled':data['recallEnabled']!=false,'speak':data['speak']==true,
    'councilMembers':(data['councilMembers'] is List?(data['councilMembers'] as List).whereType<String>().take(4).toList():<String>[]),
    'councilSynth':data['councilSynth'] is String?data['councilSynth']:'nano'};
}
