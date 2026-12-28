(function(root){
  'use strict';
  const C=typeof module!=='undefined'?require('./contract.js'):root.BlueContract;
  const workerUrl=typeof document!=='undefined'&&document.currentScript?
    new URL('worker.js?v=15',document.currentScript.src).href:'worker.js?v=15';
  const supported=()=>typeof Worker!=='undefined'&&typeof root.WebAssembly!=='undefined'&&root.isSecureContext!==false;
  class LocalBlue{
    constructor({makeWorker=()=>new Worker(workerUrl,{type:'module'}),canRun=supported,onChange=()=>{},loadTimeout=300000,inferenceTimeout=90000}={}){
      Object.assign(this,{makeWorker,canRun,onChange,loadTimeout,inferenceTimeout});
      this.worker=null;this.status='off';this.phase='';this.progress=0;this.modelId='';this.device='';this.mode='auto';
      this.pending=[];this.active=null;this.sequence=0;this.timer=null;this.loadResolve=null;this.loadPromise=null;
    }
    get supported(){return Boolean(this.canRun());}
    get busy(){return Boolean(this.active||this.pending.length);}
    _change(){this.onChange();}
    _timeout(ms){clearTimeout(this.timer);this.timer=setTimeout(()=>this._fail('timeout'),ms);}
    _finishLoad(ok){if(this.loadResolve){const resolve=this.loadResolve;this.loadResolve=null;resolve(ok);}}
    _fail(state){
      clearTimeout(this.timer);this.worker?.terminate();this.worker=null;this.status=state;this.phase='';this.modelId='';
      this._finishLoad(false);
      if(this.active){this.active.resolve({state});this.active=null;}
      for(const item of this.pending.splice(0))item.resolve({state});
      this._change();
    }
    prepare(mode='auto'){
      if(this.status==='ready')return Promise.resolve(true);
      if(this.status==='loading')return this.loadPromise;
      if(!this.supported){this._fail('unsupported');return Promise.resolve(false);}
      this.status='loading';this.phase='checking';this.progress=0;this.mode=mode==='cpu'?'cpu':mode==='gpu'?'gpu':'auto';this.device='';
      this.loadPromise=new Promise(resolve=>{this.loadResolve=resolve;});
      try{
        const worker=this.makeWorker();this.worker=worker;
        worker.onmessage=({data:m})=>{
          if(this.worker!==worker)return;
          if(m.type==='phase'&&this.status==='loading'){this.phase=m.phase;if(m.device)this.device=m.device;this._timeout(this.loadTimeout);this._change();}
          if(m.type==='progress'&&this.status==='loading'){
            this.progress=Math.max(this.progress,Math.min(1,Number(m.progress)||0));
            this._timeout(this.loadTimeout);this._change();
          }
          if(m.type==='ready'&&this.status==='loading'){
            clearTimeout(this.timer);this.status='ready';this.progress=1;this.phase='';this.modelId=m.modelId;this.device=m.device||this.device||'gpu';
            this._finishLoad(true);this._change();this._drain();
          }
          if(m.type==='load-error')this._fail(m.code||'model-error');
          if(m.type==='result'&&this.active?.id===m.id){
            clearTimeout(this.timer);const item=this.active;this.active=null;
            const result=C.parse(JSON.stringify({refined:m.refined,translation:m.translation,reading:m.reading}),item.draft,item.source,item.target);
            item.resolve(result?{state:'ready',...result}:{state:m.code||'invalid-output'});
            this._change();this._drain();
          }
        };
        worker.onerror=worker.onmessageerror=()=>{if(this.worker===worker)this._fail('model-error');};
        this._timeout(this.loadTimeout);worker.postMessage({type:'load',mode:this.mode});
      }catch{this._fail('model-error');}
      this._change();return this.loadPromise;
    }
    suggest(draft,source,target){
      if(!C.validInput(draft,source,target))return Promise.resolve({state:'invalid-input'});
      if(!['ready','loading'].includes(this.status))return Promise.resolve({state:this.status});
      if(this.pending.length>=5)return Promise.resolve({state:'busy'});
      return new Promise(resolve=>{
        this.pending.push({id:++this.sequence,draft,source,target,resolve});this._drain();this._change();
      });
    }
    _drain(){
      if(this.status!=='ready'||this.active||!this.pending.length||!this.worker)return;
      const item=this.pending.shift();this.active=item;
      try{this._timeout(this.device==='cpu'?Math.max(this.inferenceTimeout,240000):this.inferenceTimeout);this.worker.postMessage({type:'suggest',id:item.id,draft:item.draft,source:item.source,target:item.target});}
      catch{this._fail('model-error');}
    }
    cancel(){this._fail('off');}
  }
  if(typeof module!=='undefined')module.exports={LocalBlue};
  else {root.LocalBlue=LocalBlue;root.createVtBlue=change=>new LocalBlue({onChange:typeof change==='function'?change:()=>{}});}
})(globalThis);
