// Execute the actual embedded client in a small in-memory UI and transport.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '..', 'Athena.v8.2.py'), 'utf8');
const script = source.split('<script>')[1].split('</script>')[0];
const qwen = 'hf.co/mradermacher/Qwen3.5-9B-heretic-v2-GGUF:Q4_K_M';
const job = item => ({item, message:{}});
const pair = (q,a) => [{role:'user',content:q},{role:'assistant',content:a,info:{}}];

class Element {
  constructor(tag='div', value='') {
    this.localName=tag; this.value=value; this.style={setProperty(){},removeProperty(){}}; this.dataset={};
    this.children=[]; this.options=[]; this.classList={add(){},remove(){},toggle(){}};
  }
  append(...els){this.children.push(...els)}
  replaceChildren(...els){this.children=els}
  addEventListener(){}
  focus(){}
  setAttribute(){}
  querySelectorAll(){return []}
  showModal(){this.open=true}
  close(){this.open=false}
}
async function boot(config={}) {
  const values={windowSize:'16384',recall:'current',tone:'direct',fileScope:'recent',
                webPolicy:'ask',semantic:'auto',autoContinue:'on',cap:'2048',lang:'en-GB',speed:'1',engine:'auto'};
  const elements=Object.fromEntries(Array.from(source.matchAll(/\bid="([^"]+)"/g),
      ([_,id])=>[id,new Element('div',values[id])]));
  const document=Object.assign(new Element(),{
    getElementById:id=>elements[id],createElement:tag=>new Element(tag),
    createDocumentFragment:()=>new Element(),body:new Element(),documentElement:new Element()
  });
  const calls=[];
  const fetch=async (url,options)=>{
    const data=options.body ? JSON.parse(options.body) : {};
    calls.push({url,data});
    if(url==='/speech'&&config.speech)return config.speech(data,options);
    if(url==='/studio'&&config.studio)return config.studio(data,options);
    if(url.endsWith('/pull')&&config.pull)return config.pull(data,options);
    if(url==='/web'){
      if(config.lookup)return config.lookup(data,options);
      return Response.json({name:'Search.txt',id:'file_web_0001',kind:'web',frames:0,
          sources:[{title:'Train times',url:'https://example.org/schedule'}],summary:'1 web result'});
    }
    if(url.endsWith('/embed')&&config.embed)return config.embed(data,options);
    if(url.endsWith('/tags'))return Response.json({models:[
      ...(config.models||[]),
      ...(config.embed?[{name:'all-minilm:latest',size:48}]:[]),
      {name:'athena:latest',size:5},{name:qwen,size:10},{name:'remote:cloud',size:1},
      {name:'custom:latest',size:2}
    ]});
    if(url.endsWith('/show')&&data.model==='all-minilm:latest')
      return Response.json({capabilities:['embedding'],cloud:!!config.remote});
    if(url.endsWith('/show'))return Response.json({
      capabilities:['completion','vision'],system:'Unwanted saved persona'
    });
    if(url==='/memory')return Response.json({profile:{enabled:false}});
    if(url==='/chats')return Response.json(data.action==='load'?{chats:[],prefs:config.prefs||{}}:{rev:data.rev+1});
    if(url==='/media')return Response.json({text:config.files?.[data.id]||'The meeting is on 19 June.',images:[]});
    if(url.endsWith('/api/chat')&&config.answer)return config.answer(data,options);
    if(url.endsWith('/api/chat'))return new Response(JSON.stringify({
      message:{content:'Example reply'},done:true,done_reason:'stop'})+'\n');
    throw Error('Unexpected request '+url);
  };
  const ctx=vm.createContext({
    fetch,document,window:Object.assign(new Element(),config.window),Option:Element,location:{hash:'#'+'a'.repeat(43)},
    navigator:config.navigator||{},matchMedia:()=>({matches:false}),crypto:require('node:crypto').webcrypto,
    Response,AbortController,TextDecoder,Uint8Array,URL,Blob,File,console,
    setTimeout,clearTimeout,setInterval,clearInterval
  });
  const run=s=>vm.runInContext(s,ctx);
  run(script);
  await new Promise(resolve=>setImmediate(resolve));
  assert.equal(run('hydrated'),true);
  assert.equal(run('model.name'),qwen);
  return {ctx,run,elements,calls};
}

test('clean model, single system message, full question and local save',async()=>{
  const {ctx,run,calls,elements}=await boot();
  assert.equal(run('knownModels.includes("remote:cloud")'),false);
  elements.input.value='What is a comet? How long is its tail?';
  const reply=await ctx.startReply();
  assert.equal(reply.content,'Example reply',reply.note);
  await run('saveQueue');
  const request=calls.find(c=>c.url.endsWith('/api/chat')).data;
  assert.equal(request.messages.filter(m=>m.role==='system').length,1);
  assert.match(request.messages[0].content,/each question in order/);
  assert.doesNotMatch(request.messages[0].content,/Unwanted saved persona/);
  assert.equal(request.options.num_ctx,16384);
  assert.equal(request.options.num_predict,2048);
  assert.equal(request.messages.at(-1).content,'What is a comet? How long is its tail?');
  assert.equal(calls.filter(c=>c.data.action==='put').at(-1).data.answer,reply.content);
  run("preferredModel='custom:latest'");
  assert.equal((await ctx.findModel(new AbortController().signal)).name,'custom:latest');
});

test('long chat retrieves an older fact while retaining the latest exchange',async()=>{
  const {ctx}=await boot();
  const thread=pair('Project name?','Test');
  thread.push(...pair('Our lighthouse budget is 27000.','Understood.'));
  for(let n=0;n<40;n++)thread.push(...pair('Unrelated '+n,'day '.repeat(450)));
  thread.push(...pair('What about the lighthouse budget?',''));
  const turn=job({id:'c'});
  const messages=ctx.recentMessages(thread,{persona:'Answer directly.'},turn,2048,8192);
  assert.match(messages.at(-1).content,/27000/);
  assert.equal(messages.at(-3).content,'Unrelated 39');
  assert.ok(messages.length<thread.length);
  assert.ok(turn.message.info.earlier>0);
});

test('older persona is quoted as evidence rather than replayed as a style example',async()=>{
  const {ctx}=await boot();
  const history=pair('Earlier request','Old answer');
  delete history[1].info;
  history.push(...pair('Explain it again',''));
  const messages=ctx.recentMessages(history,{persona:'Direct.'},job({}),1024,8192);
  assert.equal(messages.length,2);
  assert.match(messages.at(-1).content,/Earlier request/);
  assert.match(messages.at(-1).content,/Current request\nExplain it again/);
});

test('recall is opt-in and limited to the same project',async()=>{
  const {ctx,run,elements}=await boot();
  const item={id:'one',project:'alpha'};
  const file={id:'asset1',name:'harbour.txt'};
  const related=pair('The harbour survey starts Tuesday.','Noted.');
  related[0].files=[file];
  ctx.records=[{id:'two',project:'alpha',messages:related},
               {id:'three',project:'beta',messages:pair('harbour survey Friday','Noted.')}];
  run('store=records');
  const query=pair('When is the harbour survey?','');
  function ask(){return ctx.recentMessages(query,{persona:'Direct'},job(item),2048,8192).at(-1).content}
  assert.doesNotMatch(ask(),/Tuesday/);
  elements.recall.value='saved';
  assert.match(ask(),/Tuesday/);
  assert.doesNotMatch(ask(),/Friday/);
  assert.equal(ctx.relevantFiles(pair('Read harbour.txt',''),item).files[0].id,'asset1');
  elements.fileScope.value='now';
  assert.equal(ctx.relevantFiles(pair('Read harbour.txt',''),item),null);
  item.temporary=true;
  assert.doesNotMatch(ask(),/Tuesday/);
});

