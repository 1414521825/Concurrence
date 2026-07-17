import { MessageEvents, taskpool, worker } from '@kit.ArkTS';
import { computeSum } from '../concurrent/ComputeTask';

@Entry
@Component
struct Index {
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