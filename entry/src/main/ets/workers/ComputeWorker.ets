import { MessageEvents, ThreadWorkerGlobalScope, worker } from '@kit.ArkTS';

const workerPort: ThreadWorkerGlobalScope = worker.workerPort;

workerPort.onmessage = (event: MessageEvents) => {
  const action: string = event.data.action;

  if (action === 'throw') {
    throw new Error('Worker 未捕获异常');
  }

  if (action === 'handled-error') {
    try {
      throw new Error('Worker 内部异常');
    } catch (error) {
      workerPort.postMessage({
        type: 'handled-error',
        message: `${error}`
      });
    }
    return;
  }

  workerPort.postMessage({
    type: 'success',
    message: 'Worker 恢复任务执行成功'
  });
};