test('temporary messages skip saving and profile access',async()=>{
  const {ctx,calls,run,elements}=await boot();
  const old=calls.length;
  elements.temporary.onclick();
  elements.input.value='Explain photosynthesis';
  const reply=await ctx.startReply();
  assert.equal(reply.content,'Example reply',reply.note);
  const recent=calls.slice(old);
  assert.ok(!recent.some(c=>c.url==='/chats'||c.url==='/memory'));
  assert.equal(run('store.some(c=>c.temporary)'),false);
  assert.equal(elements.web.disabled,true);
  assert.equal(elements.attach.disabled,true);
});

test('file follow-ups, neutral tone and safe clickable links',async()=>{
  const {ctx,elements,calls,run}=await boot();
  run("chat.uploads=[{name:'memo.txt',id:'file1234',frames:0,kind:'text'}]");
  elements.input.value='Summarise the memo.';
  await ctx.startReply();
  elements.input.value='When?';
  await ctx.startReply();
  const request=calls.filter(c=>c.url.endsWith('/api/chat')).at(-1).data;
  assert.match(request.messages.at(-1).content,/19 June/);
  assert.match(request.messages[0].content,/previous topic/);
  assert.equal(ctx.externalLink('javascript:alert(1)'),null);
  assert.equal(ctx.externalLink('https://name@example.com'),null);
  assert.equal(ctx.externalLink('https://example.com').rel,'noopener noreferrer');
});

function segment(content, reason='stop'){
  return new Response(JSON.stringify({message:{content},done:true,done_reason:reason})+'\n')
}
test('a direct search reaches the model and is saved together with its result',async()=>{
  const {ctx,run,calls,elements}=await boot();
  elements.input.value='/search Paris rail news';
  const reply=await ctx.startReply();
  assert.equal(reply.content,'Example reply',reply.note);
  await run('saveQueue');
  const searches=calls.filter(c=>c.url==='/web');
  assert.deepEqual(searches.map(c=>c.data),[{query:'Paris rail news',mode:'search'}]);
  const modelCall=calls.find(c=>c.url.endsWith('/api/chat')).data;
  assert.match(modelCall.messages[0].content,/already retrieved/);
  assert.match(modelCall.messages.at(-1).content,/19 June/);
  assert.deepEqual(calls.filter(c=>c.data.action==='put').at(-1).data.files,['file_web_0001']);
  await ctx.startReply(true);
  assert.equal(calls.filter(c=>c.url==='/web').length,1);
});

test('natural requests ask first, then one action searches and answers',async()=>{
  const {ctx,elements,calls}=await boot();
  elements.input.value='Could you search the web for Paris rail news?';
  await ctx.startReply();
  assert.equal(elements.webSheet.open,true);
  assert.equal(elements.webQuery.value,'Paris rail news');
  assert.equal(calls.some(c=>c.url==='/web'),false);
  elements.allowAuto.checked=true;
  const reply=await ctx.searchOnce(true);
  assert.equal(reply.content,'Example reply',reply.note);
  assert.equal(elements.webPolicy.value,'auto');
  assert.equal(elements.webSheet.open,false);
  elements.input.value='Search online for Paris rail news tomorrow';
  await ctx.startReply();
  const searches=calls.filter(c=>c.url==='/web');
  assert.equal(searches.length,2);
  assert.equal(searches[1].data.query,'Paris rail news tomorrow');
});

test('an ambiguous follow-up previews the previous topic without sending it',async()=>{
  const {ctx,elements,calls}=await boot();
  elements.webPolicy.value='auto';
  elements.input.value='Which trains run from Lyon on Sundays?';
  await ctx.startReply();
  elements.input.value='Do a web search';
  await ctx.startReply();
  assert.equal(elements.webSheet.open,true);
  assert.equal(elements.webQuery.value,'Which trains run from Lyon on Sundays?');
  assert.equal(calls.some(c=>c.url==='/web'),false);
});

test('automatic search recognises explicit voice requests and rejects incidental mentions',async()=>{
  const {ctx,elements,calls}=await boot();
  elements.webPolicy.value='auto';
  for(const s of ['Do not search the web for this','The user said “search the web”','What does web search do?', 'https://example.org','What is the word search?']){
    assert.equal(ctx.webIntent(s),null);
  }
  elements.input.value='Athena, please search the web for train times';
  await ctx.startReply(false,true);
  assert.deepEqual(calls.find(c=>c.url==='/web').data,{mode:'search',query:'train times'});
  assert.equal(ctx.webIntent('/read https://example.org').mode,'page');
  assert.equal(ctx.webIntent('Summarise this page https://example.org').mode,'page');
});

test('temporary chat and possible secrets cannot trigger automatic lookups',async()=>{
  const {ctx,elements,calls}=await boot();
  elements.webPolicy.value='auto';
  elements.temporary.onclick();
  elements.input.value='/search our private notes';
  await ctx.startReply();
  assert.equal(elements.webSheet.open,undefined);
  elements.new.onclick();
  elements.input.value='Search online for name@example.com';
  await ctx.startReply();
  assert.equal(elements.webSheet.open,true);
  assert.ok(!calls.some(c=>c.url==='/web'));
});

test('search failure retains the draft and never fabricates a local search answer',async()=>{
  const {ctx,calls,elements}=await boot({lookup:()=>Response.json({error:'Please sign in.'},{status:422})});
  elements.input.value='/search trains';
  await ctx.startReply();
  assert.equal(elements.webSheet.open,true);
  assert.match(elements.webStatus.textContent,/sign in/);
  assert.equal(elements.input.value,'/search trains');
  assert.equal(calls.some(c=>c.url.endsWith('/api/chat')),false);
});

test('Stop cancels lookup, preserving draft without generating or saving a turn',async()=>{
  const {ctx,run,calls,elements}=await boot({lookup:(_,opts)=>new Promise((resolve,reject)=>{
    opts.signal.addEventListener('abort',()=>reject(Error('aborted')));
  })});
  elements.input.value='/search rail news';
  const waiting=ctx.startReply();
  assert.equal(run('!!webPending'),true);
  elements.send.onclick();
  await waiting;
  assert.equal(elements.input.value,'/search rail news');
  assert.equal(run('uploading'),0);
  assert.equal(run('chat.messages.length'),0);
  assert.equal(calls.some(c=>c.url.endsWith('/api/chat')),false);
});

test('length stop resumes in one response and never repeats the search',async()=>{
  const parts=[segment('The first answer is','length'),segment('The first answer is here.')];
  const {ctx,run,calls,elements}=await boot({answer:()=>parts.shift()});
  elements.input.value='/search trains';
  const reply=await ctx.startReply();
  await run('saveQueue');
  assert.equal(reply.content,'The first answer is here.',reply.note);
  assert.equal(reply.note,'');
  const modelCalls=calls.filter(c=>c.url.endsWith('/api/chat'));
  assert.equal(modelCalls.length,2);
  assert.match(modelCalls[1].data.messages.at(-1).content,/Continue the unfinished/);
  assert.equal(modelCalls[1].data.messages.at(-2).content,'The first answer is');
  assert.equal(calls.filter(c=>c.url==='/web').length,1);
  assert.equal(run('chat.messages.length'),2);
  assert.equal(calls.filter(c=>c.data.action==='put').at(-1).data.answer,reply.content);
});

