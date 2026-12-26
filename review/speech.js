'use strict';
// Browser speech recognition is separate from grouping, and only starts from an explicit user action.
class BrowserSpeech {
  constructor({lang,onStatus,onResult,onServiceStart,onSpeech}) {
    this.lang=lang;this.onStatus=onStatus;this.onResult=onResult;this.onServiceStart=onServiceStart;this.onSpeech=onSpeech;
    this.Recognition=window.SpeechRecognition||window.webkitSpeechRecognition;
    this.running=false;this.rec=null;this.retry=null;this.failures=0;
  }
  get supported(){return !!this.Recognition;}
  start(){if(!this.supported){this.onStatus('unsupported');return;}if(this.running)return;this.running=true;this.failures=0;this.open();}
  open(){
    if(!this.running)return;
    let r;try{r=new this.Recognition();}catch{this.running=false;this.onStatus('error');return;}
    let silence=false;this.rec=r;r.lang=this.lang;r.continuous=true;r.interimResults=true;r.maxAlternatives=1;
    r.onstart=()=>{if(this.rec!==r||!this.running)return;this.onServiceStart?.();this.onStatus('listening');};
    r.onspeechstart=()=>{if(this.rec===r&&this.running)this.onSpeech?.();};
    r.onresult=e=>{if(this.rec!==r||!this.running)return;this.failures=0;for(let i=e.resultIndex;i<e.results.length;i++){const item=e.results[i];this.onResult(i,item[0].transcript,item.isFinal);}};
    r.onerror=e=>{if(this.rec!==r||!this.running)return;const code=e.error||'error';if(code==='no-speech'){silence=true;this.failures=0;this.onStatus('waiting');return;}this.running=false;this.onStatus(code);};
    r.onend=()=>{if(this.rec!==r)return;this.rec=null;if(!this.running)return;if(!silence&&++this.failures>5){this.running=false;this.onStatus('stopped');return;}this.onStatus('waiting');this.retry=setTimeout(()=>this.open(),350);};
    this.onStatus('starting');
    try{r.start();}catch(e){this.running=false;this.rec=null;this.onStatus(e.name==='NotAllowedError'?'not-allowed':'error');}
  }
  stop(){this.running=false;clearTimeout(this.retry);const r=this.rec;this.rec=null;try{r?.abort();}catch{}this.onStatus('stopped');}
}
if(typeof module!=='undefined')module.exports=BrowserSpeech;
