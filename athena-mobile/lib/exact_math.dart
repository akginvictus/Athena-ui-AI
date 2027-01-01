/// Deliberately narrow grammar: no context, data, tools, or arbitrary evaluation.
String? exactMath(String input) {
  final q=input.trim().toLowerCase().replaceFirst(RegExp(r'[?.!]\s*(?:reply with|output|reply) (?:only the number|the number only)[.!?]?$'),'').replaceAll(RegExp(r'\b(?:times|multiplied by)\b'),'*').replaceAll(RegExp(r'\bplus\b'),'+').replaceAll(RegExp(r'\bminus\b'),'-');
  final arithmetic=RegExp(r'^(?:what is\s+|calculate\s+)?(-?\d{1,7})\s*([+*×-])\s*(-?\d{1,7})\s*[?=.]?$').firstMatch(q);
  if(arithmetic!=null){
    final a=int.parse(arithmetic[1]!);final b=int.parse(arithmetic[3]!);
    return (arithmetic[2]=='+'?a+b:arithmetic[2]=='-'?a-b:a*b).toString();
  }
  final compare=RegExp(r'^(?:which is (?:larger|bigger|greater),?\s+)(-?\d{1,7})\s+(?:or|and)\s+(-?\d{1,7})\s*\?$').firstMatch(q)
    ??RegExp(r'^(-?\d{1,7})\s+(-?\d{1,7})\s+who is bigger\s*\??$').firstMatch(q);
  if(compare==null)return null;
  final a=int.parse(compare[1]!);final b=int.parse(compare[2]!);
  return a==b?'$a and $b are equal.':'${a>b?a:b} is larger.';
}

/// Local civil calendar, injectable clock for deterministic cross-platform tests.
String? exactDate(String input,{DateTime? now}){
  final q=input.trim().toLowerCase().replaceFirst(RegExp(r'[?.!]$'),'');
  const times={'what time is it','what is the current time','what is the local time'};
  if(times.contains(q)){
    final clock=now??DateTime.now();
    return '${clock.hour.toString().padLeft(2,'0')}:${clock.minute.toString().padLeft(2,'0')}';
  }
  const offsets={"what is today’s date":0,"what is today's date":0,"what is the date today":0,"what is today's date in iso format":0,"what is tomorrow's date":1,"what was yesterday's date":-1,"today's date":0,"what date is it":0,"what is the current date":0};
  final offset=offsets[q];if(offset==null)return null;
  final clock=now??DateTime.now();
  final d=DateTime(clock.year,clock.month,clock.day+offset,12);
  return '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
}
String? exactTask(String input,{DateTime? now})=>exactMath(input)??exactDate(input,now:now);