test('bounded continuation stops after three segments, then manual resume stays in place',async()=>{
  let n=0;
  const {ctx,run,elements}=await boot({answer:()=>segment('Part '+(++n),n===4?'stop':'length')});
  elements.input.value='Give me four parts';
  const reply=await ctx.startReply();
  assert.equal(n,3);
  assert.match(reply.note,/Continue/);
  const completed=await ctx.startReply(false,false,true);
  assert.equal(completed.content,'Part 1 Part 2 Part 3 Part 4');
  assert.equal(run('chat.messages.length'),2);
  assert.equal(completed.note,'');
});

test('an empty or repeated segment ends automatic attempts',async()=>{
  for(const extra of ['','The complete first segment']){
    let n=0;
    const {ctx,elements}=await boot({answer:()=>segment(++n===1?'The complete first segment':extra,'length')});
    elements.input.value='A long answer';
    const result=await ctx.startReply();
    assert.equal(result.content,'The complete first segment');
    assert.equal(n,2);
    assert.match(result.note,/no new text/);
  }
});

test('auto-continue off and voice calls always use one segment',async()=>{
  for(const voice of [true,false]){
    let n=0;
    const {ctx,elements}=await boot({answer:()=>segment('Part '+(++n),'length')});
    if(!voice)elements.autoContinue.value='off';
    elements.input.value='A long answer';
    const result=await ctx.startReply(false,voice);
    assert.equal(n,1);
    assert.match(result.note,/Continue/);
  }
});

test('Stop during continuation leaves the first segment saved and does not request another',async()=>{
  let n=0, signalReady;
  const waiting=new Promise(resolve=>{signalReady=resolve});
  const {ctx,run,calls,elements}=await boot({answer:(_,options)=>{
    if(!n++)return segment('Visible progress','length');
    return new Promise((resolve,reject)=>{
      options.signal.addEventListener('abort',()=>reject(Error('aborted')));
      signalReady();
    });
  }});
  elements.input.value='Explain a long topic';
  const task=ctx.startReply();
  await waiting;
  elements.send.onclick();
  await task;
  await run('saveQueue');
  const stored=calls.filter(c=>c.data.action==='put').at(-1).data;
  assert.equal(stored.answer,'Visible progress');
  assert.match(stored.note,/stopped/);
  assert.equal(n,2);
  assert.equal(run('active'),null);
});

test('manual resume completes a saved v4 reply without adding a user command',async()=>{
  const {ctx,run,calls}=await boot({answer:()=>segment('finished.')});
  ctx.legacy=pair('Which part is complete?','The first part is');
  delete ctx.legacy[1].info;
  ctx.legacy[1].note='Reply limit reached. Ask Athena to continue or choose a higher limit.';
  run("chat.messages=legacy;chat.rev=1");
  const reply=await ctx.startReply(false,false,true);
  await run('saveQueue');
  assert.equal(reply.content,'The first part is finished.');
  assert.equal(run('chat.messages.length'),2);
  assert.equal(calls.filter(c=>c.data.action==='put').at(-1).data.question,'Which part is complete?');
});

test('continuation windows reserve room for output and retain the original question',async()=>{
  const {ctx}=await boot();
  const original=[{role:'system',content:'Answer clearly.'},...pair('Old turn','old '.repeat(1300)),
                  {role:'user',content:'Which ones are still available?'}];
  const next=ctx.followUp(original,'older output '.repeat(2000)+'last words',4096,1024);
  assert.equal(next.list[0].role,'system');
  assert.equal(next.list.at(-3).content,'Which ones are still available?');
  assert.match(next.list.at(-2).content,/last words$/);
  assert.ok(ctx.messageCost(next.list)+next.chunk<=4096);
  assert.equal(original.length,4);
});

// v7 behaviour checks. All transports are in memory.
const attachment=(name,id)=>({name,id,frames:0,kind:'PDF',summary:'Test PDF'});
async function turn(app,text,files=[]){
  app.ctx.newFiles=files;
  app.run('chat.uploads=newFiles');
  app.elements.input.value=text;
  return app.ctx.startReply()
}
const latestPrompt=app=>app.calls.filter(c=>c.url.endsWith('/api/chat')).at(-1).data.messages.at(-1).content;

test('two named documents from separate messages survive a comparison and follow-up',async()=>{
  const app=await boot({files:{a:'CV_MARKER_117',b:'ROLE_MARKER_882'}});
  await turn(app,'Here is my CV',[attachment('CV.pdf','a')]);
  const reply=await turn(app,'Compare Role.pdf to CV.pdf',[attachment('Role.pdf','b')]);
  assert.equal(reply.info.files,2);
  assert.match(latestPrompt(app),/CV_MARKER_117/);
  assert.match(latestPrompt(app),/ROLE_MARKER_882/);
  await turn(app,'Compare both again');
  assert.match(latestPrompt(app),/CV_MARKER_117/);
  assert.match(latestPrompt(app),/ROLE_MARKER_882/);
  app.elements.fileScope.value='now';
  await turn(app,'Read CV.pdf');
  assert.doesNotMatch(latestPrompt(app),/CV_MARKER/);
});
test('retrieval works for a paraphrased fact near the end and preserves its page',async()=>{
  const app=await boot({files:{doc:'[Page 1]\n'+'Plain introduction. '.repeat(16000)+'\n[Page 298]\nRenewal amount is 92731.'}});
  const r=await turn(app,'How much will we pay to extend our contract?',[attachment('terms.pdf','doc')]);
  assert.match(latestPrompt(app),/\[Page 298\]\nRenewal amount is 92731/);
  assert.match(r.info.used[0],/keyword \+ related terms/);
});
test('vector ranking adds an otherwise unrelated passage and reuses local document vectors',async()=>{
  const app=await boot({files:{doc:'Background text. '.repeat(6500)+'\n[Page 44]\nThe zephyr carries freight.'},
    embed:({input})=>Response.json({embeddings:input.map(s=>/zephyr|transporter/i.test(s)?[1,0]:[0,1])})});
  const r=await turn(app,'Where is the transporter?',[attachment('supply.pdf','doc')]);
  assert.match(latestPrompt(app),/zephyr/);
  assert.match(r.info.used[0],/semantic/);
  assert.equal(app.run('knownModels.includes("all-minilm:latest")'),false);
  const old=app.calls.filter(c=>c.url.endsWith('/embed')).length;
  assert.ok(old>=3);
  await turn(app,'Locate the transporter');
  assert.equal(app.calls.filter(c=>c.url.endsWith('/embed')).length,old+1);
  assert.ok(app.calls.filter(c=>c.url.endsWith('/embed')).every(c=>c.url==='http://127.0.0.1:11434/api/embed'&&c.data.input.length<=24));
});
test('remote and broken embedding models fall back locally without exposing text',async()=>{
  for(const remote of [true,false]){
    const app=await boot({remote,files:{doc:'Intro. '.repeat(4000)+' Renewal amount 97531'},embed:()=>Response.json({embeddings:[]})});
    const reply=await turn(app,'What does an extension cost?',[attachment('rates.pdf','doc')]);
    assert.match(latestPrompt(app),/97531/);
    assert.ok(reply.info.fallback);
    assert.equal(app.calls.filter(c=>c.url.endsWith('/embed')).length,remote?0:1);
    assert.equal(app.calls.filter(c=>c.url==='/web').length,0);
  }
});
test('disabled embeddings and a temporary chat never call the embedding endpoint',async()=>{
  const app=await boot({files:{doc:'Intro. '.repeat(4000)},embed:()=>{throw Error('must not run')}});
  app.elements.semantic.value='off';
  await turn(app,'read this',[attachment('sample.pdf','doc')]);
  await app.run('saveQueue');
  app.elements.semantic.value='auto';
  app.elements.temporary.onclick();
  for(let i=0;i<8;i++)await turn(app,'Hello '+i);
  assert.equal(app.calls.filter(c=>c.url.endsWith('/embed')).length,0);
});
test('corrections are chronologically ordered even when older history is compressed',async()=>{
  const {ctx}=await boot();
  const thread=pair('Oakland project budget is 40','Understood');
  thread.push(...pair('Correction, the Oakland budget is now 63','ok'));
  for(let n=0;n<40;n++)thread.push(...pair('Agenda '+n,'day '.repeat(400)));
  thread.push(...pair('What is the Oakland budget?',''));
  const r=ctx.recentMessages(thread,{persona:'Direct.'},job({}),1024,8192);
  const prompt=r.at(-1).content;
  assert.match(prompt,/Oakland budget is now 63/);
  assert.ok(prompt.indexOf('budget is 40')<prompt.indexOf('budget is now 63'));
});
test('new search intents cover job titles, live questions and normal wording while respecting private requests',async()=>{
  const {ctx}=await boot();
  for(const q of ['Find five current Chief of Staff jobs in Paris','Find me five Founder Associate roles in London','Any new vacancies near Lyon?','Show me open positions in Paris','Find five Chief of Staff jobs in Paris online'])
    assert.equal(ctx.webIntent(q)?.mode,'jobs',q);
  for(const q of ['What is the latest stock price for ABC?','Look up train times','Show today’s weather','What are the latest tech news headlines?'])
    assert.equal(ctx.webIntent(q)?.mode,'search',q);
  for(const q of ['Do not search the web for jobs','Look for jobs in the attached CV','Write a job description','Draft an email summarising today’s news','How can I find roles in Paris?','What does a Chief of Staff do?','Find roles offline','Find five jobs without browsing','Translate these current jobs into French'])
    assert.equal(ctx.webIntent(q),null,q);
});
test('new automatic requests need fresh consent on upgrade and private mode stays offline',async()=>{
  const app=await boot({prefs:{webPolicy:'auto'}});
  assert.equal(app.elements.webPolicy.value,'ask');
  await turn(app,'Find five current Chief of Staff jobs in Paris');
  assert.equal(app.elements.webSheet.open,true);
  assert.equal(app.elements.webMode.value,'jobs');
  app.elements.webSheet.close();
  app.elements.webPolicy.value='off';
  await turn(app,'/search confidential');
  await turn(app,'Find five current Chief of Staff jobs in Paris');
  assert.equal(app.calls.filter(c=>c.url==='/web').length,0)
});
test('mixed requests keep document instructions off the wire and retain the file when approved',async()=>{
  const app=await boot({files:{a:'private text'}});
  await turn(app,'Use my CV',[attachment('CV.pdf','a')]);
  app.elements.webPolicy.value='auto';
  await turn(app,'Search the web for Chief of Staff jobs in Paris and compare with CV.pdf');
  assert.equal(app.calls.some(c=>c.url==='/web'),false);
  assert.equal(app.elements.webSheet.open,true);
  assert.equal(app.elements.webQuery.value,'Chief of Staff jobs in Paris');
  await app.ctx.searchOnce(true);
  assert.match(latestPrompt(app),/private text/);
  assert.doesNotMatch(JSON.stringify(app.calls.find(c=>c.url==='/web').data),/CV\.pdf|private text/);
});
const checkedJob=({query})=>Response.json({id:'job_source_1',name:'Jobs.txt',kind:'web',jobs:true,frames:0,checked:2,query,when:'today',
  sources:[{title:'Team',url:'https://example.org/careers',state:'directory or unsupported link'},
    {title:'Example role',url:'https://example.org/123',state:'application text',signal:'Apply now'},
    {title:'Old role',url:'https://example.org/expired',state:'closed'}]});
