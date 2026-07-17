import { MessageEvents, ThreadWorkerGlobalScope, worker } from '@kit.ArkTS';

// 接收计算任务，并返回工作线程内的纯计算时间区间
const workerPort: ThreadWorkerGlobalScope = worker.workerPort;

workerPort.onmessage = (event: MessageEvents) => {
  const end: number = event.data.end;
  const startTime: number = Date.now();

  let sum: number = 0;
  for (let i = 0; i < end; i++) {
    sum += i;
  }

  const endTime: number = Date.now();

  workerPort.postMessage({
    startTime,
    endTime,
    sum
  });
};
