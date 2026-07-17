import { MessageEvents, ThreadWorkerGlobalScope, worker } from '@kit.ArkTS'

// 创建通信点
const workerPort: ThreadWorkerGlobalScope = worker.workerPort;

workerPort.onmessage = (e: MessageEvents) => {
  let end: number = e.data.end;
  let startTime: number = Date.now();
  let sum: number = 0;
  for (let i = 0; i < end; i ++) {
    sum += i;
  }
  let totalTime: number = Date.now() - startTime;
  workerPort.postMessage({sum: sum, totalTime: totalTime});
};