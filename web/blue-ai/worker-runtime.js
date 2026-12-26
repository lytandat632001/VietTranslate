(function(root){
  'use strict';
  const C=typeof module!=='undefined'?require('./contract.js'):root.BlueContract;
  const F16='Qwen3-1.7B-q4f16_1-MLC',F32='Qwen3-1.7B-q4f32_1-MLC';
  function createRuntime({post,getAdapter,loadRuntime}){
    let engine=null,modelId='',queue=Promise.resolve();
    const fail=code=>post({type:'load-error',code});
    async function infer(draft,source,target){
      if(!engine||!C.validInput(draft,source,target))return null;
      // No history or previous assistant messages: each completion is independent.
      if(typeof engine.resetChat==='function')await engine.resetChat();
      const response=await engine.chat.completions.create(C.request(draft,source,target));
      const choice=response?.choices?.[0];
      if(!choice||choice.finish_reason==='length')return null;
      return C.parse(choice.message?.content,draft,source,target);
    }
    async function load(){
      if(engine){post({type:'ready',modelId});return;}
      post({type:'phase',phase:'checking'});
      let adapter;
      try{adapter=await getAdapter();}catch{fail('unsupported');return;}
      if(!adapter){fail('unsupported');return;}
      post({type:'phase',phase:'runtime'});
      const webllm=await loadRuntime();
      const preferred=adapter.features.has('shader-f16')?[F16,F32]:[F32];
      modelId=preferred.find(id=>webllm.prebuiltAppConfig?.model_list?.some(m=>m.model_id===id));
      if(!modelId){fail('model-unavailable');return;}
      post({type:'phase',phase:'download'});
      engine=await webllm.CreateMLCEngine(modelId,{
        logLevel:'ERROR',
        initProgressCallback:report=>post({type:'progress',progress:Math.max(0,Math.min(1,Number(report.progress)||0))})
      },{context_window_size:2048});
      post({type:'phase',phase:'testing'});
      // Real, harmless inference before presenting a ready status.
      const test=await infer('i dont know','en','vi');
      if(!test||!/^i\b/i.test(test.refined)||!/know/i.test(test.refined))throw Error('self-test-failed');
      post({type:'ready',modelId});
    }
    function receive(m){
      queue=queue.then(async()=>{
        if(m?.type==='load'){
          try{await load();}
          catch(e){engine=null;fail(e?.name==='QuotaExceededError'?'storage':'model-error');}
        }else if(m?.type==='suggest'){
          if(!C.validInput(m.draft,m.source,m.target)){post({type:'result',id:m.id,code:'invalid-input'});return;}
          try{
            const result=await infer(m.draft,m.source,m.target);
            post(result?{type:'result',id:m.id,...result}:{type:'result',id:m.id,code:'invalid-output'});
          }catch{post({type:'result',id:m.id,code:'inference-error'});}
        }
      }).catch(()=>fail('model-error'));
      return queue;
    }
    return {receive};
  }
  if(typeof module!=='undefined')module.exports={createRuntime,F16,F32};
  else root.BlueWorkerRuntime={createRuntime};
})(globalThis);
