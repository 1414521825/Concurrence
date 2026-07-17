import { ErrorEvent, MessageEvents, taskpool, worker } from '@kit.ArkTS';
import {
  ComputeResult,
  computeSum,
  computeSumWithTiming
} from '../concurrent/ComputeTask';

@Entry
@Component
struct Index {
  @State experimentResult: string = '';
  @State count: number = 0;
  @State totalTime: number = 0;
  @State uiStatus: string = '空闲';
  @State animValue: number = 0;
  private animTimer: number = -1;
  private workerInstance: worker.ThreadWorker | null = null;

  aboutToAppear(): void {
    this.startAnim();
  }

  aboutToDisappear(): void {
    if (this.workerInstance) {
      this.workerInstance.terminate();
      this.workerInstance = null;
    }
    if (this.animTimer !== -1) {
      clearInterval(this.animTimer);
    }
  }

  startAnim() {
    this.animTimer = setInterval(() => {
      this.animValue ++;
    }, 50);
  }

  showParallelResult(
    name: string,
    totalTime: number,
    first: ComputeResult,
    second: ComputeResult
  ): void {
    const overlap: number = Math.max(
      0,
      Math.min(first.endTime, second.endTime) -
      Math.max(first.startTime, second.startTime)
    );

    this.experimentResult =
      `${name}\n总耗时：${totalTime}ms\n任务重叠时间：${overlap}ms`;
  }

  testPromise() {
    this.uiStatus = '计算中.....';
    let end: number = 1000000000;
    let startTime = Date.now();

    new Promise<number>((resolve) => {
      let sum: number = 0;
      for (let i = 0; i < end; i ++) {
        sum += i;
      }
      resolve(sum);
    }).then((sum: number) => {
      this.totalTime = Date.now() - startTime;
      this.count = sum;
      this.uiStatus = '完成';
    });
  }

  testPromiseAsyncWait(): void {
    this.uiStatus = '等待异步结果.....';
    this.totalTime = 0;
    const startTime: number = Date.now();
    console.info('1. 开始创建 Promise');

    new Promise<number>((resolve) => {
      console.info('2. Promise 执行器开始');
      // 模拟一个耗时 5 秒的异步 I/O 操作
      setTimeout(() => {
        console.info('5. 异步操作完成');
        resolve(100);
      }, 5000);
      console.info('3. Promise 执行器结束');
    }).then((res: number) => {
      console.info('6. then 回调执行');

      this.count = res;
      this.totalTime = Date.now() - startTime;
      this.uiStatus = '完成';
    }).catch((error: Error) => {
      console.error(`Promise 异常：${error.message}`);

      this.totalTime = Date.now() - startTime;
      this.uiStatus = '失败';
    });

    console.info('4. testPromiseAsyncWait 函数结束');
  }

  async testTwoPromises(): Promise<void> {
    const end: number = 100_000_000;
    const startTime: number = Date.now();

    // Promise 执行器同步执行，因此第二个 Promise 要等第一个计算结束后才能创建
    const firstPromise = new Promise<ComputeResult>((resolve) => {
      resolve(computeSumWithTiming(1, end));
    });
    const secondPromise = new Promise<ComputeResult>((resolve) => {
      resolve(computeSumWithTiming(2, end));
    });
    const first: ComputeResult = await firstPromise;
    const second: ComputeResult = await secondPromise;

    this.showParallelResult(
      '两个 Promise',
      Date.now() - startTime,
      first,
      second
    );
  }

  async testTaskPool() {
    this.uiStatus = '计算中.....';
    let end: number = 1000000000;
    let startTime = Date.now();

    try {
      let task: taskpool.Task = new taskpool.Task(computeSum, end);
      let res: number = await taskpool.execute(task) as number;
      this.totalTime = Date.now() - startTime;
      this.count = res;
      this.uiStatus = '完成';
    } catch (e) {
      console.error('TaskPool error: ' + e);
      this.uiStatus = '失败';
    }
  }

  async testTwoTaskPool(): Promise<void> {
    const end: number = 100_000_000;
    const startTime: number = Date.now();

    const firstTask: taskpool.Task = new taskpool.Task(computeSumWithTiming, 1, end);
    const secondTask: taskpool.Task = new taskpool.Task(computeSumWithTiming, 2, end);

    const firstPromise: Promise<Object> = taskpool.execute(firstTask);
    const secondPromise: Promise<Object> = taskpool.execute(secondTask);

    const first: ComputeResult = await firstPromise as ComputeResult;
    const second: ComputeResult = await secondPromise as ComputeResult;

    this.showParallelResult(
      '两个 TaskPool 任务',
      Date.now() - startTime,
      first,
      second
    );
  }

