import { ErrorEvent, MessageEvents, taskpool, worker } from '@kit.ArkTS';
import { runTaskWithPossibleError } from '../concurrent/ErrorTask';

const WORKER_PATH: string = 'entry/ets/workers/ComputeWorker.ets';
const WORKER_TIMEOUT: number = 2000;

interface WorkerResponse {
  type: string;
  message: string;
}

@Entry
@Component
struct Index {
  @State status: string = '空闲';
  @State resultText: string = '请选择一组异常实验';
  @State isRunning: boolean = false;
  private activeWorker: worker.ThreadWorker | null = null;

  aboutToDisappear(): void {
    if (this.activeWorker) {
      this.terminateWorker(this.activeWorker);
    }
  }

  private terminateWorker(currentWorker: worker.ThreadWorker): void {
    try {
      currentWorker.terminate();
    } catch (error) {
      console.error(`终止 Worker 失败：${error}`);
    }

    if (this.activeWorker === currentWorker) {
      this.activeWorker = null;
    }
  }

  private beginExperiment(title: string): void {
    this.isRunning = true;
    this.status = '执行中';
    this.resultText = title;
  }

  private finishExperiment(lines: string[]): void {
    this.resultText = lines.join('\n');
    this.status = '完成';
    this.isRunning = false;
  }

  async testPromiseErrors(): Promise<void> {
    const lines: string[] = ['Promise 异常传播'];
    this.beginExperiment(lines[0]);

    await new Promise<void>(() => {
      throw new Error('执行器中的异常');
    })
      .catch((error: Error) => {
        lines.push(`1. catch 捕获执行器异常：${error.message}`);
      })
      .finally(() => {
        lines.push('2. 执行器异常后的 finally 已执行');
      });

    await Promise.resolve(0)
      .then(() => {
        throw new Error('then 回调中的异常');
      })
      .catch((error: Error) => {
        lines.push(`3. catch 捕获 then 异常：${error.message}`);
      })
      .finally(() => {
        lines.push('4. then 异常后的 finally 已执行');
      });

    lines.push('5. Promise 异常链结束，页面仍可继续工作');
    this.finishExperiment(lines);
  }

  async testTaskPoolErrors(): Promise<void> {
    const lines: string[] = ['TaskPool 异常传播与恢复'];
    this.beginExperiment(lines[0]);

    try {
      const failingTask: taskpool.Task = new taskpool.Task(
        runTaskWithPossibleError,
        true
      );
      await taskpool.execute(failingTask);
      lines.push('1. 异常任务未按预期失败');
    } catch (error) {
      lines.push(`1. execute 被 reject：${error}`);
    }

    try {
      const recoveryTask: taskpool.Task = new taskpool.Task(
        runTaskWithPossibleError,
        false
      );
      const result: string = await taskpool.execute(recoveryTask) as string;
      lines.push(`2. 失败后再次提交：${result}`);
      lines.push('3. TaskPool 在单个任务失败后仍可继续使用');
    } catch (error) {
      lines.push(`2. 恢复任务失败：${error}`);
    }

    this.finishExperiment(lines);
  }

  private observeUnhandledWorkerError(): Promise<string> {
    return new Promise<string>((resolve) => {
      const currentWorker = new worker.ThreadWorker(WORKER_PATH);
      this.activeWorker = currentWorker;
      let settled: boolean = false;
      let timeoutId: number = -1;

      const finish = (message: string): void => {
        if (settled) {
          return;
        }
        settled = true;
        if (timeoutId !== -1) {
          clearTimeout(timeoutId);
        }
        this.terminateWorker(currentWorker);
        resolve(message);
      };

      currentWorker.onerror = (error: ErrorEvent): void => {
        finish(`1. 宿主线程 onerror 收到：${error.message}`);
      };

      timeoutId = setTimeout(() => {
        finish('1. 超时：宿主线程没有收到 Worker onerror');
      }, WORKER_TIMEOUT);

      try {
        currentWorker.postMessage({ action: 'throw' });
      } catch (error) {
        finish(`1. 发送消息时发生异常：${error}`);
      }
    });
  }

  private observeHandledWorkerRecovery(): Promise<string[]> {
    return new Promise<string[]>((resolve) => {
      const currentWorker = new worker.ThreadWorker(WORKER_PATH);
      this.activeWorker = currentWorker;
      const lines: string[] = [];
      let settled: boolean = false;
      let timeoutId: number = -1;

      const finish = (message: string): void => {
        if (settled) {
          return;
        }
        settled = true;
        if (timeoutId !== -1) {
          clearTimeout(timeoutId);
        }
        lines.push(message);
        this.terminateWorker(currentWorker);
        resolve(lines);
      };

      currentWorker.onmessage = (event: MessageEvents): void => {
        const response: WorkerResponse = event.data as WorkerResponse;

        if (response.type === 'handled-error') {
          lines.push(`2. Worker 主动返回错误：${response.message}`);
          try {
            currentWorker.postMessage({ action: 'success' });
          } catch (error) {
            finish(`3. 发送恢复任务失败：${error}`);
          }
          return;
        }

        finish(`3. 同一个 Worker 继续执行：${response.message}`);
      };

      currentWorker.onerror = (error: ErrorEvent): void => {
        finish(`Worker 内部捕获实验意外触发 onerror：${error.message}`);
      };

      timeoutId = setTimeout(() => {
        finish('Worker 内部捕获实验超时');
      }, WORKER_TIMEOUT);

      try {
        currentWorker.postMessage({ action: 'handled-error' });
      } catch (error) {
        finish(`发送内部捕获任务失败：${error}`);
      }
    });
  }

  async testWorkerErrors(): Promise<void> {
    const lines: string[] = ['Worker 异常通道与恢复'];
    this.beginExperiment(lines[0]);

    lines.push(await this.observeUnhandledWorkerError());
    const recoveryLines: string[] = await this.observeHandledWorkerRecovery();
    for (const line of recoveryLines) {
      lines.push(line);
    }

    this.finishExperiment(lines);
  }

  build() {
    Column({ space: 16 }) {
      Text('异常传播与恢复实验')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)

      Text(`状态：${this.status}`)
        .fontSize(18)
        .fontColor(this.isRunning ? Color.Red : Color.Green)

      Button('Promise 异常链')
        .width('100%')
        .height(48)
        .enabled(!this.isRunning)
        .onClick(() => {
          this.testPromiseErrors();
        })

      Button('TaskPool 异常恢复')
        .width('100%')
        .height(48)
        .enabled(!this.isRunning)
        .onClick(() => {
          this.testTaskPoolErrors();
        })

      Button('Worker 异常通道')
        .width('100%')
        .height(48)
        .enabled(!this.isRunning)
        .onClick(() => {
          this.testWorkerErrors();
        })

      Scroll() {
        Text(this.resultText)
          .width('100%')
          .fontSize(15)
          .lineHeight(24)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding(20)
  }
}
