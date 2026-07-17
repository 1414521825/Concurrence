import { MessageEvents, ThreadWorkerGlobalScope, worker } from '@kit.ArkTS';

// 创建通信点
const workerPort: ThreadWorkerGlobalScope = worker.workerPort;

workerPort.onmessage = (event: MessageEvents) => {
  const id: number = event.data.id;
  const end: number = event.data.end;
  const startTime: number = Date.now();

  let sum: number = 0;
  for (let i = 0; i < end; i++) {
    sum += i;
  }

  const endTime: number = Date.now();

  workerPort.postMessage({
    id,
    startTime,
    endTime,
    sum,
    totalTime: endTime - startTime
  });
};
