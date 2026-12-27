/// Deterministic local input only. Never schedules anything until the user confirms.
class ReminderDraft {
  const ReminderDraft(this.title,this.when,this.daily);
  final String title;
  final DateTime when;
  final bool daily;
}
ReminderDraft? parseReminder(String message,DateTime now) {
  final text=message.trim();
  if(!RegExp(r'^remind me\b',caseSensitive:false).hasMatch(text))return null;
  final relative=RegExp(r'^remind me in (\d{1,4}) (minute|minutes|hour|hours) to (.+)$',caseSensitive:false).firstMatch(text);
  if(relative!=null){
    final n=int.parse(relative[1]!);
    if(n==0||n>1440)return null;
    final when=now.add(relative[2]!.toLowerCase().startsWith('hour')?Duration(hours:n):Duration(minutes:n));
    return ReminderDraft(relative[3]!.trim(),when,false);
  }
  final before=RegExp(r'^remind me (today|tomorrow|every day|daily) at (\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s+to (.+)$',caseSensitive:false).firstMatch(text);
  final after=RegExp(r'^remind me to (.+?) (today|tomorrow|every day|daily) at (\d{1,2})(?::(\d{2}))?\s*(am|pm)?[.!]?$',caseSensitive:false).firstMatch(text);
  if(before==null&&after==null)return null;
  final day=(before!=null?before[1]!:after![2]!).toLowerCase();
  final title=(before!=null?before[5]!:after![1]!).trim();
  var hour=int.parse(before!=null?before[2]!:after![3]!);
  final minute=int.parse((before!=null?before[3]:after![4])??'0');
  final meridiem=(before!=null?before[4]:after![5])?.toLowerCase();
  if(minute>59||hour>23||meridiem!=null&&(hour<1||hour>12)||title.isEmpty||title.length>200)return null;
  if(meridiem!=null)hour=hour%12+(meridiem=='pm'?12:0);
  final daily=day=='every day'||day=='daily';
  var date=DateTime(now.year,now.month,now.day+(day=='tomorrow'?1:0),hour,minute);
  if(daily&&!date.isAfter(now))date=DateTime(now.year,now.month,now.day+1,hour,minute);
  if(!date.isAfter(now))return null;
  return ReminderDraft(title,date,daily);
}
