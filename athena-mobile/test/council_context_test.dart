import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/council_context.dart';
import 'package:athena_mobile/conversation_context.dart';
import 'package:athena_mobile/document_context.dart';

void main(){
  final history=[{'role':'user','content':'English-first roles only'},{'role':'assistant','content':'Understood'}];
  final doc={'name':'job.txt','sections':[{'location':'1','text':'Individual revenue quota required.'}]};
  final ids=<String>[];
  final q=documentPrompt('Should I apply?',doc,evidenceIds:ids);
  test('Council preserves original context and evidence through arbitration',(){
    final base=councilContext(q,history,'No individual quota',[],5200);
    final original=jsonEncode(base.messages);
    final synthesis=councilSynthesis(base,{'Nano':'Apply','Qwen':'Quota conflicts [D1]'},5200)!;
    expect(synthesis.messages.last['content'],startsWith(base.messages.last['content']!));
    expect(synthesis.messages[1],base.messages[1]);
    expect(jsonEncode(synthesis.messages),contains('Individual revenue quota required'));
    expect(jsonEncode(synthesis.messages),contains('No individual quota'));
    expect(jsonEncode(synthesis.messages),contains('English-first roles'));
    expect(jsonEncode(synthesis.messages),contains('Nano'));
    expect(jsonEncode(synthesis.messages),contains('Qwen'));
    expect(jsonEncode(base.messages),original);
    expect(synthesis.estimatedBytes,utf8.encode(jsonEncode(synthesis.messages)).length);
  });
  test('Council fails closed if original question does not fit',(){
    expect(()=>councilContext(List.filled(6000,'x').join(),[], '',[],3000),throwsStateError);
  });
  test('No synthesis when capacity is too small or only one model succeeds',(){
    final base=councilContext(q,history,'',[],3000);
    expect(councilSynthesis(base,{'Nano':'yes'},3000),isNull);
    expect(councilSynthesis(base,{'Nano':'yes','Qwen':'no'},base.estimatedBytes),isNull);
  });
  test('Invented citation IDs rejected',(){
    expect(councilCitationIdsValid('Supported [D1]',ids,'D'),isTrue);
    expect(councilCitationIdsValid('Invented [D99]',ids,'D'),isFalse);
  });
  test('Evidence review uses original full packet, never clips candidate',(){
    final base=councilContext(q,history,'No quota',[],5200);
    final checked=councilVerification(base,'Quota conflicts [D1]',5200)!;
    expect(checked.messages.last['content'],startsWith(base.messages.last['content']!));
    expect(checked.messages.last['content'],contains('Quota conflicts [D1]'));
    expect(councilVerification(base,List.filled(6000,'x').join(),5200),isNull);
    expect(councilReviewPassed('SUPPORTED'),isTrue);
    expect(councilReviewPassed('SUPPORTED but unsupported'),isFalse);
    expect(councilReviewPassed('UNCERTAIN'),isFalse);
  });
  test('Evidence reviewer rejects fabricated quotes and numbers',(){
    final evidence={'D1':'The contract requires 36 months of service.'};
    final verdict=jsonEncode({'verdict':'SUPPORTED','quotes':[{'id':'D1','quote':'36 months of service'}]});
    expect(councilReviewPassed(verdict,evidence:evidence,candidate:'36 months [D1].'),isTrue);
    expect(councilReviewPassed(verdict,evidence:evidence,candidate:'72 months [D1].'),isFalse);
    expect(councilReviewPassed(verdict.replaceAll('36 months','72 months'),evidence:evidence,candidate:'36 months [D1].'),isFalse);
    expect(councilReviewPassed(verdict,evidence:evidence,candidate:'36 months [D99].'),isFalse);
    expect(councilReviewPassed('SUPPORTED',evidence:evidence,candidate:'36 months [D1].'),isFalse);
  });
  test('Shared context retains opted-in recall and excludes unrelated evidence',(){
    final recall=RecallCandidate('No quota roles for Project Orion',['a:1'],10,1,1,1,'a');
    final base=councilContext('Project Orion role?',[], '',[recall],5200);
    expect(jsonEncode(base.messages),contains('No quota roles'));
    expect(base.recallIncluded,isNotEmpty);
  });
}
