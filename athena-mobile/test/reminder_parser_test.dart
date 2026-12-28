import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/reminder_parser.dart';
void main(){
  final now=DateTime(2026,12,27,15);
  test('tomorrow and PM parsed locally',(){
    final r=parseReminder('Remind me tomorrow at 9 AM to apply for jobs',now)!;
    expect(r.when,DateTime(2026,12,28,9));expect(r.title,'apply for jobs');
    expect(parseReminder('remind me to call every day at 4 pm',now)!.daily,true);
  });
  test('relative and invalid past',(){
    expect(parseReminder('remind me in 30 minutes to check Athena',now)!.when,DateTime(2026,12,27,15,30));
    expect(parseReminder('remind me today at 9 AM to call',now),isNull);
    expect(parseReminder('explain how to remind me tomorrow at 9',now),isNull);
  });
}