  testWorker() {
    this.uiStatus = '计算中.....';
    let end: number = 1000000000;
    let startTime = Date.now();
    if (!this.workerInstance) {
      this.workerInstance = new worker.ThreadWorker('entry/ets/workers/ComputeWorker.ets');
    }

    this.workerInstance.onmessage = (e: MessageEvents) => {
      this.totalTime = e.data.totalTime;
      this.count = e.data.sum;
      this.uiStatus = '完成';
    };
    this.workerInstance.postMessage({end: end});
  }

  testTwoWorkerTasks(workerCount: number): void {
    const end: number = 100_000_000;
    const workers: worker.ThreadWorker[] = [];
    const results: ComputeResult[] = [];

    // 根据实验分组创建对应数量的 Worker
    for (let i = 0; i < workerCount; i++) {
      workers.push(new worker.ThreadWorker('entry/ets/workers/ComputeWorker.ets'));
    }
    const startTime: number = Date.now();
    const terminateWorkers = (): void => {
      for (const currentWorker of workers) {
        try {
          currentWorker.terminate();
        } catch (error) {
          console.error(`终止 Worker 失败：${error}`);
        }
      }
    };
    const handleMessage = (event: MessageEvents): void => {
      results.push(event.data as ComputeResult);

      if (results.length === 2) {
        this.showParallelResult(
          workerCount === 1 ? '一个 Worker，两个任务' : '两个 Worker，两个任务',
          Date.now() - startTime,
          results[0],
          results[1]
        );

        this.count = results[0].sum;
        this.uiStatus = '完成';
        terminateWorkers();
      }
    };
    const handleError = (error: ErrorEvent): void => {
      console.error(`Worker 异常：${error.message}`);
      this.uiStatus = '失败';
      terminateWorkers();
    };

    // 注册事件
    for (const currentWorker of workers) {
      currentWorker.onmessage = handleMessage;
      currentWorker.onerror = handleError;
    }
    this.uiStatus = '计算中.....';
    try {
      workers[0].postMessage({ id: 1, end });
      workers[workerCount - 1].postMessage({ id: 2, end });
    } catch (error) {
      console.error(`发送 Worker 消息失败：${error}`);
      this.uiStatus = '失败';
      terminateWorkers();
    }
  }

  build() {
    Column() {
      Column({space: 20}) {
        Text(`count = ${this.count}`)
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
        Text(`耗时 = ${this.totalTime}ms`)
          .fontSize(20)
        Text(`UI状态 = ${this.uiStatus}`)
          .fontSize(20)
          .fontColor(this.uiStatus === '计算中.....' ? Color.Red : Color.Green);

        Text(`动画计数 = ${this.animValue}`)
          .fontSize(16)
          .fontColor(Color.Blue)

        Divider()

        Button('Promise 计算')
          .width('80%')
          .height(50)
          .onClick(() => {
            this.testPromise();
          })
        Button('Promise 异步等待')
          .width('80%')
          .height(50)
          .onClick(() => {
            this.testPromiseAsyncWait();
          })
        Button('TaskPool 计算')
          .width('80%')
          .height(50)
          .onClick(() => {
            this.testTaskPool();
          })
        Button('Worker 计算')
          .width('80%')
          .height(50)
          .onClick(() => {
            this.testWorker();
          })

        Text(this.experimentResult)
          .fontSize(16)

        Button('两个 Promise')
          .onClick(() => {
            this.testTwoPromises();
          })

        Button('两个 TaskPool 任务')
          .onClick(() => {
            this.testTwoTaskPool();
          })

        Button('一个 Worker，两个任务')
          .onClick(() => {
            this.testTwoWorkerTasks(1);
          })

        Button('两个 Worker，两个任务')
          .onClick(() => {
            this.testTwoWorkerTasks(2);
          })

        Divider()

        Button('测试 UI 是否响应')
          .width('80%')
          .height(50)
          .backgroundColor(Color.Orange)
          .onClick(() => {
            console.info('UI 响应正常')
          })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }
}
