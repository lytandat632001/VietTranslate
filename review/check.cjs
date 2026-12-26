const assert=require('node:assert/strict'),v=require('./core.js');
const m=new Map();const storage={getItem:k=>m.get(k),setItem:(k,v)=>m.set(k,v)};
let s=v.load(storage);let l=v.newList('IT','zh-Hans','vi');l.words.push(v.newWord('网络','Mạng','wǎngluò'));s.lists.push(l);v.save(storage,s);s=v.load(storage);assert.equal(s.lists.length,1);assert.equal(v.findWords(s.lists[0],'mạng').length,1);assert.equal(v.matchTranslation(s.lists,'zh-Hans','vi','网络').text,'Mạng');assert.equal(v.matchTranslation(s.lists,'vi','zh-Hans','Mạng').reading,'wǎngluò');assert.throws(()=>v.newList('IT','vi','vi'));
let g=new v.SpeechGroups(10000);const a=g.update(0,'你好',false,0);assert.equal(g.update(0,'你好',true,100).id,a.id);assert.equal(g.update(1,'请问',true,101).id,a.id);g.resetResults();assert.equal(g.update(0,'这是什么',true,200).text,'你好 请问 这是什么');const b=g.update(1,'再见',true,10200);assert.notEqual(a.id,b.id);assert.equal(b.text,'再见');assert.equal(g.update(1,'dup',true,10201),null);
const session=v.makeSession('zh-Hans','vi');session.messages.push({text:'draft',interim:true,finalText:''},{text:'你好?',interim:true,finalText:'你好'},{text:'Xin chào'});assert.equal(v.saveSession(s,session),true);v.save(storage,s);s=v.load(storage);assert.equal(s.sessions[0].messages.length,2);assert.equal(s.sessions[0].messages[0].text,'你好');assert.equal(v.saveSession(s,session),true);assert.equal(s.sessions.length,1);
console.log('Dictionary, persistence, final transcript and 10-second grouping checks passed');
let retry=new v.SpeechGroups(10000);retry.update(0,'kept',true,0);retry.update(1,'discard this',false,1);retry.resetResults();assert.equal(retry.update(0,'next',true,2).text,'kept next');
global.window={SpeechRecognition:class {start(){this.onstart();}abort(){this.aborted=true;}}};
const BrowserSpeech=require('./speech.js');let statuses=[],results=[];let mic=new BrowserSpeech({lang:'vi-VN',onStatus:s=>statuses.push(s),onResult:(...r)=>results.push(r)});mic.start();assert(mic.running);assert.equal(statuses.at(-1),'listening');const engine=mic.rec;let result=[{transcript:'Xin chào'}];result.isFinal=true;engine.onresult({resultIndex:0,results:[result]});assert.deepEqual(results,[[0,'Xin chào',true]]);engine.onerror({error:'not-allowed'});assert.equal(mic.running,false);assert.equal(statuses.at(-1),'not-allowed');mic.stop();assert(engine.aborted);assert.equal(statuses.at(-1),'stopped');console.log('Speech adapter mock: start, results, permission error and stop passed');
const LocalTranslator=require('./translator.js');
const {microphoneContext,requestMicrophone}=require('./mic.js');
(async()=>{
 const calls=[];
 const engine={availability:async o=>{calls.push(['availability',o]);return 'downloadable'},create:async o=>{calls.push(['create',o.sourceLanguage,o.targetLanguage]);o.monitor({addEventListener:(name,cb)=>cb({loaded:.5})});return {translate:async text=>'TEST:'+text}}};
 const trans=new LocalTranslator({api:engine});
 assert.equal((await trans.translate('vi','zh-Hans','Câu thử')).state,'off');
 await Promise.all([trans.prepare('vi','zh-Hans'),trans.prepare('zh-Hans','vi')]);
 assert.equal(trans.state('vi','zh-Hans'),'ready');assert.equal(trans.progress('vi','zh-Hans'),1);
 assert(calls.some(x=>x[0]==='create'&&x[1]==='vi'&&x[2]==='zh'));
 assert.equal((await trans.translate('vi','zh-Hans','Câu thử')).text,'TEST:Câu thử');
 await trans.prepare('vi','zh-Hans');assert.equal(calls.filter(c=>c[0]==='create').length,2);
 const unsupported=new LocalTranslator({api:null});await unsupported.prepare('ja','ko');assert.equal((await unsupported.translate('ja','ko','試験')).state,'unsupported');
 const blocked=new LocalTranslator({api:{availability:async()=> 'unavailable',create:async()=>{throw Error('unexpected')}}});await blocked.prepare('ja','ko');assert.equal(blocked.state('ja','ko'),'unavailable');
 let stopped=0;
 const nav={mediaDevices:{getUserMedia:async options=>{assert.equal(options.audio,true);assert.equal(options.video,false);const track={readyState:'live',stop:()=>stopped++};return {getAudioTracks:()=>[track],getTracks:()=>[track]}}}};
 assert.equal(microphoneContext({permissionsPolicy:{allowsFeature:()=>false}},nav,true),'policy-blocked');
 assert.equal(await requestMicrophone(nav,{},true),'granted');assert.equal(stopped,1);
 assert.equal(await requestMicrophone({mediaDevices:{getUserMedia:async()=>{throw {name:'NotAllowedError'}}}},{},true),'not-allowed');
 assert.equal(await requestMicrophone({mediaDevices:{getUserMedia:async()=>{throw {name:'NotReadableError'}}}},{},true),'device-busy');
 console.log('Translator adapter mock: directions, progress, unsupported and cache passed; microphone diagnosis and cleanup passed');
})().catch(e=>{console.error(e);process.exitCode=1});
const {OfflineTranslator,TranslationManager}=require('./offline-translator.js');
(async()=>{
 let workers=[];
 class MockWorker{
  constructor(){this.sent=[];this.terminated=false;workers.push(this);}
  postMessage(x){this.sent.push(x);}
  terminate(){this.terminated=true;}
  receive(data){this.onmessage({data});}
 }
 const offline=new OfflineTranslator({makeWorker:()=>new MockWorker()});
 const manager=new TranslationManager({native:new LocalTranslator({api:null}),offline});
 assert.equal(manager.state('vi','zh-Hans'),'unsupported');
 const load=manager.prepareOffline();const w=workers[0];assert.equal(w.sent[0].type,'load');
 w.receive({type:'progress',loaded:12345678});assert.equal(offline.loaded,12345678);
 const first=manager.translate('vi','zh-Hans','first',{key:'same'});
 const second=manager.translate('vi','zh-Hans','new',{key:'same'});
 assert.equal((await first).state,'superseded');
 w.receive({type:'ready'});assert.equal(await load,true);assert.equal(w.sent.at(-1).text,'new');
 const old=manager.translate('zh-Hans','vi','old',{key:'incoming'});
 const newest=manager.translate('zh-Hans','vi','newest',{key:'incoming'});
 assert.equal((await old).state,'superseded');
 const outgoing=manager.translate('vi','ko','outgoing',{key:'out',priority:true});
 w.receive({type:'result',id:w.sent.at(-1).id,text:'mock output'});
 assert.equal((await second).text,'mock output');
 assert.equal(w.sent.at(-1).text,'outgoing');w.receive({type:'result',id:w.sent.at(-1).id,text:'mock 2'});assert.equal((await outgoing).state,'ready');
 assert.equal(w.sent.at(-1).text,'newest');w.receive({type:'result',id:w.sent.at(-1).id,text:'mock 3'});assert.equal((await newest).text,'mock 3');
 manager.cancelOffline();assert(w.terminated);assert.equal(manager.mode,'native');
 const retry=manager.prepareOffline();workers[1].receive({type:'load-error',code:'model-error'});assert.equal(await retry,false);assert.equal(offline.status,'model-error');
 console.log('Offline translation worker mock: explicit loading, scheduling, latest revision, cancel and error passed.');
})().catch(e=>{console.error(e);process.exitCode=1});