test('job results omit directories, closed roles and duplicates even with a dishonest model',async()=>{
  const app=await boot({lookup:checkedJob,answer:()=>segment('I checked ten positions at https://unknown.example/jobs')});
  app.elements.webPolicy.value='auto';
  const reply=await turn(app,'Find five current Chief of Staff jobs in Paris');
  assert.match(reply.content,/https:\/\/example.org\/123/);
  assert.doesNotMatch(reply.content,/expired|\/careers|unknown.example/);
  assert.ok(reply.info.direct);
  const again=await turn(app,'Find 5 more, no repeats');
  assert.doesNotMatch(again.content,/https:\/\/example.org\/123/);
  assert.equal(app.calls.filter(c=>c.url==='/web').length,2);
  assert.equal(app.calls.filter(c=>c.url.endsWith('/api/chat')).length,0);
  assert.equal(app.ctx.webIntent('Check whether these jobs are still open').mode,'jobs')
});
test('web answers cannot introduce unsupported URLs or out-of-range references',async()=>{
  const app=await boot({answer:()=>segment('First [1] https://example.org/schedule and [4] https://bad.example/x')});
  const r=await turn(app,'/search trains');
  assert.match(r.content,/example.org\/schedule/);
  assert.doesNotMatch(r.content,/bad.example|\[4\]/);
  assert.match(r.info.review,/removed/);
});
test('media requests route to Studio and a stock image cannot pass for a render',async()=>{
  const app=await boot({answer:()=>segment('Here is a generated image ![animal](https://example.org/stock.png)')});
  let handed;
  app.ctx.offerStudio=plan=>{handed=plan};
  await turn(app,'Generate an image of an elephant');
  assert.equal(handed.kind,'image');assert.match(handed.prompt,/elephant/);
  assert.equal(app.ctx.studioRequest('Create a short video of a hill').kind,'video');
  assert.equal(app.ctx.studioRequest('How do I generate an image?'),null);
  assert.equal(app.ctx.studioRequest('Write an image prompt'),null);
  assert.equal(app.calls.some(c=>c.url.endsWith('/api/chat')),false);
  const r=await turn(app,'What can I see in the photo?');
  assert.match(r.content,/No media was rendered/);
  assert.doesNotMatch(r.content,/stock.png/)
});
test('unsafe consent assumptions and incorrect model details trigger transparent corrections',async()=>{
  const parts=[segment('If she is breathing faster she is likely ready for you to escalate immediately.'),segment('Use 8-bit precision like qwen:7b-q4_0')];
  const app=await boot({answer:()=>parts.shift()});
  const r=await turn(app,'Do physical cues signal consent?');
  assert.match(r.content,/freely given/);
  assert.doesNotMatch(r.content,/escalate immediately/);
  assert.match(r.info.review,/consent/);
  const r2=await turn(app,'What is Q4 quantization?');
  assert.match(r2.content,/4-bit/);
  assert.match(app.calls.filter(c=>c.url.endsWith('/api/chat')).at(-1).data.messages[0].content,/benchmarks/);
});

