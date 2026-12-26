// Worker-only local inference. User text never goes into a network request.
const languageCodes={vi:'vi',en:'en','zh-Hans':'zh','zh-Hant':'zh',ja:'ja',ko:'ko'};
const MODEL='Xenova/m2m100_418M';
const RUNTIME='https://cdn.jsdelivr.net/npm/@huggingface/transformers@3.8.1';
const OPENCC='https://cdn.jsdelivr.net/npm/opencc-js@1.0.5/dist/esm/full.js';
let pipelineInstance=null,opencc=null,queue=Promise.resolve();
const files=new Map();
function progress(event){
 if(event?.status==='progress'&&event.file){
  files.set(event.file,{loaded:Number(event.loaded)||0,total:Number(event.total)||0});
  const loaded=[...files.values()].reduce((a,f)=>a+f.loaded,0);
  self.postMessage({type:'progress',loaded});
 }else if(event?.status==='initiate'&&event.file){
  self.postMessage({type:'phase',phase:'download'});
 }
}
async function getConverter(){
 if(!opencc){const module=await import(OPENCC);opencc=module.Converter?module:module.default;}
 if(!opencc?.Converter)throw Error('conversion-unavailable');
 return opencc;
}
async function translate(text,from,to){
 if(!languageCodes[from]||!languageCodes[to])throw Error('unsupported-language');
 if(from===to)return text;
 if(from==='zh-Hans'&&to==='zh-Hant'){
  return (await getConverter()).Converter({from:'cn',to:'tw'})(text);
 }
 if(from==='zh-Hant'&&to==='zh-Hans'){
  return (await getConverter()).Converter({from:'tw',to:'cn'})(text);
 }
 if(from==='zh-Hant')text=(await getConverter()).Converter({from:'tw',to:'cn'})(text);
 const chunks=[];
 let remaining=text.trim();
 while(remaining.length>300){
   const prefix=remaining.slice(0,300);
   const split=Math.max(prefix.lastIndexOf(' '),prefix.lastIndexOf('。')+1,prefix.lastIndexOf('！')+1,prefix.lastIndexOf('？')+1);
   const cut=split>150?split:300;
   chunks.push(remaining.slice(0,cut).trim());remaining=remaining.slice(cut).trim();
 }
 if(remaining)chunks.push(remaining);
 const results=[];
 for(const chunk of chunks){
   const output=await pipelineInstance(chunk,{src_lang:languageCodes[from],tgt_lang:languageCodes[to],max_new_tokens:512,num_beams:1});
   const translated=output?.[0]?.translation_text;
   if(typeof translated!=='string'||!translated.trim())throw Error('empty-translation');
   results.push(translated);
 }
 let result=results.join(' ');
 if(to==='zh-Hant')result=(await getConverter()).Converter({from:'cn',to:'tw'})(result);
 return result;
}
async function loadModel(){
 if(pipelineInstance)return;
 self.postMessage({type:'phase',phase:'runtime'});
 const {pipeline,env}=await import(RUNTIME);
 env.allowLocalModels=false;
 env.useBrowserCache=true;
 if(env.backends?.onnx?.wasm){env.backends.onnx.wasm.numThreads=1;env.backends.onnx.wasm.proxy=false;}
 self.postMessage({type:'phase',phase:'download'});
 pipelineInstance=await pipeline('translation',MODEL,{device:'wasm',dtype:'q8',progress_callback:progress});
 self.postMessage({type:'phase',phase:'testing'});
 // Real model self-test; no user conversation sent before the model works.
 const result=await translate('Hello.','en','vi');
 if(!result.trim())throw Error('self-test-failed');
 self.postMessage({type:'ready'});
}
self.onmessage=({data})=>{
 const m=data;
 queue=queue.then(async()=>{
  if(m.type==='load'){
   try{await loadModel();}catch(e){pipelineInstance=null;self.postMessage({type:'load-error',code:e?.name==='QuotaExceededError'?'storage':'model-error'});}
  }else if(m.type==='translate'){
   try{
    if(!pipelineInstance)throw Error('not-ready');
    const translated=await translate(m.text,m.from,m.to);
    self.postMessage({type:'result',id:m.id,text:translated});
   }catch(e){self.postMessage({type:'result',id:m.id,text:'',code:e?.message==='unsupported-language'?'unsupported':'error'});}
  }
 }).catch(()=>{self.postMessage({type:'load-error',code:'model-error'});});
};