// Verify the compiled Dart formatter, not a separately implemented JS mock.
require('./blue.js');
for(const [input,expected] of [
 ['mai bận ko đi đc','Ngày mai mình bận nên không đi được.'],
 ['chưa hiểu lắm','Mình chưa hiểu lắm.'],
 ['nói chậm chút','Bạn nói chậm hơn một chút được không?'],
 ['chị gửi file cho Minh lúc 15h nha','Chị gửi file cho Minh lúc 15h nha.'],
 ['em gửi file cho chị nha','Em gửi file cho chị nha.'],
 ['tôi không muốn nói chậm','Tôi không muốn nói chậm.'],
 ['tôi học tiếng Trung 3 năm rồi','Tôi học tiếng Trung 3 năm rồi.'],
 ['tôi chưa hiễu lắm','Tôi chưa hiểu lắm.'],
 ['Mai bận không đi được','Mai bận không đi được.']
]){
 const first=Array.from(global.refine(input));
 assert.equal(first[0],expected);
 global.refine('Một câu hoàn toàn khác');
 assert.deepEqual(Array.from(global.refine(input)),first);
}
assert.equal(global.refine('nói chậm chút')[1],'可以说慢一点吗？');
assert.equal(global.refine('tôi học tiếng Trung 3 năm rồi')[1],'');
console.log('Blue: compiled Dart natural draft correction and isolation passed');
const pendingHistory=v.makeSession('zh-Hans','vi');
pendingHistory.messages.push({id:'blue-pending',type:'blue',lang:'vi',text:'Câu dự phòng.',refinementSource:'pending'});
assert(v.saveSession(s,pendingHistory));assert.equal(s.sessions[0].messages[0].refinementSource,'rule');
assert.equal(pendingHistory.messages[0].refinementSource,'pending');
require('../web/blue-ai/check.cjs');
