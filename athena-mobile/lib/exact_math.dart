/// Deliberately narrow grammar: no context, data, tools, or arbitrary evaluation.
String? exactMath(String input) {
  final q=input.trim().toLowerCase();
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
