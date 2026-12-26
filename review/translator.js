'use strict';
// Chrome's on-device Translator. No external API, keys or remote text fallback.
class LocalTranslator {
  constructor({api=globalThis.Translator,onChange=()=>{}}={}) {
    this.api=api;this.onChange=onChange;this.entries=new Map();
  }
  static code(language){return language==='zh-Hans'?'zh':language;}
  key(from,to){return LocalTranslator.code(from)+'>'+LocalTranslator.code(to);}
  get supported(){return !!(this.api?.availability&&this.api?.create);}
  state(from,to){return from===to?'ready':this.entries.get(this.key(from,to))?.state??(this.supported?'off':'unsupported');}
  progress(from,to){return this.entries.get(this.key(from,to))?.progress??0;}
  prepare(from,to) {
    if(from===to)return Promise.resolve(null);
    const key=this.key(from,to), prior=this.entries.get(key);
    if(prior&&['loading','ready'].includes(prior.state))return prior.promise;
    const entry={state:'loading',progress:0,instance:null,promise:null};
    this.entries.set(key,entry);
    const update=(state,progress=entry.progress)=>{entry.state=state;entry.progress=progress;this.onChange(from,to,state,progress);};
    // Start from a user activation; never download a model as a background task.
    entry.promise=(async()=>{
      try {
        if(!this.supported){update('unsupported');return null;}
        const options={sourceLanguage:LocalTranslator.code(from),targetLanguage:LocalTranslator.code(to)};
        const available=await this.api.availability(options);
        if(available==='unavailable'){update('unavailable');return null;}
        entry.instance=await this.api.create({...options,monitor(m){m.addEventListener('downloadprogress',e=>update('loading',Math.min(1,Math.max(0,e.loaded))));}});
        update('ready',1);return entry.instance;
      } catch(e) {
        update(e?.name==='NotAllowedError'?'activation':e?.name==='NotSupportedError'?'unavailable':'error');
        return null;
      }
    })();
    update(entry.state);
    return entry.promise;
  }
  async translate(from,to,text) {
    if(!text.trim())return {text:'',state:'empty'};
    if(from===to)return {text,state:'ready'};
    const entry=this.entries.get(this.key(from,to));
    if(!entry)return {text:'',state:this.state(from,to)};
    const instance=await entry.promise;
    if(!instance)return {text:'',state:entry.state};
    try {
      const translated=await instance.translate(text);
      return typeof translated==='string'&&translated.trim()?{text:translated,state:'ready'}:{text:'',state:'error'};
    }catch(e){return {text:'',state:e?.name==='QuotaExceededError'?'too-long':'error'};}
  }
}
if(typeof module!=='undefined')module.exports=LocalTranslator;
