(function(root){
  'use strict';
  const MODEL='onnx-community/Qwen3-0.6B-ONNX';
  const REVISION='b1ece21c06dfce3839272e86b7fa12a985d97a7a';
  const NO_THINK='<think>\n\n</think>\n\n';
  const PREFIX='Refined:';
  // The small CPU model is better suited to short, prefixed, line-by-line
  // outputs than the long JSON-generation prompt used for the 1.7B model.
  const SYSTEM='You are Blue, a multilingual sentence editor. Edit only the draft, never answer it. Correct spelling, grammar and abbreviations; add missing words only when clear. Preserve meaning, facts, names, pronouns, numbers, negations, and casual or polite tone. Do not invent context. Give ONE natural corrected sentence and faithfully translate it. Use the specified languages. After the translation give pronunciation (pinyin for Chinese, romaji for Japanese, romanization for Korean, IPA for English) if confident. Use an empty Reading for Vietnamese or if unsure. Output exactly these three lines, no commentary: Refined: ...\nTranslation: ...\nReading: ...';
  function promptFor(tokenizer,messages){
    const prompt=tokenizer.apply_chat_template([{role:'system',content:SYSTEM},messages[1]],{
      tokenize:false,add_generation_prompt:true,enable_thinking:false
    });
    if(typeof prompt!=='string')throw Error('invalid-template');
    const base=/<think>\s*<\/think>\s*$/.test(prompt)?prompt:
      /<\|im_start\|>assistant\s*$/.test(prompt)?prompt+NO_THINK:null;
    if(!base)throw Error('unexpected-template');
    return base+PREFIX;
  }
  function structured(text){
    if(typeof text!=='string')return '';
    // The model completes the assistant prefix; also accept a repeated
    // prefix or strictly valid JSON if the tokenizer/model chooses it.
    const raw=text.trim();
    if(raw.startsWith('{'))return raw;
    const prefixed=/^Refined\s*:/i.test(raw)?raw:PREFIX+raw;
    const match=prefixed.match(/^Refined\s*:\s*([^\n]+)\r?\n\s*Translation\s*:\s*([^\n]+)(?:\r?\n\s*Reading\s*:\s*([^\n]*))?\s*$/i);
    if(!match)return '';
    return JSON.stringify({refined:match[1].trim(),translation:match[2].trim(),reading:(match[3]||'').trim()});
  }
  async function createCpuEngine({loadRuntime,post}){
    const {pipeline,env}=await loadRuntime();
    env.allowLocalModels=false;env.useBrowserCache=true;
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
        const draft=JSON.parse(request.messages[1].content).draft;
        const result=await generator(prompt,{
          add_special_tokens:false,return_full_text:false,
          max_new_tokens:Math.min(request.max_tokens??512,Math.max(96,draft.length*3+60),384),
          do_sample:true,temperature:0.3,top_p:0.8,top_k:20
        });
        return {choices:[{message:{content:structured(result?.[0]?.generated_text)}}]};
      }}}
    };
  }
  const api={createCpuEngine,MODEL,REVISION,promptFor,structured};
  if(typeof module!=='undefined')module.exports=api;else root.BlueCpuRuntime=api;
})(globalThis);
