"""Run extracted production browser functions against deterministic history fixtures.
Usage: python3 athena12/test_mac_context.py Athena.v12.5.py
"""
import pathlib, subprocess, sys, unittest

file = pathlib.Path(sys.argv.pop(1) if len(sys.argv)>1 else 'Athena.v12.5.py')
source = file.read_text()
def extract(start,end):
    a=source.index('function '+start+'(')
    return source[a:source.index(end,a)]

class BrowserContext(unittest.TestCase):
    def run_js(self,js):
        result=subprocess.run(['node','-'],input=js,text=True,capture_output=True,timeout=10)
        self.assertEqual(result.returncode,0,result.stderr)
    def test_inference_metrics(self):
        if 'v13.4' not in file.name:
            self.skipTest("Introduced in v13.4")
        self.run_js("""
const assert=require('node:assert/strict');
const active={message:{content:'',info:{}},box:null,started:performance.now()-100};
const checkAnswer=x=>x,formatReply=()=>{},keepBottom=false,scrollEnd=()=>{};
const mergeSegment=(p,x)=>p+x,answerOnly=x=>x;
"""+source[source.index('async function readReply('):source.index('function signatureRequest(')]+"""
(async()=>{
 const event={message:{content:'Verified response'},done:true,done_reason:'stop',load_duration:1000000000,prompt_eval_duration:500000000,eval_duration:2000000000,eval_count:24,prompt_eval_count:8};
 const response={body:new ReadableStream({start(c){c.enqueue(new TextEncoder().encode(JSON.stringify(event)+'\\n'));c.close()}})};
 await readReply(response,active);assert.equal(active.message.info.loadMs,1000);assert.equal(active.message.info.prefillMs,500);assert.equal(active.message.info.decodeMs,2000);assert.equal(active.message.info.generatedTokens,24);assert(active.message.info.firstResponseTextMs>=100);assert.equal(active.message.content,'Verified response');
})().catch(e=>{console.error(e);process.exit(1)});
""")
    def test_knowledge_marks_limit_and_omissions(self):
        self.run_js("""
const assert=require('node:assert/strict');
const active={message:{content:'',info:{}},controller:{},box:null};
const workStatus=()=>{},knowledgeSelection=()=>[],cost=x=>x.length,messageCost=()=>1;
const referenceQuestion=()=> 'Tell me the budget';
const activeProvider='ollama';
const providers={ollama:{stream:async(_chosen,_msgs,_options,job)=>{job.message.content='Sourced paragraph [K1]';return 'length'}}};
const localData=async()=>({sources:[{id:'K1',file:'one',location:'page 1',text:'Budget is 10.'},{id:'K2',file:'two',location:'page 2',text:'x'.repeat(8000)}],warning:'Selected passages.'});
"""+source[source.index('async function knowledgeReply('):source.index('function knowledgeClean(')]+"""
(async()=>{
 await knowledgeReply({name:'local',persona:'Athena'},[{content:'Tell me the budget'},{}],128,4096,active);
 assert.match(active.message.note,/Some retrieved passages did not fit/);
 assert.match(active.message.note,/Reply limit reached/);
 assert.match(active.message.note,/Selected passages/);
 assert.equal(active.message.content,'Sourced paragraph [K1]');
})().catch(e=>{console.error(e);process.exit(1)});
""")
    def test_shared_utility_contract(self):
        if 'v13.4' not in file.name:
            self.skipTest("Introduced in v13.4")
        cases=pathlib.Path('athena-mobile/test/utility_cases.json').read_text()
        self.run_js("const assert=require('node:assert/strict');const cases="+cases+";"+extract('exactDate','async function requestReply')+"""
for(const [q,expected] of cases)assert.equal(exactTask(q,new Date(2028,1,29,23)),expected,q);
assert.equal(exactDate("what is tomorrow's date",new Date(2027,11,31)),'2028-01-01');
""")
    def test_model_index(self):
        if 'v13.4' not in file.name or 'function modelIndex(' not in source:
            self.skipTest("Introduced in indexed runtime")
        self.run_js("const assert=require('node:assert/strict');"+extract('modelIndex','function listModels')+"""
const first={name:'local',size:1},second={name:'same',size:2};
const lookup=modelIndex([first,second,{name:'local',size:3}]);
assert.equal(lookup.get('local'),first);assert.equal(lookup.get('same'),second);assert.equal(lookup.get('missing'),undefined);
""")
    def test_exact_numeric_contract(self):
        self.run_js("const assert=require('node:assert/strict');"+extract('exactMath','async function requestReply')+"""
assert.equal(exactMath('100 + 70'), '170');
assert.equal(exactMath('1 8 who is bigger'), '8 is larger.');
assert.equal(exactMath('Which is larger, -2 or -8?'), '-2 is larger.');
assert.equal(exactMath('Compare that with 8'),null);
assert.equal(exactMath('1+2 and search web'),null);
""")
    def test_completed_turns_with_missing_info(self):
        self.run_js("""
const assert=require('node:assert/strict');
const $=()=>({value:'thread'}),priorNotes=()=>({notes:[],matched:0,other:0}),webIntent=()=>null;
""" + extract('cost','// Use a compact extract')+extract('referenceQuestion','function relevantFiles')+
        extract('recentMessages','function qwenText')+"""
const history=[
{role:'user',content:'Who is Google?'},{role:'assistant',content:'Google was founded in 1998.',info:{}},
{role:'user',content:'Generate a logo'},{role:'assistant',content:'No media has been created.'},
{role:'user',content:'More about Google'},{role:'assistant',content:'a'.repeat(2200)+' ORION-729',info:{}},
{role:'user',content:'Summarise that'},{role:'assistant',content:''}];
const job={item:{temporary:false},message:{}};
const result=recentMessages(history,{name:'test',persona:'policy'},job,512,8192);
assert(result.some(m=>m.content.includes('1998')),'BASELINE_NO_INFO_STOPS_HISTORY');
assert(result.some(m=>m.content.includes('ORION-729')));
assert.equal(job.message.info.turns,3);
""")
    def test_oversize_followup_recovers_visibly(self):
        self.run_js("""
const assert=require('node:assert/strict');
const $=()=>({value:'thread'}),priorNotes=()=>({notes:[],matched:0,other:0}),webIntent=()=>null;
""" + extract('cost','// Use a compact extract')+extract('referenceQuestion','function relevantFiles')+
        extract('recentMessages','function qwenText')+"""
const history=[{role:'user',content:'Explain'},{role:'assistant',content:'a'.repeat(10000)+' ORION-729 '+ 'z'.repeat(10000),info:{}},{role:'user',content:'What is ORION-729?'},{role:'assistant',content:''}];
const job={item:{temporary:false},message:{}};
const result=recentMessages(history,{name:'test',persona:'policy'},job,512,2048);
assert(result.some(m=>m.content.includes('Earlier reply excerpt')));
assert(job.message.info.compressedRecent);
assert(result.some(m=>m.content.includes('ORION-729')));
assert.equal(history[1].content.length,20011);
""")
    def test_source_reference_reuses_real_saved_asset(self):
        self.run_js("""
const assert=require('node:assert/strict');
let fileScope='recent';
const $=id=>({value:id==='fileScope'?fileScope:'thread'});
const normal=s=>s.toLowerCase(),webIntent=()=>null,localOnly=()=>false;
const web={id:'w',name:'Public search.txt',kind:'web',summary:'Two web results',sources:[{title:'Example',url:'https://example.test/one'},{title:'Second',url:'https://example.test/two'}]};
const other={id:'d',name:'unrelated.pdf',kind:'PDF',summary:'PDF'};
const history=[{role:'user',content:'Look up Google',files:[web]},{role:'assistant',content:'Google answer',info:{}},{role:'user',content:'Check unrelated file',files:[other]},{role:'assistant',content:'Other answer',info:{}},{role:'user',content:'Which source said that? Explain the second result.'},{role:'assistant',content:''}];
const localData=async (route,arg)=>{assert.equal(route,'/media');assert.equal(arg.id,'w');assert.equal(arg.action,'context');return {text:'[1] Example\\nhttps://example.test/one\\nFirst excerpt\\n[2] Second\\nhttps://example.test/two\\nORION-729'};};
""" +extract('cost','// Use a compact extract')+extract('referenceQuestion','// Provider boundary.')+"""
(async()=>{
const ref=relevantFiles(history,{temporary:false});
assert.deepEqual(ref.files.map(x=>x.id),['w'],'BASELINE_WRONG_SOURCE_ASSET');
assert.equal(ref.freshWeb,false);
const messages=[{role:'system',content:'policy'},{role:'user',content:'Which source?'}];
const job={reference:ref,message:{info:{}},controller:new AbortController(),fileBudget:10000};
await enrich(messages,history,{},job);
assert(messages.at(-1).content.includes('ORION-729'));
assert(messages.at(-1).content.includes('https://example.test/two'));
assert.equal(job.message.info.web,'saved');
fileScope='now';assert.equal(relevantFiles(history,{temporary:false}),null);
assert.equal(relevantFiles(history,{temporary:true}),null);
})().catch(e=>{console.error(e);process.exitCode=1;});
""")
    def test_scoped_recall_and_manifest(self):
        self.run_js("""
const assert=require('node:assert/strict');
const $=()=>({value:'saved'}),webIntent=()=>null;
const keywords=s=>new Set(s.toLowerCase().match(/[a-z0-9]+/g)||[]),hints=()=>new Set(),overlap=(t,s)=>[...t].filter(x=>keywords(s).has(x)).length,passages=(s)=>s;
const item={id:'active',project:'p',temporary:false};
const mk=(id,project,content)=>({id,project,messages:[{role:'user',content},{role:'assistant',content:'invented 999'}]});
const store=[item,mk('a','p','Project Orion budget is 23750'),mk('b','p','Project Orion budget is 23750'),mk('wrong','q','Project Orion budget is 888'),mk('nebula','p','Project Nebula budget is 777')];
"""+extract('cost','// Use a compact extract')+extract('referenceQuestion','function relevantFiles')+extract('recallTerms','function qwenText')+"""
const history=[{role:'user',content:'Project Orion budget?'},{role:'assistant',content:''}];
const job={item,message:{}};
const result=recentMessages(history,{name:'test',persona:'Keep constraints'},job,512,8192);
const wire=JSON.stringify(result);assert(wire.includes('23750'));assert(!wire.includes('888'));assert(!wire.includes('777'));assert(!wire.includes('999'));
const m=job.message.info.contextManifest;assert.equal(m.included.length,1);assert.deepEqual(m.included[0].refs,['a:0','b:0']);assert(!JSON.stringify(m).includes('23750'));
assert.equal(m.countMethod,'estimated_before_evidence');assert.equal(m.outputReserved,512);
""")
    def test_shared_dna_cases(self):
        import json
        fixture=pathlib.Path('athena-mobile/test/context_dna_cases.json').read_text()
        self.run_js("const assert=require('node:assert/strict');\nconst cases="+fixture+";\n"+extract('recallTerms','function priorNotes')+"""
for(const c of cases){const result=selectSavedRecall(c.query,c.history||[],c.chats,{id:'active'},c.enabled!==false);assert.deepEqual(result.filter(r=>!r.excludedReason).flatMap(r=>r.refs).sort(),c.included.sort(),c.name);assert.deepEqual(result.filter(r=>r.excludedReason).flatMap(r=>r.refs).sort(),c.excluded.sort(),c.name);}
""")
    def test_persist_redacted_manifest_counts(self):
        import importlib.util, tempfile
        spec=importlib.util.spec_from_file_location('athena_dna_test_core',file)
        core=importlib.util.module_from_spec(spec);sys.modules[spec.name]=core;spec.loader.exec_module(core)
        with tempfile.TemporaryDirectory() as root:
            info=dict(model='local',window=8192,turns=1,earlier=0,other=1,files=0,recallSelected=1,recallExcluded=2,recallSuperseded=1,contextManifest={'included':[{'refs':['private:0']}]})
            core.history_api(dict(action='put',id='testchat1',rev=0,title='Example',pos=0,question='Orion?',answer='200',sent=100,info=info),pathlib.Path(root))
            saved=core.history_api(dict(action='load'),pathlib.Path(root))['chats'][0]['messages'][1]['info']
            self.assertEqual((saved['recallSelected'],saved['recallExcluded'],saved['recallSuperseded']),(1,2,1))
            self.assertNotIn('contextManifest',saved)
if __name__=='__main__':unittest.main()
