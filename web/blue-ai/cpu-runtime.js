(function(root){
  'use strict';
  const MODEL='onnx-community/Qwen3-0.6B-ONNX';
  const REVISION='b1ece21c06dfce3839272e86b7fa12a985d97a7a';
  // Qwen's non-thinking assistant prefix. The draft's literal delimiters are
  // escaped by BlueContract.request before putting messages into the template.
  const NO_THINK='<think>\n\n</think>\n\n';
  function promptFor(tokenizer,messages){
    const prompt=tokenizer.apply_chat_template(messages,{
      tokenize:false,add_generation_prompt:true,enable_thinking:false
    });
    if(typeof prompt!=='string')throw Error('invalid-template');
    if(/<think>\s*<\/think>\s*$/.test(prompt))return prompt;
    if(!/<\|im_start\|>assistant\s*$/.test(prompt))throw Error('unexpected-template');
    return prompt+NO_THINK;
  }
  async function createCpuEngine({loadRuntime,post}){
    const {pipeline,env}=await loadRuntime();
    env.allowLocalModels=false;env.useBrowserCache=true;
    // No shared-memory/cross-origin-isolation requirement. Runs in a worker.
    const wasm=env.backends?.onnx?.wasm;
    if(wasm){wasm.numThreads=1;wasm.proxy=false;}
    let high=0;
    post({type:'phase',phase:'download',device:'cpu'});
    const generator=await pipeline('text-generation',MODEL,{
      device:'wasm',dtype:'q8',revision:REVISION,
      progress_callback:event=>{
        if(event?.status==='progress'&&event.file?.endsWith('.onnx')){
          high=Math.max(high,Math.min(0.99,(Number(event.progress)||0)/100));
          post({type:'progress',progress:high});
        }
      }
    });
    return {
      chat:{completions:{create:async request=>{
        const prompt=promptFor(generator.tokenizer,request.messages);
        const result=await generator(prompt,{
          add_special_tokens:false,return_full_text:false,
          max_new_tokens:Math.min(request.max_tokens??512,384),
          do_sample:true,temperature:0.6,top_p:0.8,top_k:20
        });
        return {choices:[{message:{content:result?.[0]?.generated_text}}]};
      }}}
    };
  }
  const api={createCpuEngine,MODEL,REVISION,promptFor};
  if(typeof module!=='undefined')module.exports=api;else root.BlueCpuRuntime=api;
})(globalThis);