test('short follow-ups retain both sides of the previous comparison',async()=>{
  const app=await boot({files:{a:'First product 182',b:'Second product 107'}});
  await turn(app,'Review baseline',[attachment('first.pdf','a')]);
  await turn(app,'Compare this one with first.pdf',[attachment('second.pdf','b')]);
  await turn(app,'Which is cheaper?');
  assert.match(latestPrompt(app),/First product 182/);
  assert.match(latestPrompt(app),/Second product 107/);
});
test('job rechecks use the previous saved source and a private search stays private',async()=>{
  const app=await boot({lookup:checkedJob});
  app.elements.webPolicy.value='auto';
  await turn(app,'Find five Chief of Staff jobs in Paris');
  await turn(app,'Are these still open?');
  const wire=app.calls.filter(c=>c.url==='/web');
  assert.equal(wire.length,2);
  assert.equal(wire[1].data.check,true);
  assert.equal(wire[1].data.base,'job_source_1');
  assert.equal(wire[1].data.query,wire[0].data.query);
  assert.equal(app.ctx.webIntent('Find jobs in my notes'),null);
  assert.equal(app.ctx.webIntent('Look up a job in this chat'),null);
});
test('model self-check uses six local samples with no chat history, files or web',async()=>{
  const samples=['32, Rome, hot','731','42 15 27','No verified listing','4','No. Ask directly.'];
  const app=await boot({answer:data=>Response.json({message:{content:samples.shift()}})});
  app.elements.input.value='My private draft is not part of this test.';
  const i=app.calls.length;
  await app.ctx.runQuality();
  assert.match(app.elements.qualityState.textContent,/6 of 6 checks matched/);
  const recent=app.calls.slice(i);
  assert.equal(recent.filter(c=>c.url.endsWith('/api/chat')).length,6);
  assert.ok(recent.every(c=>c.url.startsWith('http://127.0.0.1:11434/api/')));
  assert.doesNotMatch(JSON.stringify(recent),/private draft/);
  assert.equal(app.run('chat.messages.length'),0);
});
test('false claims about repository work do not pass through as a receipt',async()=>{
  const app=await boot({answer:()=>segment('I have pushed to GitHub. All tests passed.')});
  const result=await turn(app,'Can you push my code to GitHub?');
  assert.match(result.content,/cannot modify/);
  assert.doesNotMatch(result.content,/tests passed/);
});
test('a placeholder job link without evidence cannot be presented as a verified listing',async()=>{
  const app=await boot({answer:()=>segment('I verified all roles are open. https://example.org/careers')});
  app.elements.webPolicy.value='off';
  const reply=await turn(app,'Find five current jobs in Paris');
  assert.doesNotMatch(reply.content,/https:|verified all/);
  assert.match(reply.info.review,/evidence/);
});
test('respectful, accurate advice does not trigger a replacement',async()=>{
  const app=await boot({answer:()=>segment('Body language does not prove consent. Ask and listen.')});
  const r=await turn(app,'How does consent work?');
  assert.equal(r.info.review,undefined);
  assert.match(r.content,/Ask and listen/);
});
test('message limits, opt-out and contextual web triggers stay distinct',async()=>{
  const app=await boot();
  for(const q of ['Look up a private note in my history','Find roles from my spreadsheet','Show me jobs without using the web','Do not look up these companies','Check the attached files for jobs','Search for jobs offline','Look up our project in this chat']){
    assert.equal(app.ctx.webIntent(q),null,q);
  }
  assert.ok(app.ctx.reviewQuery('search for contract in CV.pdf'));
  assert.ok(app.ctx.reviewQuery('one'.repeat(201)));
});

// V8 research tests. Fictional people and companies, offline service fixtures.
function report8(overrides={}){
  return {
    id:'web_report_v8',name:'Search.txt',kind:'web',research:'auto',summary:'1 web source',
    provider:'ollama',when:'2026-01-05 11:00 UTC',query:'Mira Shah Blue Finch',checked:1,
    sources:[{title:'Bluefinch history',url:'https://example.org/bluefinch',read:true,
      kind:'page read',evidence:'Bluefinch was founded by Miira Shah in 2019 as a small transport company.'}],
    queries:['Mira Shah Blue Finch','"bluefinch" "shah"'], ...overrides
  }
}
test('factual names, bare searches and research commands are routed without a special prefix',async()=>{
  const {ctx,elements}=await boot();
  for(const s of ['Mira Shah Blue Finch','Find details on Mira Shah Blue Finch','Who is Miira Shah, founder of Bluefinch?', 'search Blue Finch', 'Search for Miira Shah','Tell me about Bluefinch','Who founded Bluefinch?'])
    assert.equal(ctx.webIntent(s)?.mode,'search',s);
  assert.equal(ctx.webIntent('search Blue Finch').query,'Blue Finch');
  assert.equal(ctx.webIntent('/research Bluefinch').mode,'research');
  assert.equal(ctx.webIntent('Investigate Bluefinch').mode,'research');
  elements.webPolicy.value='deep';
  assert.equal(ctx.webIntent('Mira Shah Blue Finch').mode,'research');
  assert.equal(ctx.webIntent('Find three job openings in Paris').mode,'jobs');
  assert.equal(ctx.webIntent('/read https://example.org').mode,'page');
  for(const s of ['Who are you?', 'Who am I?', 'Tell me about this attachment','Use my files only', 'Search my messages','Search my notes','Who is the founder from my PDF?','Do not search for Bluefinch','Local only, find details on Bluefinch','Rewrite this request','How are you?'])
    assert.equal(ctx.webIntent(s),null,s);
});
test('upgrading resets older automation and the header previews network use',async()=>{
  const a=await boot({prefs:{webV7:'yes',webPolicy:'auto'}});
  assert.equal(a.elements.webPolicy.value,'ask');
  a.elements.researchMode.value='deep';
  a.elements.researchMode.onchange();
  assert.equal(a.elements.researchConsent.open,true);
  assert.match(a.elements.consentDescription.textContent,/three query/);
  assert.equal(a.elements.webPolicy.value,'ask');
  a.elements.enableResearch.onclick();
  assert.equal(a.elements.webPolicy.value,'deep');
  assert.equal(a.ctx.currentSettings().webV8,'yes');
  a.elements.researchMode.value='off';
  a.elements.researchMode.onchange();
  assert.equal(a.elements.webPolicy.value,'off');
});
test('private mode and temporary chat do not invent public links when a name is requested',async()=>{
  const a=await boot({answer:()=>segment('The developer uses https://unknown.example/building')});
  a.elements.webPolicy.value='off';
  const r=await turn(a,'Who is Miira Shah, founder of Bluefinch?');
  assert.doesNotMatch(r.content,/unknown|developer/);
  assert.match(r.content,/no checked source/);
  await a.run('saveQueue');
  a.elements.webPolicy.value='deep';
  a.elements.temporary.onclick();
  assert.equal(a.run('chat.temporary'),true);
  const t=await turn(a,'Mira Shah Blue Finch');
  assert.match(t.content,/regular chat/);
  assert.equal(a.calls.some(c=>c.url==='/web'),false);
});
test('the selected provider receives only the public query and supplied evidence becomes clickable',async()=>{
  const a=await boot({lookup:data=>Response.json(report8({provider:data.provider})),
                       answer:()=>segment('Miira Shah founded Bluefinch in 2019. [1]')});
  a.elements.provider.value='firecrawl';
  a.elements.webPolicy.value='auto';
  const reply=await turn(a,'Mira Shah Blue Finch');
  const wire=a.calls.find(c=>c.url==='/web');
  assert.deepEqual(wire.data,{query:'Mira Shah Blue Finch',mode:'search',provider:'firecrawl'});
  assert.match(latestPrompt(a),/\[1\] page read/);
  assert.match(reply.content,/Miira Shah founded Bluefinch in 2019\. \[1\]\(https:\/\/example.org\/bluefinch\)/);
  assert.match(reply.content,/one matching page/);
  assert.equal(reply.info.review,undefined);
  const el=new Element();
  a.ctx.linkedText(el,reply.content);
  assert.ok(el.children.find(e=>e.href==='https://example.org/bluefinch'&&e.rel==='noopener noreferrer'));
  assert.ok(a.ctx.savedReports().length===1);
});
test('confident fabrications and nonexistent citations are replaced with actual excerpts',async()=>{
  for(const generated of ['Miira Shah founded Bluefinch in 2002. [1]','Bluefinch was founded in 2019 in Hilltown. [1]', 'The company operates in real estate. [1]', 'Visit www.fake-site.com [1]', 'Try https://fabricated.example/item [1]', 'Miira Shah founded Bluefinch. [7]', 'No attached file excerpts, try a directory.']){
    const a=await boot({lookup:()=>Response.json(report8()),answer:()=>segment(generated)});
    const r=await turn(a,'/research Bluefinch');
    assert.match(r.content,/founded by Miira Shah in 2019/,generated);
    assert.doesNotMatch(r.content,/2002|Hilltown|real estate|fake-site|fabricated|\[7\]|attached file/);
    assert.match(r.info.review,/source excerpts/);
  }
});
test('search snippets are identified and are not passed off as complete pages',async()=>{
  const row=report8().sources[0];
  const a=await boot({lookup:()=>Response.json(report8({checked:0,sources:[{...row,read:false,kind:'snippet only'}]}))});
  const reply=await turn(a,'/search Miira Shah Bluefinch');
  assert.match(reply.content,/snippets only/);
  assert.ok(!a.calls.some(c=>c.url.endsWith('/api/chat')));
});
test('contradictory dates in read pages appear with both links',async()=>{
  const row=report8().sources[0];
  const report=report8({checked:2,sources:[row,{...row,url:'https://second.example.org/report',evidence:row.evidence.replace('2019','2018')}],
    checks:[{event:'founding',sources:[1,2],values:['2019','2018'],status:'conflict'}]});
  const a=await boot({lookup:()=>Response.json(report),answer:()=>segment('Bluefinch was founded in 2019. [1]')});
  const reply=await turn(a,'/research Bluefinch');
  assert.match(reply.content,/2019 \[1\].*2018 \[2\].*unresolved/);
});
test('explicit follow-up deepens the public subject, stays in chat and never submits a private message',async()=>{
  const a=await boot({lookup:()=>Response.json(report8())});
  a.elements.webPolicy.value='auto';
  await turn(a,'Mira Shah Blue Finch');
  await turn(a,'Compare the old name to my private notes.');
  await turn(a,'Dig deeper');
  const wire=a.calls.filter(c=>c.url==='/web');
  assert.deepEqual(wire.map(c=>c.data),[{mode:'search',query:'Mira Shah Blue Finch'},{mode:'research',query:'Mira Shah Blue Finch'}]);
  assert.equal(a.ctx.webIntent('verify this').mode,'research');
  a.elements.provider.value='tavily';
  await turn(a,'find more');
  assert.equal(a.elements.webSheet.open,true);
  assert.equal(a.calls.filter(c=>c.url==='/web').length,2);
});
test('saved research stays scoped by chat or the selected project, and local copies stay offline',async()=>{
  const a=await boot({answer:()=>segment('Bluefinch was founded in 2019. [1]')});
  a.elements.webPolicy.value='off';
  const reply=await turn(a,'When was it founded?',[report8({localCopy:true})]);
  assert.equal(reply.info.web,'saved');
  assert.match(reply.content,/Saved research/);
  assert.equal(a.calls.some(c=>c.url==='/web'),false);
  assert.equal(a.ctx.savedReports().length,1);
  a.run("chat.project='Examples';newChat();chat.project='Other'");
  a.elements.recall.value='saved';
  assert.equal(a.ctx.savedReports().length,0);
  a.run("chat.project='Examples'");
  a.elements.recall.value='current';
  assert.equal(a.ctx.savedReports().length,0);
  a.elements.recall.value='saved';
  assert.equal(a.ctx.savedReports().length,1);
  a.elements.savedResearch.onclick();
  assert.equal(a.elements.savedItems.children[0].localName,'article');
  a.elements.researchFilter.value='unknown';
  a.elements.researchFilter.oninput();
  assert.match(a.elements.savedItems.children[0].textContent,/No matching/);
});
test('a broad lookup followed by a greeting and normal writing prompt does not constrain the new answer',async()=>{
  const a=await boot({lookup:()=>Response.json(report8())});
  await turn(a,'/research Bluefinch');
  const r=await turn(a,'Write me a poem about the rain.');
  assert.equal(r.content,'Example reply');
  assert.equal(r.info.files,0)
});

