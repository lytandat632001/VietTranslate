const assert=require('node:assert/strict');
const C=require('./contract.js');
const {LocalBlue}=require('./local-blue.js');
const {createRuntime,F16,F32}=require('./worker-runtime.js');
const {MODEL,REVISION,promptFor,clean}=require('./cpu-runtime.js');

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
 assert.equal(C.parse(JSON.stringify({refined:'May be a bit of a problem.',translation:'May be a bit of a problem.',reading:'may be a bit of a problem.'}),'mai bận ko đi đc','vi','zh-Hans'),null);
 assert.equal(C.parse(JSON.stringify({...output,reading:output.translation}),'mai bận ko đi đc','vi','zh-Hans').reading,'');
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

 // WebGPU absent: automatically choose the real ONNX/WASM adapter. A
 // deliberately injected pipeline verifies the runtime options and prompt.
 let cpuCalls=[],cpuPrompts=[],gpuChecks=0,env={backends:{onnx:{wasm:{}}}};
 const generator=async(prompt,options)=>{
  cpuPrompts.push({prompt,options});
  let value;
  if((prompt.includes('Correct the spelling')||prompt.includes('chỉnh sửa câu tiếng Việt')))value=prompt.includes('i dont know')?"I don't know.":output.refined;
  else if((prompt.includes('Dịch chính xác')||prompt.includes('将引号中的原文')))value=prompt.includes("I don't know")?'Tôi không biết.':output.translation;
  else value=output.reading;
  return [{generated_text:value}];
 };
 generator.tokenizer={apply_chat_template:(msgs,opts)=>{
  assert.equal(opts.enable_thinking,false);
  return msgs.map(m=>m.content).join('\n')+'<|im_start|>assistant\n';
 }};
 const cpu=createRuntime({post:m=>posts.push(m),getAdapter:async()=>{gpuChecks++;return null;},
   loadRuntime:async()=>{throw Error('GPU should not download')},
   loadCpuRuntime:async()=>({env,pipeline:async(task,model,opts)=>{
     cpuCalls.push({task,model,opts});
     opts.progress_callback({status:'progress',file:'model_quantized.onnx',progress:42});
     return generator;
   }})
 });
 await cpu.receive({type:'load',mode:'auto'});
 assert.equal(gpuChecks,1);assert.equal(cpuCalls[0].model,MODEL);
 assert.equal(cpuCalls[0].opts.revision,REVISION);
 assert.equal(cpuCalls[0].opts.device,'wasm');assert.equal(cpuCalls[0].opts.dtype,'q8');
 assert.equal(env.backends.onnx.wasm.numThreads,1);
 assert.equal(posts.at(-1).device,'cpu');assert.equal(posts.at(-1).type,'ready');
 await cpu.receive({type:'suggest',id:47,draft:'mai bận ko đi đc',source:'vi',target:'zh-Hans'});
 assert.deepEqual(posts.at(-1),{type:'result',id:47,...output});
 assert(cpuPrompts[1].prompt.endsWith('<think>\n\n</think>\n\n'));
 assert(!cpuPrompts[2].prompt.includes('i dont know'));
 assert(cpuPrompts[3].prompt.includes(output.refined));
 assert(cpuPrompts[4].prompt.includes(output.translation));
 assert.equal(cpuPrompts[1].options.return_full_text,false);
 assert.equal(promptFor({apply_chat_template:()=>'<|im_start|>assistant\n<think>\n\n</think>\n\n'},'correct','draft'),'<|im_start|>assistant\n<think>\n\n</think>\n\n');
 assert.equal(clean('Corrected: "I know."'),'I know.');
 assert.equal(clean('first line\nsecond line'),'');
 const cpuOnly=createRuntime({post:m=>posts.push(m),getAdapter:async()=>{throw Error('must not inspect GPU')},
   loadCpuRuntime:async()=>({env,pipeline:async()=>generator})});
 await cpuOnly.receive({type:'load',mode:'cpu'});
 assert.equal(posts.at(-1).device,'cpu');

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
 const duringLoad=blue.suggest('hi','en','vi');
 assert.equal(w.sent.length,1);
 w.receive({type:'ready',modelId:F16});assert.equal(await loading,true);
 assert.equal(w.sent[1].draft,'hi');w.receive({type:'result',id:w.sent[1].id,code:'invalid-output'});
 assert.equal((await duringLoad).state,'invalid-output');
 const a=blue.suggest('mai bận ko đi đc','vi','zh-Hans');
 const b=blue.suggest('tôi chưa hiểu','vi','en');
 assert.equal(w.sent.length,3);assert.equal(w.sent[2].draft,'mai bận ko đi đc');
 w.receive({type:'result',id:w.sent[2].id,...output});
 assert.deepEqual(await a,{state:'ready',...output});
 assert.equal(w.sent[3].draft,'tôi chưa hiểu');
 w.receive({type:'result',id:w.sent[3].id,code:'invalid-output'});
 assert.equal((await b).state,'invalid-output');
 const pending=blue.suggest('hi','en','vi');blue.cancel();
 assert.equal((await pending).state,'off');assert(w.terminated);assert.equal(blue.status,'off');
 const second=blue.prepare('cpu');assert.equal(workers.at(-1).sent[0].mode,'cpu');const waiting=blue.suggest('hi','en','vi');blue.cancel();assert.equal(await second,false);assert.equal((await waiting).state,'off');
 const unsupported=new LocalBlue({canRun:()=>false,makeWorker:()=>{throw Error('must not allocate');}});
 assert.equal(await unsupported.prepare(),false);assert.equal(unsupported.status,'unsupported');
 const timed=new LocalBlue({canRun:()=>true,makeWorker:()=>new MockWorker(),loadTimeout:8});
 assert.equal(await timed.prepare(),false);assert.equal(timed.status,'timeout');
 console.log('Blue Qwen contract, real worker orchestration (mock engine), GPU/CPU selection, CPU template, queued during loading, consent, queue, cancellation and timeout passed');
}
checks().catch(e=>{console.error(e);process.exitCode=1});
