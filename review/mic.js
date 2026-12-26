'use strict';
// Diagnostics do not record audio. getUserMedia runs only after consent.
function microphoneContext(doc=globalThis.document, nav=globalThis.navigator, secure=globalThis.isSecureContext){
  if(!secure)return 'insecure';
  if(!nav?.mediaDevices?.getUserMedia)return 'unsupported';
  const policy=doc?.permissionsPolicy||doc?.featurePolicy;
  try{if(policy?.allowsFeature?.('microphone')===false)return 'policy-blocked';}catch{}
  return 'ready';
}
async function microphonePermission(nav=globalThis.navigator){
  try{return (await nav.permissions.query({name:'microphone'})).state;}catch{return 'unknown';}
}
async function requestMicrophone(nav=globalThis.navigator, doc=globalThis.document, secure=globalThis.isSecureContext){
  const context=microphoneContext(doc,nav,secure);
  if(context!=='ready')return context;
  let stream;
  try {
    stream=await nav.mediaDevices.getUserMedia({audio:true,video:false});
    return stream.getAudioTracks().some(t=>t.readyState==='live')?'granted':'audio-capture';
  }catch(e){
    switch(e?.name){
      case 'NotAllowedError':case 'PermissionDeniedError':case 'SecurityError':return 'not-allowed';
      case 'NotFoundError':case 'DevicesNotFoundError':return 'audio-capture';
      case 'NotReadableError':case 'TrackStartError':return 'device-busy';
      default:return 'error';
    }
  }finally{if(stream)for(const t of stream.getTracks())t.stop();}
}
if(typeof module!=='undefined')module.exports={microphoneContext,microphonePermission,requestMicrophone};
