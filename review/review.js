'use strict';
const {LANG,id,load,save,newList,newWord,findWords,matchTranslation,makeSession,saveSession,SpeechGroups}=VT;
let storageOk=true;let browserStorage;try{browserStorage=localStorage;}catch{storageOk=false;}let db=load(browserStorage),page='home',currentList=null,session=null,recognizer=null,groups=null,status='stopped',sampleTimer=null,sampleIndex=0,paused=false,lastTick=Date.now(),toastTimer;
let micRequest=0;
const translationTimers=new WeakMap(),translationVersions=new WeakMap();
const independentUrl='https://lytandat632001.github.io/VietTranslate/review/';
const blueModel=typeof LocalBlue==='function'?new LocalBlue({onChange:()=>updateBlueControls()}):null;
const nativeTranslator=new LocalTranslator({onChange:()=>updateTranslationBar()});
const offlineTranslator=new OfflineTranslator({onChange:()=>updateTranslationBar()});
const translator=new TranslationManager({native:nativeTranslator,offline:offlineTranslator,onChange:()=>updateTranslationBar()});
const translationNames={off:'Chưa bật dịch tự động',unsupported:'Trình duyệt chưa hỗ trợ dịch trên thiết bị',unavailable:'Cặp ngôn ngữ hoặc thiết bị chưa hỗ trợ',loading:'Đang tải mô hình dịch…',activation:'Cần nhấn bật dịch lại',error:'Lỗi dịch · thử lại',ready:'Dịch trên thiết bị đang sẵn sàng','too-long':'Văn bản quá dài','model-error':'Không tải hoặc chạy được mô hình dịch','storage':'Không đủ bộ nhớ lưu mô hình','timeout':'Quá thời gian tải hoặc xử lý',superseded:'Đang cập nhật bản dịch'};
const blueErrors={unsupported:'Thiết bị/trình duyệt chưa hỗ trợ chế độ đã chọn',storage:'Không đủ bộ nhớ lưu mô hình','model-unavailable':'Không tìm thấy phiên bản mô hình phù hợp','model-error':'Không tải hoặc chạy được Qwen','self-test-failed':'Mô hình chưa vượt qua kiểm thử','cpu-correction-failed':'AI chưa sửa được câu kiểm tra','cpu-translation-failed':'AI chưa dịch được câu kiểm tra',timeout:'Quá thời gian tải hoặc xử lý','invalid-output':'AI chưa tạo được đề xuất hợp lệ','invalid-input':'Câu quá dài hoặc cặp ngôn ngữ chưa hỗ trợ',busy:'Blue đang xử lý nhiều câu','inference-error':'Qwen không xử lý được câu',off:'AI đã tắt'};
function blueStatus(){
 if(!db.settings.blue)return 'Đã tắt tự tinh chỉnh';
 if(!blueModel?.supported)return 'Không hỗ trợ AI cục bộ · dùng quy tắc';
 const state=blueModel.status;
 const device=blueModel.device==='cpu'?'CPU':'GPU';
 if(state==='ready')return 'Qwen3 · '+device+' · '+(blueModel.busy?'Đang tinh chỉnh':'Sẵn sàng');
 if(state==='loading')return blueModel.phase==='checking'?'Đang kiểm tra thiết bị…':blueModel.phase==='runtime'?'Đang tải thư viện '+device+'…':blueModel.phase==='testing'?'Đang kiểm thử AI ('+device+')…':'Đang tải Qwen3 ('+device+') · '+Math.round(blueModel.progress*100)+'%';
 return state==='off'?'Chưa tải AI · dùng quy tắc':(blueErrors[state]||'AI chưa sẵn sàng')+' · dùng quy tắc';
}
function updateBlueControls(){
 document.querySelectorAll('[data-blue-status]').forEach(el=>{el.textContent=blueStatus();});
 document.querySelectorAll('[data-blue-control]').forEach(el=>{
  const state=blueModel?.status;
  el.disabled=!db.settings.blue;
  el.dataset.action=state==='loading'||state==='ready'?'blue-stop':'blue-download';
  el.textContent=state==='loading'?'Hủy tải':state==='ready'?'Tắt AI':!blueModel?.supported?'Kiểm tra':state==='off'||!state?'Tải Blue AI':'Thử lại';
 });
}
function blueControl(){
 return '<div class="translation-bar blue-control"><small data-blue-status role="status"></small><button type="button" class="secondary" data-blue-control data-action="blue-download">Tải Blue AI</button></div>';
}
function blueDownload(){
 if(!db.settings.blue)return;
 if(!blueModel?.supported){
  dialog('Blue AI chưa khả dụng','<p>Trang hoặc thiết bị này chưa hỗ trợ WebAssembly/Web Worker cần cho AI cục bộ.</p><p>Blue vẫn dùng quy tắc tiếng Việt và bộ dịch hiện có.</p>',()=>{},'Đã hiểu');return;
 }
 const retry=blueModel.device==='gpu'&&!['off','ready'].includes(blueModel.status);
 dialog('Tải Blue AI · Qwen3','<p>Blue sửa câu vừa gửi, dịch sang ngôn ngữ đối phương và đề xuất phiên âm nếu có thể.</p><label>Chế độ xử lý<select name="mode"><option value="auto" '+(!retry?'selected':'')+'>Tự động · GPU nếu có, CPU nếu không</option><option value="cpu" '+(retry?'selected':'')+'>CPU · không cần WebGPU</option><option value="gpu">GPU · cần WebGPU</option></select></label><div class="notice"><b>GPU: khoảng 1 GB · CPU: khoảng 650 MB</b><p>Chế độ CPU có thể chậm hơn và đề xuất kém chính xác hơn. Cần đủ RAM/dung lượng, có thể hủy bất cứ lúc nào.</p></div><p class="meta">Tải thư viện và trọng số công khai từ CDN/Hugging Face/GitHub. Câu chat chỉ xử lý trên thiết bị. Không API Key, không phí theo tin nhắn.</p>',data=>{void loadBlue(data.get('mode'))},'Tải Blue AI');
}
async function loadBlue(mode){
 if(!blueModel)return;
 const ok=await blueModel.prepare(mode);
 if(ok)notify('Blue AI đã sẵn sàng.');
 else if(blueModel.status!=='off')notify(blueErrors[blueModel.status]||'Không thể tải Blue AI.');
 updateBlueControls();
}
function settleBlue(owner,m,result,{translate=true}={}){
 if(m.refinementSource!=='pending')return;
 if(result?.state==='ready'){
  m.text=result.refined;m.translation=result.translation;m.reading=result.reading;
  m.refinementSource='ai';m.translationSource='blue-ai';m.translationState='ready';
  const dict=matchTranslation(db.lists,m.lang,m.other,m.text);
  if(dict){m.translation=dict.text;m.reading=dict.reading||'';m.translationSource='dictionary';}
 }else{
  m.refinementSource=m.lang==='vi'?'rule':'unchanged';
  m.refinementError=blueErrors[result?.state]||'AI chưa xử lý được';
  if(translate)translateMessage(owner,m,{immediate:true});
 }
}
function stopBlue(){
 if(session)for(const m of session.messages)if(m.refinementSource==='pending')settleBlue(session,m,{state:'off'});
 blueModel?.cancel();redrawLog();autoSave();
 if(session&&db.sessions.some(s=>s.id===session.id)&&saveSession(db,session))persist();
}
function translatePairState(owner){
 const states=[translator.state(owner.target,owner.source),translator.state(owner.source,owner.target)];
 if(states.every(s=>s==='ready'))return 'ready';
 if(states.includes('loading'))return 'loading';
 if(states.includes('off'))return 'off';
 if(states.includes('ready'))return 'partial';
 return states[0];
}
function engineStatus(owner){
 if(translator.mode==='offline'){
  const state=offlineTranslator.status;
  if(state==='loading'){
    return offlineTranslator.phase==='runtime'?'Đang tải thư viện dịch…':offlineTranslator.phase==='testing'?'Đang kiểm tra mô hình dịch…':'Đang tải mô hình · '+Math.round(offlineTranslator.loaded/1000000)+' MB';
  }
  if(state==='ready')return 'Bộ dịch riêng · sẵn sàng';
  return translationNames[state]||translationNames.error;
 }
 if(!owner)return nativeTranslator.supported?'Dịch Chrome nếu có':'Chrome không hỗ trợ · dùng bộ dịch riêng';
 const state=translatePairState(owner),progress=Math.round((translator.progress(owner.target,owner.source)+translator.progress(owner.source,owner.target))*50);
 return state==='partial'?'Dịch Chrome mới sẵn sàng một chiều':state==='loading'?'Đang tải gói dịch Chrome… '+progress+'%':translationNames[state]||translationNames.error;
}
function updateTranslationBar(){
 const textEngine=$('#trEngine');if(textEngine)textEngine.textContent=engineStatus(null);
 const statusEl=$('#translationStatus'),button=$('#translationControl');
 if(!statusEl||!button||!session)return;
 const state=translatePairState(session);
 statusEl.textContent=engineStatus(session);
 button.disabled=state==='ready'||(state==='loading'&&translator.mode==='native');
 if(state==='ready'){button.textContent='Đã bật';button.dataset.action='enable-translation';}
 else if(state==='loading'&&translator.mode==='offline'){button.textContent='Hủy tải';button.dataset.action='cancel-offline';}
 else if(state==='loading'){button.textContent='Đang tải';button.dataset.action='enable-translation';}
 else if(state==='off'&&translator.mode==='native'&&nativeTranslator.supported){button.textContent='Bật dịch tự động';button.dataset.action='enable-translation';}
 else{button.textContent='Dùng bộ dịch riêng';button.dataset.action='offline-download';}
 button.title='Dịch trên thiết bị; không tự gửi câu chat đến dịch vụ bên ngoài.';
}
function offlineDownload(){
 dialog('Tải bộ dịch riêng','<p>Chrome không hỗ trợ? Dùng mô hình M2M100 chạy ngay trong trình duyệt, không cần API trả phí.</p><div class="notice"><b>Khoảng 650–700 MB</b> tải lần đầu. Nên dùng Wi-Fi và máy có đủ RAM/dung lượng. Trình duyệt có thể không lưu được mô hình lâu dài.</div><p class="meta">Tải thư viện từ jsDelivr và mô hình công khai từ Hugging Face. Văn bản được xử lý tại máy, không gửi làm yêu cầu dịch lên máy chủ. Có thể hủy tải bất cứ lúc nào.</p>',()=>{void enableOffline()},'Tải mô hình');
}
async function enableOffline(){
 const owner=session;
 const ready=await translator.prepareOffline();
 if(ready&&session===owner&&owner){
  for(const m of owner.messages)if(m.type!=='me'&&m.translationSource!=='sample'&&!m.translation)translateMessage(owner,m,{immediate:true});
  redrawLog();
 }
 updateTranslationBar();
 if(ready)notify('Bộ dịch riêng đã sẵn sàng.');
 else if(offlineTranslator.status!=='off')notify(translationNames[offlineTranslator.status]||'Không thể tải bộ dịch riêng.');
}
function translateMessage(owner,m,{immediate=false}={}){
 if(!owner||!m?.text?.trim()||!m.other||!m.lang||m.refinementSource==='pending')return;
 const old=translationTimers.get(m);if(old)clearTimeout(old);
 const text=m.text,version=(translationVersions.get(m)||0)+1;translationVersions.set(m,version);
 const dict=matchTranslation(db.lists,m.lang,m.other,text);
 if(dict){m.translation=dict.text;m.reading=dict.reading||'';m.translationState='ready';m.translationSource='dictionary';return;}
 if(['sample','blue-ai'].includes(m.translationSource)&&m.translation)return;
 const state=translator.state(m.lang,m.other);
 m.translation='';m.reading='';m.translationSource='';
 m.translationState=state;
 if(!['loading','ready'].includes(state))return;
 m.translationState='loading';
 const run=async()=>{
   const result=await translator.translate(m.lang,m.other,text,{key:m.id,priority:m.type!=='peer'});
   if(session!==owner||translationVersions.get(m)!==version||m.text!==text||!owner.messages.includes(m))return;
   m.translation=result.text;m.translationState=result.state;m.translationSource=result.text?'local':'';
   redrawLog();autoSave();
   if(db.sessions.some(s=>s.id===owner.id)&&saveSession(db,owner))persist();
 };
 if(immediate)void run();else translationTimers.set(m,setTimeout(run,translator.mode==='offline'?1100:350));
}
async function enableTranslation(){
 if(!session)return;
 const owner=session;
 db.settings.localTranslate=true;persist();
 const a=translator.prepare(owner.target,owner.source),b=translator.prepare(owner.source,owner.target);
 updateTranslationBar();
 await Promise.all([a,b]);
 if(session!==owner)return;
 for(const m of owner.messages)if(m.type!=='me'&&m.translationSource!=='sample'&&!m.translation)translateMessage(owner,m,{immediate:true});
 updateTranslationBar();redrawLog();
}
const $=s=>document.querySelector(s);
const icons={home:'M3 10 12 3l9 7v10h-7v-6h-4v6H3Z',history:'M3 12a9 9 0 1 0 3-7L3 8m0-5v5h5M12 7v5l4 2',book:'M3 5h7a2 2 0 0 1 2 2v14a4 4 0 0 0-4-3H3ZM21 5h-7a2 2 0 0 0-2 2v14a4 4 0 0 1 4-3h5Z',settings:'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8ZM10 3h4l1 3 3 1 3 2-1 3 1 3-3 2-3 1-1 3h-4l-1-3-3-1-3-2 1-3-1-3 3-2 3-1Z',back:'M20 12H4m7-7-7 7 7 7',plus:'M12 5v14M5 12h14',mic:'M9 5a3 3 0 0 1 6 0v6a3 3 0 0 1-6 0ZM5 10a7 7 0 0 0 14 0M12 17v5',pause:'M8 5v14M16 5v14',play:'M6 4l13 8-13 8Z',stop:'M6 6h12v12H6Z',send:'M3 10 21 3l-7 18-3-8-8-3ZM11 13 21 3',volume:'M3 9h4l5-4v14l-5-4H3ZM16 8q4 4 0 8M19 5q7 7 0 14',spark:'M12 2l2.5 7.5L22 12l-7.5 2.5L12 22l-2.5-7.5L2 12l7.5-2.5Z',translate:'M3 6h12M9 3v3M5 9q2 5 8 9M12 8q-3 6-9 9m12 4 3-9 3 9m-5-3h4',edit:'M4 16l12-12 4 4L8 20H4ZM14 6l4 4',trash:'M4 7h16m-14 0 1 14h10l1-14M9 7V4h6v3M10 10v7m4-7v7',chevron:'m9 5 7 7-7 7',moon:'M21 12a9 9 0 1 1-9-9 9 9 0 0 0 9 9Z',save:'M5 3h14v18l-7-5-7 5Z',file:'M5 3h9l5 5v13H5Zm9 0v6h5M8 13h8m-8 4h8',check:'m5 12 4 4 10-10',search:'M10 3a7 7 0 1 0 0 14 7 7 0 0 0 0-14Zm5 12 6 6',wave:'M3 10v4m4-8v12m5-16v20m5-16v12m4-8v4'};
function icon(k){return '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+icons[k]+'"/></svg>'}
function esc(s){return String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));}
function btn(k,label,action,cls='icon'){return '<button type="button" class="'+cls+'" data-action="'+esc(action)+'" aria-label="'+esc(label)+'" title="'+esc(label)+'">'+icon(k)+(cls==='icon'?'':' '+esc(label))+'</button>'}
function notify(v){clearTimeout(toastTimer);let t=$('#toast');t.textContent=v;t.hidden=false;toastTimer=setTimeout(()=>t.hidden=true,3500)}
function persist(){try{save(browserStorage,db);storageOk=true;return true;}catch{storageOk=false;notify('Không thể lưu vào trình duyệt. Hãy kiểm tra quyền bộ nhớ.');return false;}}
function opts(value){return Object.entries(LANG).map(([k,l])=>'<option value="'+k+'"'+(value===k?' selected':'')+'>'+esc(l[0])+'</option>').join('')}
function pair(a,b){return esc(LANG[a]?.[0]??a)+' → '+esc(LANG[b]?.[0]??b)}
const date=d=>new Date(d).toLocaleString('vi-VN',{day:'2-digit',month:'2-digit',hour:'2-digit',minute:'2-digit'});
const time=d=>new Date(d).toLocaleTimeString('vi-VN',{hour:'2-digit',minute:'2-digit'});
function dialog(title,html,onSubmit,submit='Lưu',afterOpen){
 const d=$('#dialog');if(d.open)d.close();
 $('#dialogContent').innerHTML='<form id="modalForm" class="stack"><h2>'+esc(title)+'</h2>'+html+'<div class="form-error" id="formError" role="alert"></div><div class="dialog-actions"><button type="button" data-action="cancel">Hủy</button><button class="primary" type="submit">'+esc(submit)+'</button></div></form>';
 $('#modalForm').onsubmit=e=>{e.preventDefault();try{onSubmit(new FormData(e.target));d.close();}catch(err){$('#formError').textContent=err.message;}};
 d.showModal();afterOpen?.(d);
}
function confirmDelete(title,onConfirm){dialog(title,'<p class="muted">Dữ liệu này sẽ bị xóa khỏi trình duyệt.</p>',()=>{onConfirm();},'Xóa');}
function theme(){document.body.classList.toggle('dark',db.settings.theme==='dark'||(db.settings.theme==='system'&&matchMedia('(prefers-color-scheme: dark)').matches));}
matchMedia('(prefers-color-scheme: dark)').addEventListener?.('change',theme);
function header(title,sub='',back=null,extra=''){ $('#header').innerHTML='<div class="row">'+(back?btn('back','Quay lại',back):'<span class="brandicon">'+icon('translate')+'</span>')+'<div class="grow"><h1>'+esc(title)+'</h1>'+(sub?'<small>'+esc(sub)+'</small>':'')+'</div>'+extra+'</div>'; }
function nav(){let tabs=[['home','Trang chủ','home'],['history','Lịch sử','history'],['book','Từ điển','dictionary'],['settings','Cài đặt','settings']];$('#nav').innerHTML=tabs.map(([i,t,p])=>'<button data-action="'+p+'" class="'+(page===p?'active':'')+'" aria-label="'+t+'" '+(page===p?'aria-current="page"':'')+'>'+icon(i)+'<span>'+t+'</span></button>').join('');}
function show(p){
 if(session&&page==='chat'&&p!=='chat'){endChat();}
 page=p;theme();$('#app').classList.toggle('in-chat',page==='chat');nav();
 if(p==='home')home();else if(p==='history')history();else if(p==='dictionary')dictionary();else if(p==='settings')settings();else if(p==='chat')chat();else if(p==='translate')translate();
}
function home(){
 header('Viet Translate','Bản xem thử Web',null,btn('moon','Chuyển giao diện','theme'));
 $('#content').innerHTML='<div class="stack"><article class="card"><div class="row"><span class="brandicon">'+icon('wave')+'</span><h2>Phiên dịch trực tiếp</h2></div><div class="divider"></div><div class="language-line row">'+icon('mic')+'<label class="grow">Ngôn ngữ đối phương<select id="source">'+opts(db.settings.source)+'</select></label></div><div class="divider"></div><div class="language-line row">'+icon('translate')+'<label class="grow">Ngôn ngữ của tôi<select id="target">'+opts(db.settings.target)+'</select></label></div><div class="divider"></div><button type="button" class="primary full" data-action="begin">'+icon('mic')+' Bắt đầu</button></article><article class="card"><div class="row"><span class="brandicon">'+icon('spark')+'</span><div class="grow"><h3>Blue AI</h3><small>Tự sửa câu trả lời</small></div><input class="switch" id="blue" aria-label="Blue AI" type="checkbox" '+(db.settings.blue?'checked':'')+'></div>'+blueControl()+'</article><article class="card tools"><button data-action="translate">'+icon('file')+' Dịch văn bản</button><button data-action="dictionary">'+icon('book')+' Từ điển</button></article><button class="outline full" data-action="demo">Hội thoại mẫu · Trung–Việt</button><p class="meta">Micro thu lời nói qua loa ngoài. Dịch tự động trên thiết bị nếu trình duyệt hỗ trợ, hoặc tra từ điển cá nhân.</p></div>';
 if(microphoneContext()==='policy-blocked'||window.self!==window.top){
  $('#content .stack').insertAdjacentHTML('afterbegin','<article class="card stack"><h3>Microphone trong khung xem trước bị chặn</h3><p class="meta">Mở bản Web độc lập trong Chrome trên thiết bị của bạn. Quyền micro vẫn do trình duyệt và hệ điều hành kiểm soát.</p><a class="standalone" href="'+independentUrl+'" target="_blank" rel="noopener">Mở Viet Translate độc lập</a><small>'+independentUrl+'</small></article>');
 }
 $('#source').onchange=e=>{db.settings.source=e.target.value;persist();};$('#target').onchange=e=>{db.settings.target=e.target.value;persist();};$('#blue').onchange=e=>{db.settings.blue=e.target.checked;if(!db.settings.blue)stopBlue();persist();updateBlueControls();};updateBlueControls();
}
function settings(){
 header('Cài đặt','', 'home');
 $('#content').innerHTML='<div class="stack"><h3 class="title-section">Giao diện</h3><div class="card row"><label class="grow">Chế độ màu</label><select id="themeSelect" style="width:140px">'+[['light','Sáng'],['dark','Tối'],['system','Hệ thống']].map(([v,n])=>'<option value="'+v+'" '+(db.settings.theme===v?'selected':'')+'>'+n+'</option>').join('')+'</select></div><h3>Phiên dịch và âm thanh</h3><div class="card"><label>Khoảng lặng tạo tin nhắn <strong id="gapVal">'+db.settings.gap+' giây</strong><input id="gap" style="width:100%" type="range" min="2" max="20" step="1" value="'+db.settings.gap+'"></label></div><div class="card"><label>Tốc độ phát âm <strong id="rateVal">'+db.settings.rate+'×</strong><input id="rate" style="width:100%" type="range" min=".5" max="2" step=".1" value="'+db.settings.rate+'"></label></div><div class="card"><h3>Blue AI · Qwen3</h3><small>Xử lý tại thiết bị, không API Key. GPU hoặc CPU. Không gửi nội dung chat ra ngoài.</small>'+blueControl()+'</div><h3>Quyền riêng tư</h3><div class="card row"><div class="grow"><h3>Tự động lưu lịch sử cục bộ</h3><small>Chỉ lưu văn bản trên trình duyệt này</small></div><input class="switch" type="checkbox" id="remember" aria-label="Tự động lưu lịch sử" '+(db.settings.remember?'checked':'')+'></div><p class="meta">Micro dùng dịch vụ nhận diện của trình duyệt, có thể gửi âm thanh cho nhà cung cấp trình duyệt khi bạn bật. Viet Translate không lưu audio. Từ điển và lịch sử đã lưu tồn tại trên thiết bị này đến khi bạn xóa chúng.</p></div>';
 $('#themeSelect').onchange=e=>{db.settings.theme=e.target.value;theme();persist();};$('#gap').oninput=e=>{db.settings.gap=Number(e.target.value);$('#gapVal').textContent=e.target.value+' giây';persist();};$('#rate').oninput=e=>{db.settings.rate=Number(e.target.value);$('#rateVal').textContent=e.target.value+'×';persist();};$('#remember').onchange=e=>{db.settings.remember=e.target.checked;persist();};updateBlueControls();
}
function dictionaries(){return db.lists;}
function dictionary(){
 const l=db.lists.find(x=>x.id===currentList);
 if(l){words(l);return;}
 header('Từ điển','Bộ sưu tập của tôi','home',btn('plus','Tạo danh sách','new-list'));
 $('#content').innerHTML='<div class="stack"><button class="primary full" data-action="new-list">'+icon('plus')+' Tạo danh sách từ điển</button><label>Tìm danh sách<input id="listSearch" type="search" placeholder="Tên danh sách hoặc ngôn ngữ"></label><div class="stack" id="lists"></div></div>';
 const render=()=>{const q=$('#listSearch').value.toLowerCase().trim(), matching=dictionaries().filter(x=>(x.name+' '+pair(x.from,x.to)).toLowerCase().includes(q));$('#lists').innerHTML=matching.map(l=>'<button class="card list-card" data-action="list:'+esc(l.id)+'"><span class="brandicon">'+icon('book')+'</span><span class="grow"><h3>'+esc(l.name)+'</h3><small>'+pair(l.from,l.to)+' · '+l.words.length+' từ</small></span>'+icon('chevron')+'</button>').join('')||'<div class="card empty">'+icon('book')+'<h3>'+ (q?'Không tìm thấy danh sách':'Chưa có danh sách')+'</h3><p>'+ (q?'Thử từ khóa khác.':'Tạo danh sách riêng theo ngôn ngữ bạn muốn học.')+'</p></div>';};$('#listSearch').oninput=render;render();
}
function listDialog(l){
 dialog(l?'Chỉnh sửa danh sách':'Tạo danh sách từ điển','<label>Tên danh sách<input name="name" required maxlength="80" placeholder="VD: Tiếng Trung công việc" value="'+esc(l?.name??'')+'"></label><label>Ngôn ngữ gốc<select name="from" '+(l?.words.length?'disabled':'')+'>'+opts(l?.from??db.settings.source)+'</select></label><label>Ngôn ngữ bản dịch<select name="to" '+(l?.words.length?'disabled':'')+'>'+opts(l?.to??db.settings.target)+'</select></label>'+(l?.words.length?'<small>Danh sách đã có từ. Giữ nguyên cặp ngôn ngữ để tránh đổi nhầm nghĩa.</small>':''),(f)=>{
 const x=newList(String(f.get('name')),String(l?.words.length?l.from:f.get('from')),String(l?.words.length?l.to:f.get('to')));
 if(l){l.name=x.name;l.from=x.from;l.to=x.to;}else{db.lists.unshift(x);currentList=x.id;}persist();show('dictionary');
 });
}
function words(l){
 header(l.name,LANG[l.from][0]+' → '+LANG[l.to][0]+' · '+l.words.length+' từ','dictionary-root',btn('edit','Sửa danh sách','edit-list'));
 $('#content').innerHTML='<div class="stack"><button class="primary full" data-action="new-word">'+icon('plus')+' Thêm từ vựng</button><label>Tìm từ trong danh sách<input id="wordSearch" type="search" placeholder="Từ, nghĩa, phiên âm"></label><div id="words" class="stack"></div><button class="danger full outline" data-action="delete-list">'+icon('trash')+' Xóa danh sách</button></div>';
 const render=()=>{$('#words').innerHTML=findWords(l,$('#wordSearch').value).map(w=>'<article class="card word"><div class="row"><strong class="original grow">'+esc(w.original)+'</strong>'+btn('volume','Nghe từ gốc','speak-from:'+w.id)+'</div>'+(w.reading?'<div class="reading">'+esc(w.reading)+'</div>':'')+'<div class="divider"></div><div class="row"><div class="grow">'+esc(w.translation)+'</div>'+btn('volume','Nghe bản dịch','speak-to:'+w.id)+'</div>'+(w.note?'<p class="meta">'+esc(w.note)+'</p>':'')+'<div class="word-actions">'+btn('edit','Chỉnh sửa','edit-word:'+w.id)+btn('trash','Xóa','delete-word:'+w.id)+'</div></article>').join('')||'<div class="card empty"><h3>Không có từ vựng</h3><p>Thêm từ mới hoặc thay đổi từ khóa.</p></div>';};$('#wordSearch').oninput=render;render();
}
function wordDialog(l,w,initial={}){
 dialog(w?'Chỉnh sửa từ vựng':'Thêm từ vựng','<label>'+esc(LANG[l.from][0])+'<input name="original" required maxlength="300" value="'+esc(w?.original??initial.original??'')+'" placeholder="Từ hoặc cụm từ"></label><label>'+esc(LANG[l.to][0])+'<input name="translation" required maxlength="300" value="'+esc(w?.translation??initial.translation??'')+'" placeholder="Nghĩa của từ"></label><label>Phiên âm (tùy chọn)<input name="reading" maxlength="300" value="'+esc(w?.reading??'')+'"></label><label>Ghi chú (tùy chọn)<textarea name="note" rows="2" maxlength="500">'+esc(w?.note??'')+'</textarea></label>',f=>{const x=newWord(...['original','translation','reading','note'].map(k=>String(f.get(k)??'')));if(w){Object.assign(w,{...x,id:w.id});}else l.words.unshift(x);persist();notify('Đã thêm vào '+l.name);if(page==='dictionary')dictionary();});
}
function saveWordFrom(m){
 const lang=m.lang||session.source,other=lang===session.target?session.source:session.target;const compatible=db.lists.filter(l=>(l.from===lang&&l.to===other)||(l.to===lang&&l.from===other));
 if(!compatible.length){notify('Tạo danh sách từ điển với cặp ngôn ngữ này trước.');return;}
 dialog('Lưu vào từ điển','<label>Danh sách<select name="list">'+compatible.map(l=>'<option value="'+l.id+'">'+esc(l.name)+' · '+pair(l.from,l.to)+'</option>').join('')+'</select></label><label>Từ hoặc câu gốc<textarea name="original" rows="2" required>'+esc(m.text)+'</textarea></label><label>Bản dịch<input name="translation" value="'+esc(m.translation??'')+'" required placeholder="Nhập nghĩa chính xác"></label>',f=>{const l=compatible.find(x=>x.id===f.get('list'));let a=String(f.get('original')),b=String(f.get('translation'));if(l.from!==lang)[a,b]=[b,a];l.words.unshift(newWord(a,b));persist();notify('Đã lưu vào '+l.name);});
}
function history(){
 header('Lịch sử','Các cuộc hội thoại đã lưu','home');
 $('#content').innerHTML='<div class="stack"><label>Tìm cuộc hội thoại<input id="historySearch" type="search" placeholder="Tìm theo nội dung"></label><div id="sessions" class="stack"></div><p class="meta">Lưu cục bộ, không đồng bộ đám mây. Bạn có thể lưu thủ công trong cuộc hội thoại hoặc bật tự động lưu trong Cài đặt.</p></div>';
 const render=()=>{const q=$('#historySearch').value.toLowerCase();$('#sessions').innerHTML=db.sessions.filter(s=>s.messages.some(m=>m.text.toLowerCase().includes(q))).map(s=>'<article class="card row"><button class="list-card grow" data-action="session:'+esc(s.id)+'" style="padding:0"><span class="brandicon">'+icon('history')+'</span><span class="grow"><h3>'+pair(s.source,s.target)+'</h3><small>'+date(s.createdAt)+' · '+s.messages.length+' tin'+(s.mode==='demo'?' · Mẫu':'')+'</small><p class="meta">'+esc(s.messages[0]?.text.slice(0,70)??'')+'</p></span>'+icon('chevron')+'</button>'+btn('trash','Xóa cuộc hội thoại','delete-session:'+s.id)+'</article>').join('')||'<div class="card empty">'+icon('history')+'<h3>Chưa có cuộc hội thoại</h3><p>Bắt đầu phiên dịch và nhấn lưu để xem lại sau.</p><button class="secondary" data-action="home">Bắt đầu</button></div>';};
 $('#historySearch').oninput=render;render();
}
function detail(s){header('Chi tiết hội thoại',date(s.createdAt),'history');$('#content').innerHTML='<div class="stack"><div class="card"><h3>'+pair(s.source,s.target)+'</h3><small>'+s.messages.length+' tin nhắn'+(s.mode==='demo'?' · Hội thoại mẫu':'')+'</small></div><div id="detailLog">'+s.messages.map(m=>bubble(m,false)).join('')+'</div></div>';}
function translate(){
 header('Dịch văn bản','Dịch trên thiết bị hoặc tra từ điển','home');
 $('#content').innerHTML='<div class="stack"><div class="card stack"><div class="grid"><label>Ngôn ngữ gốc<select id="trFrom">'+opts(db.settings.source)+'</select></label><label>Bản dịch<select id="trTo">'+opts(db.settings.target)+'</select></label></div><textarea id="trText" maxlength="2000" rows="5" placeholder="Nhập từ hoặc câu"></textarea><button class="primary full" id="trBtn">Dịch</button><div id="trEngine" role="status" class="meta"></div><div class="row"><button class="outline grow" data-action="offline-download">Dùng bộ dịch riêng</button><button class="small" data-action="cancel-offline">Hủy tải</button></div><div id="trOut" role="status" class="notice">Dùng từ điển cá nhân hoặc tải mô hình dịch trên thiết bị khi bạn nhấn Dịch. Không gửi văn bản đến API bên ngoài.</div></div></div>';
 updateTranslationBar();$('#trBtn').onclick=async()=>{
  const from=$('#trFrom').value,to=$('#trTo').value,text=$('#trText').value.trim(),out=$('#trOut'),button=$('#trBtn');
  if(!text){out.textContent='Nhập nội dung cần dịch.';return;}
  const found=matchTranslation(db.lists,from,to,text);if(found){out.textContent=found.text;return;}
  button.disabled=true;out.textContent='Đang chuẩn bị dịch trên thiết bị…';
  try{await translator.prepare(from,to);const r=await translator.translate(from,to,text);if(page==='translate'&&out.isConnected)out.textContent=r.text||translationNames[r.state]||'Chưa dịch được.';}
  finally{if(button.isConnected)button.disabled=false;}
 };
}
const questions=[['你学汉语多久了？','Bạn học tiếng Trung bao lâu rồi?'],['你觉得汉语难学吗？','Bạn thấy tiếng Trung có khó học không?'],['没关系，我们可以慢慢说。','Không sao, chúng ta có thể nói chuyện từ từ.'],['你想练习什么？','Bạn muốn luyện tập gì?'],['我们明天再练习吧。','Ngày mai chúng ta luyện tiếp nhé.']];
function begin(mode='live'){
 if(mode==='live'&&db.settings.source===db.settings.target){notify('Hãy chọn hai ngôn ngữ khác nhau.');return;}
 session=makeSession(mode==='demo'?'zh-Hans':db.settings.source,mode==='demo'?'vi':db.settings.target,mode);
 groups=new SpeechGroups(db.settings.gap*1000);
 status='stopped';paused=false;sampleIndex=0;lastTick=Date.now();
 if(mode==='demo'){addSample();sampleTimer=setInterval(()=>{if(!paused&&sampleIndex<questions.length&&Date.now()-lastTick>=db.settings.gap*1000){addSample();lastTick=Date.now();}updateStatus();},250);}
 show('chat');
 if(db.settings.localTranslate&&translator.mode==='native'&&navigator.userActivation?.isActive)void enableTranslation();
}
function addSample(){const q=questions[sampleIndex++];if(!q)return;session.messages.push({id:id(),type:'peer',text:q[0],translation:q[1],lang:'zh-Hans',other:'vi',translationSource:'sample'});if(page==='chat')redrawLog();autoSave();}
function autoSave(){if(session&&db.settings.remember&&saveSession(db,session))persist();}
function manualSave(){if(!session||!saveSession(db,session)){notify('Chưa có tin nhắn hoàn chỉnh để lưu.');return;}if(persist())notify('Đã lưu cuộc hội thoại');}
function discardInterims(){if(!session)return;session.messages=session.messages.filter(m=>!m.interim||m.finalText?.trim());for(const m of session.messages.filter(m=>m.interim)){m.text=m.finalText;m.interim=false;translateMessage(session,m,{immediate:true});}redrawLog();}
function stopSpeech(){micRequest++;if(recognizer){recognizer.stop();recognizer=null;}status='stopped';groups?.resetResults();groups?.close();discardInterims();updateStatus();}
function endChat(){if(session)for(const m of session.messages)if(m.refinementSource==='pending')settleBlue(session,m,{state:'off'},{translate:false});if(blueModel?.busy)blueModel.cancel();stopSpeech();clearInterval(sampleTimer);sampleTimer=null;try{speechSynthesis.cancel();}catch{}autoSave();session=null;}
function micGuide(code=status){
 const details={
  'policy-blocked':'Trang này bị giới hạn bởi chính sách microphone của trình duyệt hoặc trang chủ chứa khung xem trước. App không thể tự cấp quyền.',
  'not-allowed':'Trình duyệt hoặc hệ điều hành chưa cấp quyền microphone.',
  'audio-capture':'Không tìm thấy thiết bị thu âm đang hoạt động.',
  'device-busy':'Microphone có thể đang bị ứng dụng khác sử dụng hoặc hệ điều hành từ chối.',
  'service-not-allowed':'Dịch vụ nhận diện giọng nói không được phép hoạt động, dù thiết bị có thể đã cấp quyền micro.',
  'unsupported':'Trình duyệt chưa hỗ trợ nhận diện giọng nói.',
  'insecure':'Trang phải chạy qua HTTPS hoặc localhost.',
  'network':'Không kết nối được dịch vụ nhận diện của trình duyệt.'
 };
 dialog('Kiểm tra microphone','<div class="mic-guide"><p>'+esc(details[code]||'Hãy kiểm tra microphone và quyền truy cập.')+'</p><ol><li>Mở trang trực tiếp trong Chrome, không chỉ trong khung xem trước. <a href="'+esc(independentUrl)+'" target="_blank" rel="noopener">Mở bản Web độc lập</a><br><small>'+esc(independentUrl)+'</small></li><li>Nhấn biểu tượng cài đặt trang bên trái thanh địa chỉ → Microphone → Cho phép nếu bạn đồng ý. Nếu bị chính sách quản lý thiết bị chặn, cần người quản lý cấp quyền.</li><li>Kiểm tra thiết bị đầu vào trong cài đặt âm thanh và quyền microphone của Chrome.</li><li>Bật loa ngoài của cuộc gọi, đặt gần microphone và chọn đúng ngôn ngữ đối phương.</li></ol><p class="meta">Loa ngoài phát âm thanh, microphone thu lại âm thanh đó. App không truy cập âm thanh nội bộ hay ghi âm cuộc gọi.</p></div>',()=>{},'Đã hiểu');
}
function consentSpeech(){
 if(!session||session.mode!=='live')return;
 const context=microphoneContext();
 if(context!=='ready'||!(window.SpeechRecognition||window.webkitSpeechRecognition)){
  status=context==='ready'?'unsupported':context;updateStatus();micGuide(status);return;
 }
 dialog('Nghe qua loa ngoài','<p>Đặt loa ngoài hoặc người đang nói gần microphone của thiết bị. App chuyển lời nói thành tin nhắn đối phương ở bên trái.</p><p class="meta">Hãy xin phép người tham gia trước khi lắng nghe. Trình duyệt có thể gửi âm thanh đến dịch vụ nhận diện của nhà cung cấp. App không lưu ghi âm và bạn có thể dừng bất cứ lúc nào.</p><label class="row"><input type="checkbox" name="agree" required><span>Tôi đồng ý bật nhận diện của trình duyệt.</span></label>',()=>{void checkMicAndLaunch()},'Cho phép microphone');
}
async function checkMicAndLaunch(){
 const owner=session,request=++micRequest;
 if(!owner)return;
 status='checking';updateStatus();
 const result=await requestMicrophone();
 if(session!==owner||request!==micRequest||document.hidden)return;
 if(result!=='granted'){status=result;updateStatus();micGuide(result);return;}
 launchSpeech();
}
function launchSpeech(){
 if(!session||session.mode!=='live')return;
 const owner=session;
 recognizer=new BrowserSpeech({lang:LANG[session.source][1],
 onStatus:s=>{if(session!==owner)return;status=s;if(!recognizer?.running){groups.resetResults();groups.close();discardInterims();}updateStatus();},
 onServiceStart:()=>{groups.resetResults();discardInterims();},
 onSpeech:()=>{if(groups.active)groups.last=Date.now();},
 onResult:(i,text,final)=>{if(session!==owner)return;const r=groups.update(i,text,final,Date.now());if(!r)return;let m=session.messages.find(x=>x.id===r.id);if(!m){m={id:r.id,type:'peer',lang:session.source,other:session.target};session.messages.push(m);}Object.assign(m,r);translateMessage(owner,m,{immediate:final});redrawLog();if(final)autoSave();}});
 recognizer.start();
}
const statuses={stopped:'Micro đã dừng',starting:'Đang kết nối dịch vụ nhận diện…',checking:'Đang kiểm tra quyền microphone…','policy-blocked':'Khung xem trước chặn microphone','insecure':'Trang không có kết nối an toàn','device-busy':'Không thể mở thiết bị microphone',listening:'Đang lắng nghe',waiting:'Đang chờ giọng nói',unsupported:'Trình duyệt không hỗ trợ micro','not-allowed':'Quyền microphone bị từ chối','service-not-allowed':'Dịch vụ nhận diện bị chặn','audio-capture':'Không tìm thấy microphone','language-not-supported':'Ngôn ngữ chưa được hỗ trợ',network:'Lỗi mạng hoặc dịch vụ nhận diện',error:'Không thể khởi động micro',aborted:'Nhận diện bị ngắt'};
function updateStatus(){const label=$('#speechStatus'),control=$('#micControl'),clock=$('#clock');if(!label||!session)return;
 if(session.mode==='demo'){const done=sampleIndex===questions.length;label.textContent=done?'Đã hết câu mẫu':paused?'Mô phỏng · Tạm dừng':'Đang nghe · Mô phỏng';clock.textContent=done?'5/5':Math.min(db.settings.gap,Math.floor((Date.now()-lastTick)/1000))+' / '+db.settings.gap+'s';control.innerHTML=icon(done?'play':paused?'play':'pause');control.title=done?'Phát lại':paused?'Tiếp tục':'Tạm dừng';label.className='status listening';}
 else{const running=recognizer?.running||status==='checking';label.textContent=statuses[status]||'Không thể nhận diện';label.className='status '+(status==='listening'?'listening':running||status==='stopped'?'':'error');const elapsed=groups?.active&&groups.last!=null?Math.min(db.settings.gap,Math.floor((Date.now()-groups.last)/1000)):null;clock.textContent=elapsed==null?'':elapsed+' / '+db.settings.gap+'s';control.innerHTML=icon(running?'pause':'mic');control.title=running?'Tạm dừng':'Bật micro';}control.setAttribute('aria-label',control.title);
 const help=$('#speechHelp');
 if(help&&session.mode==='live'){
   const error=['policy-blocked','insecure','not-allowed','service-not-allowed','audio-capture','device-busy','unsupported','network','error'].includes(status);
   const next=status==='policy-blocked'?'Micro bị chặn trong trang này. <a href="'+independentUrl+'" target="_blank" rel="noopener">Mở bản Web độc lập</a>':error?'Không nhận được âm thanh. <button type="button" data-action="mic-help">Kiểm tra quyền microphone</button>':'Âm thanh từ loa ngoài → microphone.';
   if(help.dataset.value!==next){help.innerHTML=next;help.dataset.value=next;}
 }
}
setInterval(()=>{if(session?.mode==='live'){groups?.tick(Date.now());updateStatus();}},250);
function chat(){
 header('Viet Translate',session.mode==='demo'?'Hội thoại mẫu · Không thu âm':'Phiên dịch trực tiếp','home',btn('save','Lưu hội thoại','save-chat')+btn('moon','Chuyển giao diện','theme'));
 $('#header').insertAdjacentHTML('beforeend','<div class="row langbar"><b>'+esc(LANG[session.source][0])+'</b><span class="muted">↔</span><b>'+esc(LANG[session.target][0])+'</b></div><div class="translation-bar"><small id="translationStatus" role="status"></small><button id="translationControl" class="secondary" data-action="enable-translation">Bật dịch tự động</button></div>'+(db.settings.blue?blueControl():''));
 $('#content').innerHTML='<div class="chat-log" id="log" role="log"></div><footer class="chat-footer"><div class="row"><span style="color:var(--primary)">'+icon('mic')+'</span><span id="speechStatus" class="grow status"></span><small id="clock"></small><button id="micControl" data-action="mic" class="icon"></button></div><div id="speechHelp" class="speech-help">'+(session.mode==='demo'?'Blue chỉ sửa câu bạn nhập, không dựa vào lời đối phương.':'Nhận diện theo ngôn ngữ đã chọn. Dịch qua từ điển khi trùng khớp.')+'</div><form id="compose" class="row"><textarea aria-label="Nhập câu trả lời" id="draft" rows="1" maxlength="2000" placeholder="Nhập câu trả lời…"></textarea><button class="primary" aria-label="Gửi">'+icon('send')+'</button></form></footer>';
 $('#compose').onsubmit=e=>{e.preventDefault();send();};$('#draft').onkeydown=e=>{if(e.key==='Enter'&&!e.shiftKey&&!e.isComposing){e.preventDefault();send();}};$('#draft').oninput=e=>{e.target.style.height='42px';e.target.style.height=Math.min(100,e.target.scrollHeight+2)+'px';};redrawLog();updateStatus();updateTranslationBar();updateBlueControls();
}
function bubble(m,actions=true){
 const peer=m.type==='peer',blue=m.type==='blue',translated=m.type==='translated';
 if(!peer&&!blue&&!translated)return '<div class="bubble me">'+esc(m.text)+'</div>';
 const ttl=peer?'● Đối phương · '+(LANG[m.lang]?.[0]??'')+(m.interim?' · Đang nhận diện':''):translated?'Bản dịch':m.refinementSource==='ai'?'✧ Blue · AI đề xuất':m.refinementSource==='pending'?'✧ Blue · Đang tinh chỉnh':m.lang==='vi'?'✧ Blue · Gợi ý theo quy tắc':'✧ Blue · Giữ nguyên câu';
 if(m.refinementSource==='pending')return '<article class="bubble blue"><div class="meta">'+esc(ttl)+'</div><div class="translate-status" role="status">'+(blueModel?.status==='loading'?'Đang chờ AI tải xong…':'Qwen3 đang xử lý trên thiết bị…')+'</div></article>';
 const line=(txt,cls,lang,which)=>'<div class="line"><span class="text '+cls+'">'+esc(txt)+'</span>'+(actions&&txt?btn('volume','Nghe','voice:'+m.id+':'+which):'')+'</div>';
 return '<article class="bubble '+(blue||translated?'blue':'')+'"><div class="meta">'+esc(ttl)+'</div>'+line(m.text,peer?'original':'',m.lang,'original')+(m.translation?line(m.translation,blue?'original':'',m.other,'translation'):'<div class="translate-status">'+esc(translationNames[m.translationState]||'Chưa có bản dịch')+'</div>')+(m.reading?'<div class="reading">'+esc(m.reading)+(m.translationSource==='blue-ai'?' <span class="meta">· Phiên âm AI</span>':'')+'</div>':'')+(m.refinementError?'<div class="meta">'+esc(m.refinementError)+' · dùng phương án dự phòng</div>':'')+(m.refinementSource==='ai'?'<div class="meta">Qwen3 · Đề xuất, kiểm tra trước khi nói</div>':'')+(m.translationSource==='local'?'<div class="meta">Dịch trên thiết bị</div>':'')+(actions&&peer&&!m.interim?'<div class="row" style="justify-content:flex-end">'+btn('save','Lưu vào từ điển','save-word:'+m.id,'small')+'</div>':'')+'</article>';
}
function redrawLog(){const log=$('#log');if(!log||!session)return;const follow=log.scrollTop+log.clientHeight>=log.scrollHeight-80;log.innerHTML='<div class="date">'+time(session.createdAt)+' · Hôm nay</div>'+session.messages.map(m=>bubble(m)).join('')+(!session.messages.length?'<div class="empty">'+icon('wave')+'<h3>Bắt đầu hội thoại</h3><p>Nhấn micro để nhận diện lời nói, hoặc nhập câu trả lời bên dưới.</p><button class="secondary" data-action="mic">Bật microphone</button></div>':'');if(follow)log.scrollTop=log.scrollHeight;}
function send(){
 const input=$('#draft'),raw=input.value;if(!raw.trim()||!session)return;
 const owner=session;
 owner.messages.push({id:id(),type:'me',text:raw,lang:owner.target});
 const suggestion=owner.target==='vi'&&db.settings.blue&&typeof refine==='function'?refine(raw):[raw,'',''];
 const sample=db.settings.blue&&owner.target==='vi'&&owner.source==='zh-Hans'&&suggestion[1];
 const m={id:id(),type:db.settings.blue?'blue':'translated',text:suggestion[0],raw,lang:owner.target,other:owner.source,translation:sample||'',reading:sample?suggestion[2]:'',translationSource:sample?'sample':''};
 const enabled=db.settings.blue&&['loading','ready'].includes(blueModel?.status);
 if(db.settings.blue)m.refinementSource=enabled?'pending':m.lang==='vi'?'rule':'unchanged';
 owner.messages.push(m);
 if(enabled){
  void blueModel.suggest(raw,owner.target,owner.source).then(result=>{
   if(session!==owner||!owner.messages.includes(m)||m.refinementSource!=='pending')return;
   settleBlue(owner,m,result);redrawLog();autoSave();
   if(db.sessions.some(s=>s.id===owner.id)&&saveSession(db,owner))persist();
  });
 }else translateMessage(owner,m,{immediate:true});
 input.value='';input.oninput({target:input});redrawLog();$('#log').scrollTop=$('#log').scrollHeight;autoSave();
}
function speak(text,lang){if(!text)return;stopSpeech();try{speechSynthesis.cancel();let u=new SpeechSynthesisUtterance(text);u.lang=LANG[lang]?.[1]??'vi-VN';u.rate=db.settings.rate;u.onerror=e=>{if(!['canceled','interrupted'].includes(e.error))notify('Không có giọng đọc phù hợp trên thiết bị.');};speechSynthesis.speak(u);}catch{notify('Trình duyệt chưa hỗ trợ phát âm.');}}
document.addEventListener('click',e=>{
 const button=e.target.closest('[data-action]');if(!button)return;const [action,v,field]=button.dataset.action.split(':');
 const l=db.lists.find(x=>x.id===currentList);const w=l?.words.find(x=>x.id===v);
 switch(action){
 case 'cancel':$('#dialog').close();break;
 case 'home':case 'history':case 'settings':case 'translate':show(action);break;
 case 'dictionary':case 'dictionary-root':currentList=null;show('dictionary');break;
 case 'theme':db.settings.theme=document.body.classList.contains('dark')?'light':'dark';theme();persist();break;
 case 'begin':begin();break;case 'demo':begin('demo');break;
 case 'mic':if(!session)break;if(session.mode==='demo'){if(sampleIndex===questions.length){sampleIndex=0;addSample();lastTick=Date.now();paused=false;}else{paused=!paused;if(!paused)lastTick=Date.now();}updateStatus();}else if(recognizer?.running||status==='checking')stopSpeech();else consentSpeech();break;
 case 'save-chat':manualSave();break;
 case 'mic-help':micGuide();break;
 case 'enable-translation':void enableTranslation();break;
 case 'offline-download':offlineDownload();break;
 case 'cancel-offline':translator.cancelOffline();updateTranslationBar();break;
 case 'blue-download':blueDownload();break;
 case 'blue-stop':stopBlue();break;
 case 'new-list':listDialog();break;case 'edit-list':if(l)listDialog(l);break;case 'list':currentList=v;show('dictionary');break;
 case 'delete-list':if(l)confirmDelete('Xóa '+l.name+'?',()=>{db.lists=db.lists.filter(x=>x.id!==l.id);currentList=null;persist();show('dictionary');});break;
 case 'new-word':if(l)wordDialog(l);break;case 'edit-word':if(w)wordDialog(l,w);break;
 case 'delete-word':if(w)confirmDelete('Xóa từ vựng?',()=>{l.words=l.words.filter(x=>x.id!==w.id);persist();dictionary();});break;
 case 'speak-from':if(w)speak(w.original,l.from);break;case 'speak-to':if(w)speak(w.translation,l.to);break;
 case 'session':{const s=db.sessions.find(x=>x.id===v);if(s)detail(s);break;}
 case 'delete-session':confirmDelete('Xóa cuộc hội thoại?',()=>{db.sessions=db.sessions.filter(x=>x.id!==v);persist();history();});break;
 case 'voice':{const m=session?.messages.find(x=>x.id===v);if(m)speak(field==='translation'?m.translation:m.text,field==='translation'?(m.other||session.target):m.lang);break;}
 case 'save-word':{const m=session?.messages.find(x=>x.id===v);if(m)saveWordFrom(m);break;}
 }
});
window.addEventListener('pagehide',()=>{if(session){for(const m of session.messages)if(m.refinementSource==='pending')settleBlue(session,m,{state:'off'},{translate:false});stopSpeech();autoSave();}blueModel?.cancel();});
document.addEventListener('visibilitychange',()=>{if(document.hidden&&(recognizer?.running||status==='checking'))stopSpeech();});
theme();if(new URLSearchParams(location.search).get('mode')==='demo'||/\/chat(?:\.html)?$/.test(location.pathname))begin('demo');else show('home');