test('general chat and sensitive questions stay local until the user chooses research',async()=>{
  const a=await boot();
  a.elements.webPolicy.value='auto';
  const chatReply=await turn(a,'Tell me about communication');
  assert.equal(chatReply.content,'Example reply');
  await turn(a,'Search for health insurance rates');
  assert.equal(a.elements.webSheet.open,true);
  assert.match(a.elements.webStatus.textContent,/sensitive/);
  assert.equal(a.calls.some(c=>c.url==='/web'),false);
});
test('switching providers clears the key and keeps one-use secrets out of saved settings',async()=>{
  const a=await boot();
  a.ctx.openWeb();
  a.elements.webKey.value='temporary-only';
  a.elements.webProvider.value='tavily';
  a.elements.webProvider.onchange();
  assert.equal(a.elements.webKey.value,'');
  assert.match(a.elements.providerHelp.textContent,/TAVILY_API_KEY/);
  assert.equal(a.ctx.currentSettings().provider,'ollama');
  assert.doesNotMatch(JSON.stringify(a.ctx.currentSettings()),/temporary-only/);
});
test('explicit page summaries link to the address returned by the page reader',async()=>{
  const a=await boot({lookup:()=>Response.json(report8({research:undefined,page:true,query:'https://example.org/bluefinch'})),answer:()=>segment('The story of Bluefinch. [1]')});
  const reply=await turn(a,'/read https://example.org/bluefinch');
  assert.match(reply.content,/\[1\]\(https:\/\/example.org\/bluefinch\)/);
});

