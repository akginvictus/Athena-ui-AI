// Execute the actual embedded client in a small in-memory UI and transport.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '..', 'Athena.v5.py'), 'utf8');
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
async function boot() {
  const values={windowSize:'16384',recall:'current',tone:'direct',fileScope:'recent',
                cap:'2048',lang:'en-GB',speed:'1',engine:'auto'};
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
