import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/exact_math.dart';
void main(){
  final cases=jsonDecode(File('test/utility_cases.json').readAsStringSync()) as List;
  for(final row in cases){
    test('shared utility: ${row[0]}',()=>expect(exactTask(row[0] as String,now:DateTime(2028,2,29,23)),row[1]));
  }
  test('calendar rollover',()=>expect(exactDate("what is tomorrow's date",now:DateTime(2027,12,31)), '2028-01-01'));
}
