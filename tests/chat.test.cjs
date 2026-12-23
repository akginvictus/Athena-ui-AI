// Execute the actual embedded client in a small in-memory UI and transport.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '..', 'Athena.v6.py'), 'utf8');
const script = source.split('<script>')[1].split('</script>')[0];
const qwen = 'hf.co/mradermacher/Qwen3.5-9B-heretic-v2-GGUF:Q4_K_M';
const job = item => ({item, message:{}});
const pair = (q,a) => [{role:'user',content:q},{role:'assistant',content:a,info:{}}];

class Element {
  constructor(tag='div', value='') {
    this.localName=tag; this.value=value; this.style={}; this.dataset={};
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
                webPolicy:'ask',autoContinue:'on',cap:'2048',lang:'en-GB',speed:'1',engine:'auto'};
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
    if(url==='/web'){
      if(config.lookup)return config.lookup(data,options);
      return Response.json({name:'Search.txt',id:'file_web_0001',kind:'web',frames:0,
          sources:[{title:'Train times',url:'https://example.org/schedule'}],summary:'1 web result'});
    }
    if(url.endsWith('/tags'))return Response.json({models:[
      {name:'athena:latest',size:5},{name:qwen,size:10},{name:'remote:cloud',size:1},
      {name:'custom:latest',size:2}
    ]});
    if(url.endsWith('/show'))return Response.json({
      capabilities:['completion','vision'],system:'Unwanted saved persona'
    });
    if(url==='/memory')return Response.json({profile:{enabled:false}});
    if(url==='/chats')return Response.json(data.action==='load'?{chats:[],prefs:{}}:{rev:data.rev+1});
    if(url==='/media')return Response.json({text:'The meeting is on 19 June.',images:[]});
    if(url.endsWith('/api/chat')&&config.answer)return config.answer(data,options);
    if(url.endsWith('/api/chat'))return new Response(JSON.stringify({
      message:{content:'Example reply'},done:true,done_reason:'stop'})+'\n');
    throw Error('Unexpected request '+url);
  };
  const ctx=vm.createContext({
    fetch,document,window:new Element(),Option:Element,location:{hash:'#'+'a'.repeat(43)},
    navigator:{},matchMedia:()=>({matches:false}),crypto:require('node:crypto').webcrypto,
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
