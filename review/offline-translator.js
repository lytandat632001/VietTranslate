'use strict';
// The worker is created only after an explicit model-download choice.
class OfflineTranslator {
  constructor({makeWorker=()=>new Worker('offline-worker.js?v=10',{type:'module'}),onChange=()=>{}}={}){
    this.makeWorker=makeWorker;this.onChange=onChange;this.worker=null;this.status='off';this.loaded=0;this.phase='';this.pending=[];this.active=null;this.sequence=0;this.loadPromise=null;this.loadResolve=null;this.idle=null;
  }
  _change(){this.onChange();}
  _finishLoad(ok){if(this.loadResolve){const resolve=this.loadResolve;this.loadResolve=null;resolve(ok);}}
  _timeout(){clearTimeout(this.idle);this.idle=setTimeout(()=>this._fail('timeout'),180000);}
  _fail(state){
    clearTimeout(this.idle);this.worker?.terminate();this.worker=null;this.status=state;
    this._finishLoad(false);
    if(this.active){this.active.resolve({text:'',state});this.active=null;}
    for(const p of this.pending.splice(0))p.resolve({text:'',state});
    this._change();
  }
  prepare(){
    if(this.status==='ready')return Promise.resolve(true);
    if(this.status==='loading')return this.loadPromise;
    this.status='loading';this.loaded=0;this.phase='runtime';
    this.loadPromise=new Promise(resolve=>{this.loadResolve=resolve;});
    try{
      const worker=this.makeWorker();this.worker=worker;
      worker.onmessage=({data:m})=>{
        if(this.worker!==worker)return;
        if(m.type==='phase'){this.phase=m.phase;this._timeout();this._change();}
        if(m.type==='progress'){this.loaded=Math.max(this.loaded,Number(m.loaded)||0);this._timeout();this._change();}
        if(m.type==='ready'){clearTimeout(this.idle);this.status='ready';this._finishLoad(true);this._change();this._drain();}
        if(m.type==='load-error')this._fail(m.code||'model-error');
        if(m.type==='result'&&this.active?.id===m.id){
          clearTimeout(this.idle);const entry=this.active;this.active=null;entry.resolve({text:m.text||'',state:m.text?'ready':m.code||'error'});this._drain();
        }
      };
      worker.onerror=()=>{if(this.worker===worker)this._fail('model-error');};
      worker.onmessageerror=()=>{if(this.worker===worker)this._fail('model-error');};
      this._timeout();worker.postMessage({type:'load'});
    }catch{this._fail('model-error');}
    this._change();return this.loadPromise;
  }
  translate(from,to,text,{key=null,priority=false}={}){
    if(!text.trim())return Promise.resolve({text:'',state:'empty'});
    if(from===to)return Promise.resolve({text,state:'ready'});
    if(!['loading','ready'].includes(this.status))return Promise.resolve({text:'',state:this.status});
    return new Promise(resolve=>{
      // Keep only the newest pending revision of a speech bubble. The active job may finish.
      if(key!==null){const i=this.pending.findIndex(p=>p.key===key);if(i>=0)this.pending.splice(i,1)[0].resolve({text:'',state:'superseded'});}
      const item={id:++this.sequence,from,to,text,key,priority,resolve};
      if(priority){const i=this.pending.findIndex(p=>!p.priority);if(i<0)this.pending.push(item);else this.pending.splice(i,0,item);}else this.pending.push(item);
      this._drain();
    });
  }
  _drain(){
    if(this.status!=='ready'||this.active||!this.pending.length||!this.worker)return;
    const item=this.pending.shift();this.active=item;
    try{this._timeout();this.worker.postMessage({type:'translate',id:item.id,from:item.from,to:item.to,text:item.text});}
    catch{this._fail('model-error');}
  }
  cancel(){this._fail('off');}
}

class TranslationManager {
  constructor({native,offline,onChange=()=>{}}){
    this.native=native;this.offline=offline;this.onChange=onChange;this.mode='native';
  }
  state(from,to){return from===to?'ready':this.mode==='offline'?this.offline.status:this.native.state(from,to);}
  progress(from,to){return this.mode==='offline'?(this.offline.status==='ready'?1:0):this.native.progress(from,to);}
  get supported(){return this.mode==='offline'||this.native.supported;}
  prepare(from,to){return this.mode==='offline'?this.offline.prepare():this.native.prepare(from,to);}
  prepareOffline(){this.mode='offline';this.onChange();return this.offline.prepare();}
  cancelOffline(){this.offline.cancel();this.mode='native';this.onChange();}
  translate(from,to,text,options){return this.mode==='offline'?this.offline.translate(from,to,text,options):this.native.translate(from,to,text);}
}
if(typeof module!=='undefined')module.exports={OfflineTranslator,TranslationManager};
