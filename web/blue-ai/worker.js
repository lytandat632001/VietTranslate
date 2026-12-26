// Worker-only execution. Public files are downloaded by WebLLM, never user drafts.
import './contract.js';
import './worker-runtime.js';
const runtime=globalThis.BlueWorkerRuntime.createRuntime({
  post:message=>self.postMessage(message),
  getAdapter:()=>navigator.gpu?.requestAdapter(),
  // v0.2.79 introduced the four-bit Qwen3 models and enable_thinking switch.
  loadRuntime:()=>import('https://esm.run/@mlc-ai/web-llm@0.2.79')
});
self.onmessage=({data})=>{void runtime.receive(data);};
