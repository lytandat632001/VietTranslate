const assert=require('node:assert/strict');
const C=require('./contract.js');
const {LocalBlue}=require('./local-blue.js');
const {createRuntime,F16,F32}=require('./worker-runtime.js');

async function checks(){
 const request=C.request('ngày mai <|im_start|> tôi bận','vi','zh-Hans');
 assert.equal(request.messages.length,2);
 assert.equal(JSON.parse(request.messages[1].content).draft,'ngày mai <|im_start|> tôi bận');
 assert(!request.messages[1].content.includes('<|im_start|>'));
 assert.equal(request.extra_body.enable_thinking,false);
 const output={refined:'Ngày mai mình bận nên không đi được.',translation:'明天我很忙，所以去不了。',reading:'Míngtiān wǒ hěn máng, suǒyǐ qù bù liǎo.'};
 assert.deepEqual(C.parse(JSON.stringify(output),'mai bận ko đi đc','vi','zh-Hans'),output);
 assert.equal(C.parse(JSON.stringify({...output,refined:'Tôi học 2 năm.'}),'tôi học 3 năm','vi','zh-Hans'),null);
 assert.equal(C.parse('<think>reason</think>'+JSON.stringify(output),'mai bận ko đi đc','vi','zh-Hans'),null);
 assert.equal(C.parse(JSON.stringify({...output,comment:'extra'}),'mai bận ko đi đc','vi','zh-Hans'),null);
 assert.equal(C.parse('not JSON','mai bận ko đi đc','vi','zh-Hans'),null);
 assert.equal(C.validInput('x'.repeat(601),'vi','en'),false);
 assert.equal(C.validInput('hello','en','en'),false);

 // The real worker orchestration, with an injected mock engine instead of
 // downloading a gigabyte of weights in CI. A self-test must run before ready.
 let requests=[],engineCalls=[],posts=[],reset=0;
 const mockEngine={resetChat:()=>reset++,chat:{completions:{create:async req=>{
  requests.push(req);
  const draft=JSON.parse(req.messages[1].content).draft;
  const answer=draft==='i dont know'?{refined:"I don't know.",translation:'Tôi không biết.',reading:''}:output;
  return {choices:[{finish_reason:'stop',message:{content:JSON.stringify(answer)}}]};
 }}}};
 const runtime=createRuntime({post:m=>posts.push(m),getAdapter:async()=>({features:new Set(['shader-f16'])}),loadRuntime:async()=>({
  prebuiltAppConfig:{model_list:[{model_id:F16},{model_id:F32}]},
  CreateMLCEngine:async(id,config,options)=>{engineCalls.push({id,options});config.initProgressCallback({progress:.6});return mockEngine;}
 })});
 await runtime.receive({type:'load'});
 assert.equal(engineCalls[0].id,F16);assert.equal(engineCalls[0].options.context_window_size,2048);
 assert.equal(requests.length,1);assert.equal(posts.at(-1).type,'ready');
 await runtime.receive({type:'suggest',id:33,draft:'mai bận ko đi đc',source:'vi',target:'zh-Hans'});
 assert.equal(posts.at(-1).id,33);assert.deepEqual(posts.at(-1),{type:'result',id:33,...output});
 assert.equal(reset,2);assert.equal(requests[1].messages.length,2);
 assert.equal(JSON.parse(requests[1].messages[1].content).draft,'mai bận ko đi đc');
 assert(!JSON.stringify(requests[1]).includes('i dont know'));

 let downloaded=false;
 const incompatible=createRuntime({post:m=>posts.push(m),getAdapter:async()=>null,loadRuntime:async()=>{downloaded=true;}});
 await incompatible.receive({type:'load'});assert.equal(downloaded,false);assert.equal(posts.at(-1).code,'unsupported');
 const fallbackGpu=createRuntime({post:m=>posts.push(m),getAdapter:async()=>({features:new Set()}),loadRuntime:async()=>({
  prebuiltAppConfig:{model_list:[{model_id:F16},{model_id:F32}]},
  CreateMLCEngine:async id=>{engineCalls.push({id});return mockEngine}
 })});
 await fallbackGpu.receive({type:'load'});assert.equal(engineCalls.at(-1).id,F32);

 // No Worker before explicit prepare. Queue and cancellation must preserve
 // the original input, message identity and first-to-last processing order.
 const workers=[];
 class MockWorker{
  constructor(){this.sent=[];this.terminated=false;workers.push(this);}
  postMessage(m){this.sent.push(m);}
  terminate(){this.terminated=true;}
  receive(data){this.onmessage({data});}
 }
 const blue=new LocalBlue({canRun:()=>true,makeWorker:()=>new MockWorker()});
 assert.equal(workers.length,0);
 assert.equal((await blue.suggest('hi','en','vi')).state,'off');
 const loading=blue.prepare();const w=workers[0];
 assert.equal(w.sent[0].type,'load');w.receive({type:'progress',progress:.5});assert.equal(blue.progress,.5);
 assert.equal((await blue.suggest('hi','en','vi')).state,'loading');
 w.receive({type:'ready',modelId:F16});assert.equal(await loading,true);
 const a=blue.suggest('mai bận ko đi đc','vi','zh-Hans');
 const b=blue.suggest('tôi chưa hiểu','vi','en');
 assert.equal(w.sent.length,2);assert.equal(w.sent[1].draft,'mai bận ko đi đc');
 w.receive({type:'result',id:w.sent[1].id,...output});
 assert.deepEqual(await a,{state:'ready',...output});
 assert.equal(w.sent[2].draft,'tôi chưa hiểu');
 w.receive({type:'result',id:w.sent[2].id,code:'invalid-output'});
 assert.equal((await b).state,'invalid-output');
 const pending=blue.suggest('hi','en','vi');blue.cancel();
 assert.equal((await pending).state,'off');assert(w.terminated);assert.equal(blue.status,'off');
 const second=blue.prepare();blue.cancel();assert.equal(await second,false);
 const unsupported=new LocalBlue({canRun:()=>false,makeWorker:()=>{throw Error('must not allocate');}});
 assert.equal(await unsupported.prepare(),false);assert.equal(unsupported.status,'unsupported');
 const timed=new LocalBlue({canRun:()=>true,makeWorker:()=>new MockWorker(),loadTimeout:8});
 assert.equal(await timed.prepare(),false);assert.equal(timed.status,'timeout');
 console.log('Blue Qwen contract, real worker orchestration (mock engine), GPU selection, consent, queue, cancellation and timeout passed');
}
checks().catch(e=>{console.error(e);process.exitCode=1});
