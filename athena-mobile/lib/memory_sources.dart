import 'dart:convert';
import 'conversation_context.dart';

/// Explicitly imported local snapshots. Never send these records to the Mac or web.
List<Map<String,dynamic>> validateMemorySources(dynamic raw){
  if(raw==null)return [];
  if(raw is! List||raw.length>32)throw const FormatException('Too many memory sources');
  if(jsonEncode(raw).length>750000)throw const FormatException('Memory sources exceed storage limit');
  final ids=<String>{};final result=<Map<String,dynamic>>[];
  for(final source in raw){
    if(source is! Map||source['id'] is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(source['id'])||!ids.add(source['id'])||source['name'] is! String||(source['name'] as String).length>160||!['file','folder'].contains(source['kind'])||source['updated'] is! int||source['skipped'] is! int||source['limited'] is! bool||source['documents'] is! List)throw const FormatException('Invalid memory source');
    final documents=source['documents'] as List;
    if(documents.isEmpty||documents.length>24)throw const FormatException('Invalid source documents');
    for(final doc in documents){
      if(doc is! Map||doc['name'] is! String||(doc['name'] as String).length>240||doc['sections'] is! List||doc['truncated'] is! bool)throw const FormatException('Invalid source document');
      for(final section in doc['sections']){
        if(section is! Map||section['text'] is! String||section['location'] is! String||(section['location'] as String).length>160)throw const FormatException('Invalid source passage');
      }
    }
    result.add(Map<String,dynamic>.from(source));
  }
  return result;
}
List<RecallCandidate> memoryCandidates(String question,List<Map<String,String>> history,List<Map<String,dynamic>> sources){
  final follow=RegExp(r'\b(it|its|that|them|they|second|previous)\b',caseSensitive:false).hasMatch(question);
  final query=question+(follow&&history.length>=2?' '+history[history.length-2]['content']!:'');
  final terms=contextTerms(query).difference({'tell','about','please','could','would','should','know','information','document','file','source'});
  final identity=RegExp(r'^\s*(?:who am i|what do you know (?:about|of) me|tell me about myself|describe me|summari[sz]e my (?:profile|background|career|experience)|my professional (?:timeline|timelines|history))\s*[?!.]*\s*$',caseSensitive:false).hasMatch(question);
  if(terms.isEmpty&&!identity)return [];
  final ranked=<RecallCandidate>[],seen=<String>{};
  for(final source in sources){
    var order=0;
    for(final doc in source['documents'] as List){
      for(final section in doc['sections'] as List){
        final ref='memory-${source['id']}:${order++}';
        final body=section['text'] as String;
        final hits=terms.intersection(contextTerms(body)).length;
        final profile=RegExp(r'personal|career|professional|profile|resume|cv|about.me',caseSensitive:false).hasMatch(doc['name'].toString());
        final facts=RegExp(r'\b(name|career|education|experience|founded|worked|role|professional|degree|skills|employer)\b',caseSensitive:false).allMatches(body).length;
        if(hits==0&&(!identity||(!profile&&facts==0)))continue;
        final excerpt=extractContext(body,identity?'name career education experience role founder':query,identity?320:240);
        if(!seen.add(excerpt))continue;
        final label=extractContext('${doc['name']} · ${section['location']}',query,95);
        ranked.add(RecallCandidate('[Personal source: $label] $excerpt',[ref],hits*4+(identity?(profile?10:0)+facts.clamp(0,8).toInt():0),source['updated'] as int,order,null,'memory-${source['id']}'));
      }
    }
  }
  ranked.sort((a,b){final n=b.score.compareTo(a.score);return n!=0?n:a.refs.first.compareTo(b.refs.first);});
  return ranked.take(4).toList();
}
