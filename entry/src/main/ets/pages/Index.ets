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