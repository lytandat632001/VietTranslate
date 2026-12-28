// Worker-only execution. Public files are downloaded by WebLLM, never user drafts.
import './contract.js?v=16';
import './cpu-runtime.js?v=16';
import './worker-runtime.js?v=16';
const runtime=globalThis.BlueWorkerRuntime.createRuntime({
  post:message=>self.postMessage(message),
  getAdapter:()=>navigator.gpu?.requestAdapter(),
  // v0.2.79 introduced the four-bit Qwen3 models and enable_thinking switch.
  loadRuntime:()=>import('https://esm.run/@mlc-ai/web-llm@0.2.79'),
  loadCpuRuntime:()=>import('https://cdn.jsdelivr.net/npm/@huggingface/transformers@3.8.1')
});
self.onmessage=({data})=>{void runtime.receive(data);};
