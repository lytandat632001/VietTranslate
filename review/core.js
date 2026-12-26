(function (root) {
  'use strict';
  const LANG = {
    vi: ['Tiếng Việt', 'vi-VN'], en: ['English', 'en-US'],
    'zh-Hans': ['简体中文 · Giản thể', 'zh-CN'],
    'zh-Hant': ['繁體中文 · Phồn thể', 'zh-TW'],
    ja: ['日本語 · Tiếng Nhật', 'ja-JP'], ko: ['한국어 · Tiếng Hàn', 'ko-KR']
  };
  const id = () => globalThis.crypto?.randomUUID?.() ?? Date.now().toString(36) + Math.random().toString(36).slice(2);
  const empty = () => ({lists: [], sessions: [], settings: {remember:false, blue:true, gap:10, rate:1, source:'zh-Hans', target:'vi', theme:'light'}});
  function load(storage) {
    try {
      const v = JSON.parse(storage.getItem('vietTranslateReview7') || 'null');
      if (!v) return empty();
      return {...empty(), lists:Array.isArray(v.lists)?v.lists:[], sessions:Array.isArray(v.sessions)?v.sessions:[], settings:{...empty().settings,...v.settings}};
    } catch {return empty();}
  }
  function save(storage,state){storage.setItem('vietTranslateReview7',JSON.stringify(state));}
  function newList(name,from,to) {
    if(!name.trim() || !LANG[from] || !LANG[to] || from===to) throw Error('Chọn tên và hai ngôn ngữ khác nhau.');
    return {id:id(),name:name.trim(),from,to,words:[]};
  }
  function newWord(original,translation,reading='',note=''){
    if(!original.trim()||!translation.trim())throw Error('Nhập từ và nghĩa.');
    return {id:id(),original:original.trim(),translation:translation.trim(),reading:reading.trim(),note:note.trim()};
  }
  const searchable=s=>s.toLocaleLowerCase().normalize('NFC');
  function findWords(list,q){return list.words.filter(w=>[w.original,w.translation,w.reading,w.note].some(v=>searchable(v).includes(searchable(q.trim()))));}
  function matchTranslation(lists,from,to,original){
    for(const l of lists){
      const forward=l.from===from&&l.to===to, reverse=l.from===to&&l.to===from;
      if(forward||reverse){const w=l.words.find(w=>searchable(forward?w.original:w.translation)===searchable(original.trim()));if(w)return {text:forward?w.translation:w.original,reading:reverse?w.reading:''};}
    }
    return null;
  }
  function makeSession(source,target,mode='live'){return {id:id(),source,target,mode,createdAt:new Date().toISOString(),messages:[]};}
  function saveSession(state,session){
    if(!session.messages.some(m=>m.text.trim()))return false;
    const saved=JSON.parse(JSON.stringify({...session,messages:session.messages.map(m=>m.interim?{...m,text:m.finalText||'',translation:'',reading:'',interim:false}:m).filter(m=>m.text.trim()).map(m=>m.refinementSource==='pending'?{...m,refinementSource:m.lang==='vi'?'rule':'unchanged',refinementError:'AI chưa hoàn tất'}:m)}));
    if(!saved.messages.length)return false;
    state.sessions=[saved,...state.sessions.filter(s=>s.id!==saved.id)];return true;
  }
  class SpeechGroups {
    constructor(gap=10000){this.gap=gap;this.active=null;this.last=null;this.segmentMap=new Map();this.seq=0;}
    tick(at){if(this.active&&at-this.last>=this.gap)this.close();}
    resetResults(){for(const {group,seq,finished} of this.segmentMap.values())if(!finished)group.parts.delete(seq);this.segmentMap.clear();}
    close(){this.active=null;this.last=null;}
    update(index,text,final,at){
      this.tick(at);
      if(!text.trim())return null;
      let mapped=this.segmentMap.get(index);
      if(mapped?.finished)return null;
      if(!mapped){if(!this.active)this.active={id:id(),parts:new Map()};mapped={group:this.active,finished:false,seq:++this.seq};this.segmentMap.set(index,mapped);}
      const group=mapped.group;group.parts.set(mapped.seq,{text:text.trim(),final});mapped.finished=final;
      if(group===this.active)this.last=at;
      return {id:group.id,text:[...group.parts.entries()].sort((a,b)=>a[0]-b[0]).map(x=>x[1].text).join(' '),finalText:[...group.parts.values()].filter(p=>p.final).map(p=>p.text).join(' '),interim:[...group.parts.values()].some(p=>!p.final)};
    }
    reset(at){this.close();this.resetResults();}
  }
  const api={LANG,id,load,save,newList,newWord,findWords,matchTranslation,makeSession,saveSession,SpeechGroups};
  if(typeof module!=='undefined')module.exports=api;else root.VT=api;
})(globalThis);