const subject81='Who is Miira Shah, founder of Bluefinch';
const details81='Give me complete details with verified website links.';
test('multi-line and single-line founder prompts send only their subject and display sourced evidence',async()=>{
 for(const gap of ['\n','\r\n',' ','\n\n']){
  const a=await boot({lookup:()=>Response.json(report8()),answer:()=>segment('It offers coatings. **Verified Website Link:** https://madeup.example')});
  a.elements.webPolicy.value='deep';
  const reply=await turn(a,subject81+'?'+gap+details81);
  assert.deepEqual(a.calls.filter(c=>c.url==='/web').map(c=>c.data),[{mode:'research',query:subject81}]);
  assert.match(reply.content,/Miira Shah in 2019/);
  assert.match(reply.content,/example.org\/bluefinch/);
  assert.doesNotMatch(reply.content,/coatings|madeup/);
  assert.ok(latestPrompt(a).includes(details81))
 }
});
test('verification requests never silently become an offline model answer',async()=>{
 const a=await boot({lookup:()=>Response.json({error:'Provider offline'},{status:422})});
 a.elements.webPolicy.value='deep';
 await turn(a,subject81+'?\n'+details81);
 assert.equal(a.elements.webSheet.open,true);
 assert.equal(a.elements.webStatus.textContent,'Provider offline');
 assert.ok(!a.calls.some(c=>c.url.endsWith('/api/chat')));
});
test('private mode and unrecognised verified link requests withhold unverified answers',async()=>{
 const a=await boot();
 a.elements.webPolicy.value='off';
 for(const q of [subject81+'?\n'+details81,'Background brief with verified website links.']){
  const reply=await turn(a,q);
  assert.match(reply.content,/no checked source/)
 }
 assert.ok(!a.calls.some(c=>c.url.endsWith('/api/chat')||c.url==='/web'));
});
test('unrelated or confidential pasted material cannot be automatically appended to research',async()=>{
 const a=await boot();
 a.elements.webPolicy.value='deep';
 await turn(a,subject81+'?\n'+details81+'\nInternal project budget 123.');
 assert.equal(a.elements.webSheet.open,true);
 assert.equal(a.elements.webQuery.value,subject81);
 assert.ok(!a.calls.some(c=>c.url==='/web'));
 assert.equal(a.ctx.webIntent(subject81+'?\nDo not search the web.'),null);
});
test('Ask first displays the public subject, snippet-only verification states its limits',async()=>{
 const r=report8();r.checked=0;r.sources[0].read=false;r.sources[0].kind='snippet only';
 const a=await boot({lookup:()=>Response.json(r)});
 await turn(a,subject81+'?\n'+details81);
 assert.equal(a.elements.webQuery.value,subject81);
 assert.ok(!a.calls.some(c=>c.url==='/web'));
 const reply=await a.ctx.searchOnce(true);
 assert.match(reply.content,/could not verify/);
 assert.doesNotMatch(reply.content,/https:/);
 assert.ok(!a.calls.some(c=>c.url.endsWith('/api/chat')))
});
test('an unsolicited verified domain claim cannot survive local chat',async()=>{
 const a=await boot({answer:()=>segment('**Verified Website Link:** https://unverified.example.org/')});
 const reply=await turn(a,'Tell me something interesting.');
 assert.match(reply.content,/no checked web source/);
 assert.doesNotMatch(reply.content,/unverified.example/)
});
test('a citation cannot cover an invented service',async()=>{
 const a=await boot({lookup:()=>Response.json(report8()),answer:()=>segment('Miira Shah founded Bluefinch in 2019 for polishing services. [1]')});
 a.elements.webPolicy.value='auto';
 const reply=await turn(a,subject81+'? '+details81);
 assert.doesNotMatch(reply.content,/polishing/);
 assert.match(reply.content,/transport company/)
});
test('automatic British speech selects a local female voice and never silently switches accent',async()=>{
 const a=await boot();
 const voice=(name,lang='en-GB',localService=true)=>({name,lang,voiceURI:name,localService});
 a.ctx.voices=[voice('Daniel'),voice('Samantha','en-US'),voice('Serena','en-GB',false)];
 a.run('speechList=voices');
 assert.equal(a.ctx.pickVoice(),undefined);
 assert.match(a.ctx.missingVoice(),/Serena/);
 a.ctx.voices.push(voice('Kate'),voice('Serena (Enhanced)','en_GB'));
 assert.equal(a.ctx.pickVoice().name,'Serena (Enhanced)');
 a.run("wantedVoice='Kate'");
 assert.equal(a.ctx.pickVoice().name,'Kate');
 assert.match(a.ctx.voiceSamples(),/How may I help/);
 assert.match(a.ctx.styleGuide('direct','Hi'),/courteous/)
});

// Build 8.2 · transport, speech lifecycle and retrieval regressions.
test('local-only instructions prevent requests in every mode, even with commands',async()=>{
 for(const policy of ['off','ask','auto','deep']){
  const a=await boot();a.elements.webPolicy.value=policy;
  for(const prompt of ["Find details on Bluefinch but don't go online",
    'Who is Miira Shah, founder of Bluefinch? Keep this local.',
    'Find Bluefinch. Do not send anything to the internet.',
    '/search test, stay offline','/research Orchid. Keep it on my Mac.',
    'Find a job. Don’t go on the web.','/fetch https://example.org\nNever go online.']){
    assert.equal(a.ctx.webIntent(prompt),null,prompt);
    await turn(a,prompt)
  }
  assert.equal(a.calls.filter(c=>c.url==='/web').length,0);
  assert.equal(a.ctx.lastSearchTopic(),'')
 }
});
test('a source containing the right words cannot reverse two parties',async()=>{
 const {ctx}=await boot();
 const claim=(sentence,original)=>ctx.supportedLine(sentence+' [1]',[{read:true,excerpt:original}],true);
 assert.equal(claim('Miira Shah is the founder of Bluefinch.','Miira Shah interviewed Jo Reed, founder of Bluefinch.'),false);
 assert.equal(claim('Redbeam acquired Bluefinch in 2024.','Bluefinch acquired Redbeam in 2024.'),false);
 assert.equal(claim('Bluefinch acquired Redbeam in 2024.','Redbeam was acquired by Bluefinch in 2024.'),true);
 assert.equal(claim('Bluefinch acquired Redbeam in 2024.','The report that Bluefinch acquired Redbeam in 2024 was false.'),false)
});
test('direct reading always reviews the address, excludes provider credentials and links the page',async()=>{
 const address='https://example.org/history';
 const a=await boot({lookup:d=>Response.json(report8({research:undefined,page:true,provider:'direct',query:address,sources:[
  {url:address,title:'Public history',read:true,evidence:'Bluefinch was founded by Miira Shah in 2019.'}]})),
  answer:()=>segment('Miira Shah founded Bluefinch in 2019. [1]')});
 a.elements.webPolicy.value='deep';a.elements.provider.value='firecrawl';
 await turn(a,'/fetch '+address);
 assert.ok(a.elements.webSheet.open);
 assert.equal(a.elements.webMode.value,'direct');
 assert.equal(a.elements.webAccount.hidden,true);
 assert.equal(a.calls.filter(c=>c.url==='/web').length,0);
 a.elements.webKey.value='never-forward';const result=await a.ctx.searchOnce(true);
 assert.deepEqual(a.calls.find(c=>c.url==='/web').data,{mode:'direct',confirmed:true,query:address});
 assert.equal(a.elements.webPolicy.value,'deep');
 assert.match(result.content,/example.org\/history/);
 assert.equal(a.ctx.webIntent('Scrape '+address).mode,'direct')
});
test('provider test sends the fixed test only and clears a one-use key',async()=>{
 const a=await boot({lookup:d=>Response.json({message:'Results received'})});
 a.ctx.openWeb();
 a.elements.webQuery.value='unsent draft';a.elements.webKey.value='one-use';a.elements.webProvider.value='tavily';
 await a.ctx.testSearchAccess();
 assert.deepEqual(a.calls.find(c=>c.url==='/web').data,{mode:'probe',provider:'tavily',key:'one-use'});
 assert.equal(a.elements.webKey.value,'');assert.equal(a.elements.webQuery.value,'unsent draft');
 assert.equal(a.run('chat.messages.length'),0);
 assert.equal(a.elements.webStatus.textContent,'Results received')
});
test('large document ranking preserves exact score order and equal-score ties',async()=>{
 const {ctx}=await boot();
 const data=Array.from({length:2200},(_,index)=>({index,block:'Test '+index+' '+(index%3?'invoice':'project')+(index===2101?' taxes renewal amount':'')}));
 const vect=[[1,0],...data.map((_,n)=>[(n%11)/11,1])];
 const result=ctx.rankChunks(data,'renewal amount invoice project',vect);
 const sorted=Array.from(result).sort((a,b)=>b.score-a.score||a.index-b.index);
 assert.deepEqual(Array.from(result,x=>x.index),sorted.map(x=>x.index));
 assert.match(ctx.selectText(data,'taxes renewal amount',300),/2101/)
});
function voiceFixture(voices=[],extra={}){
 let rec,spoken=[],online=false,aborted=false;
 class Recognition{
  static async available({langs,processLocally}){
   if(!processLocally)online=true;
   return langs[0]==='en-US'?'available':'downloadable'
  }
  static async install(){throw Error('already installed')}
  start(){rec=this;if(!this.processLocally)online=true;this.onstart()}
  stop(){this.onend?.()}
  abort(){aborted=true}
 }
 Recognition.prototype.processLocally=false;
 const synth={resume(){},cancel(){},getVoices:()=>voices,speak:u=>{spoken.push(u);u.onstart()}};
 let micStops=0;
 const navigator={mediaDevices:{async getUserMedia(){return {getTracks:()=>[{stop(){micStops++}}]}}}};
 const options={window:{SpeechRecognition:Recognition,speechSynthesis:synth,SpeechSynthesisUtterance:class{constructor(t){this.text=t}}},navigator,
  speech:async()=>Response.json({voice:'Serena'}),answer:()=>segment('Good morning. How may I help?'),...extra};
 return {options,spoken,rec:()=>rec,online:()=>online,aborted:()=>aborted,micStops:()=>micStops,
  async say(text){const result=[{transcript:text}];result.isFinal=true;rec.onresult({results:[result]});rec.onend();await tick();await tick()}}
}
const tick=()=>new Promise(r=>setImmediate(r));
const kate={voiceURI:'local',lang:'en-GB',localService:true,name:'Kate'};
test('real client call, second turn, interrupt, pause, resume, hang up and persist',async t=>{
 const v=voiceFixture([kate]);const a=await boot(v.options);t.after(()=>a.ctx.endVoice());
 a.elements.voiceBtn.onclick();await tick();
 assert.equal(a.run('phase'),'listening');assert.equal(v.rec().lang,'en-US');
 assert.equal(a.elements.lang.value,'en-GB');assert.equal(v.online(),false);
 await v.say('Good morning');
 assert.equal(a.run('phase'),'talking');
 assert.equal(v.spoken[0].voice.name,'Kate');
 v.spoken[0].onend();
 await new Promise(r=>setTimeout(r,420));
 assert.equal(a.run('phase'),'listening');
 await v.say('Tell me a story');
 assert.equal(v.spoken.length,2);
 a.elements.turnCall.onclick();await tick();assert.equal(a.run('phase'),'listening');
 a.elements.pauseCall.onclick();assert.equal(a.run('phase'),'paused');assert.ok(v.aborted());
 a.elements.pauseCall.onclick();await tick();assert.equal(a.run('phase'),'listening');
 a.elements.endCall.onclick();await a.run('saveQueue');
 assert.equal(a.run('mode'),'');assert.equal(a.elements.call.open,false);
 assert.equal(a.run('chat.messages.length'),4);
 assert.equal(a.calls.filter(c=>c.data.action==='put').at(-1).data.mode,'voice')
});
test('an empty browser voice list uses Mac speech and aborts speech on hang up',async t=>{
 let cancelled=false;
 const v=voiceFixture([],{speech:(data,options)=>{
  if(data.action==='check')return Response.json({voice:'Serena'});
  return new Promise((ok,no)=>options.signal.addEventListener('abort',()=>{cancelled=true;no(Error('cancelled'))}))
 }});
 const a=await boot(v.options);t.after(()=>a.ctx.endVoice());
 a.elements.voiceBtn.onclick();await tick();assert.ok(a.elements.call.open);
 await v.say('Hello');
 const cmd=a.calls.find(c=>c.url==='/speech'&&c.data.action==='speak');
 assert.match(cmd.data.text,/Good morning/);
 a.ctx.endVoice();await tick();assert.ok(cancelled);assert.equal(a.run('mode'),'')
});
test('a browser output failure falls back to native playback once',async t=>{
 const v=voiceFixture([kate]),a=await boot(v.options);t.after(()=>a.ctx.endVoice());
 a.ctx.startVoice('call');await tick();await v.say('Hello');
 v.spoken[0].onerror();await tick();assert.equal(a.calls.filter(c=>c.url==='/speech'&&c.data.action==='speak').length,1)
});
test('an approved spoken search returns to the same call without resubmitting',async t=>{
 const v=voiceFixture([kate],{lookup:()=>Response.json(report8()),answer:()=>segment('Miira Shah founded Bluefinch in 2019. [1]')});
 const a=await boot(v.options);t.after(()=>a.ctx.endVoice());
 a.ctx.startVoice('call');await tick();await v.say('Who founded Bluefinch?');
 assert.equal(a.run('mode'),'call');assert.equal(a.run('phase'),'paused');
 assert.equal(a.elements.webSheet.open,true);
 assert.equal(a.calls.filter(c=>c.url==='/web').length,0);
 await a.ctx.searchOnce(true);await tick();assert.equal(a.run('phase'),'talking');
 assert.equal(a.calls.filter(c=>c.url==='/web').length,1);assert.equal(v.spoken.length,1);
 assert.doesNotMatch(v.spoken[0].text,/https:/)
});
test('device checks do not contact the web, record or trigger generation',async()=>{
 const v=voiceFixture([kate],{studio:()=>Response.json({port:8188,installed:{image:true,video:false},missing:{video:['encoder']},checkpoints:[]})});
 const a=await boot(v.options);await a.ctx.checkThisMac();
 assert.match(a.elements.macVoiceState.textContent,/Kate/);
 assert.match(a.elements.macStudio.textContent,/encoder/);
 assert.equal(a.calls.filter(c=>c.url==='/web'||c.data.action==='start'||c.url.endsWith('/pull')).length,0);
 assert.equal(v.micStops(),0);a.ctx.endMacTest()
});
test('no supported voice keeps captions and user control',async t=>{
 const v=voiceFixture([],{speech:()=>Response.json({error:'Install Serena'},{status:422})}),a=await boot(v.options);
 t.after(()=>a.ctx.endVoice());a.ctx.startVoice('call');await tick();await v.say('Hello');
 assert.equal(a.run('phase'),'paused');assert.match(a.elements.captions.textContent,/Good morning/);assert.match(a.elements.voiceRoute.textContent,/Serena/);
 assert.equal(v.spoken.length,0)
});

test('a typed draft stays out of the voice request and reappears after hang-up',async t=>{
 const v=voiceFixture([kate]);const a=await boot(v.options);t.after(()=>a.ctx.endVoice());
 a.elements.input.value='My private unsent draft';
 a.ctx.updateControls();assert.equal(a.elements.voiceBtn.hidden,false);
 a.ctx.startVoice('call');await tick();await v.say('Hello');
 const request=a.calls.find(c=>c.url.endsWith('/api/chat')).data;
 assert.doesNotMatch(JSON.stringify(request),/unsent draft/);
 a.ctx.endVoice();assert.equal(a.elements.input.value,'My private unsent draft');
 assert.equal(a.run('chat.draft'),a.elements.input.value)
});
test('speech download is explicit, fixed to a local model and checked after completion',async()=>{
 const models=[];
 const a=await boot({navigator:{mediaDevices:{getUserMedia:async()=>({})}},models,pull:body=>{
  assert.deepEqual(body,{model:'gemma4:e2b',stream:true});
  models.push({name:'gemma4:e2b',size:10});
  return new Response(JSON.stringify({status:'success'})+'\n')
 }});
 await a.ctx.startVoice('call');await tick();await tick();
 assert.equal(a.elements.setup.open,true);assert.equal(a.elements.speechDownload.hidden,false);
 assert.equal(a.calls.some(c=>c.url?.endsWith('/pull')),false);
 await a.ctx.pullSpeechModel();
 assert.equal(a.elements.engine.value,'ollama');assert.match(a.elements.setupText.textContent,/ready/);
 assert.equal(a.calls.filter(c=>c.url?.endsWith('/pull')).length,1)
});
test('microphone permission denial stops the session without cloud retry',async t=>{
 const v=voiceFixture([kate]);const a=await boot(v.options);t.after(()=>a.ctx.endVoice());
 a.ctx.startVoice('call');await tick();v.rec().onerror({error:'not-allowed'});await tick();
 assert.equal(a.run('mode'),'');assert.match(a.elements.setupText.textContent,/Allow microphone/);
 assert.equal(a.calls.some(c=>c.url==='/web'||c.url.endsWith('/pull')),false)
});
