import { taskpool } from '@kit.ArkTS';
import { buildPreview, PreviewTaskResult } from '../concurrent/PreviewTask';

enum ExperimentMode {
  IgnoreOld,
  CancelOld
}

const SWITCH_GAP: number = 100;
const TASK_DURATION: number = 1200;

@Entry
@Component
struct Index {
  @State isRunning: boolean = false;
  @State modeName: string = '请选择一种方案';
  @State currentPreview: string = '—';
  @State completedCount: number = 0;
  @State canceledCount: number = 0;
  @State discardedCount: number = 0;
  @State failedCount: number = 0;
  @State totalWorkMs: number = 0;
  @State timelineText: string = '等待运行';

  private nextRequestId: number = 0;
  private latestRequestId: number = 0;
  private startedAt: number = 0;
  private timeline: string[] = [];
  private activeTask: taskpool.Task | null = null;
  private activeRequestId: number = 0;
  private cancelRequestedIds: number[] = [];
  private canceledWorkMs: number[] = [];

  private wait(delay: number): Promise<void> {
    return new Promise<void>((resolve) => {
      setTimeout(resolve, delay);
    });
  }

  private record(requestId: number, itemId: string, phase: string): void {
    const elapsed: number = Date.now() - this.startedAt;
    this.timeline.push(`${elapsed}ms  #${requestId} 图片${itemId}  ${phase}`);
    this.timelineText = this.timeline.join('\n');
  }

  private reset(mode: ExperimentMode): void {
    this.isRunning = true;
    this.modeName = mode === ExperimentMode.IgnoreOld ? '只忽略旧结果' : '取消旧计算';
    this.currentPreview = '—';
    this.completedCount = 0;
    this.canceledCount = 0;
    this.discardedCount = 0;
    this.failedCount = 0;
    this.totalWorkMs = 0;
    this.timeline = [];
    this.timelineText = '';
    this.nextRequestId = 0;
    this.latestRequestId = 0;
    this.activeTask = null;
    this.activeRequestId = 0;
    this.cancelRequestedIds = [];
    this.canceledWorkMs = [0, 0, 0, 0];
    this.startedAt = Date.now();
  }

  private async observeTask(task: taskpool.Task, requestId: number,
    itemId: string): Promise<void> {
    try {
      const result: PreviewTaskResult = await taskpool.execute(task) as PreviewTaskResult;
      this.completedCount++;
      this.totalWorkMs += result.processedFor;
      this.record(requestId, itemId, `完整执行 ${result.processedFor}ms`);

      if (requestId === this.latestRequestId) {
        this.currentPreview = itemId;
        this.record(requestId, itemId, '应用结果');
      } else {
        this.discardedCount++;
        this.record(requestId, itemId, '丢弃旧结果');
      }
    } catch (error) {
      if (this.cancelRequestedIds.indexOf(requestId) >= 0) {
        const processedFor: number = this.canceledWorkMs[requestId];
        this.canceledCount++;
        this.totalWorkMs += processedFor;
        this.record(requestId, itemId, `取消生效，已计算 ${processedFor}ms`);
        return;
      }

      this.failedCount++;
      this.record(requestId, itemId, `意外失败：${error}`);
    }
  }

  private launch(itemId: string): Promise<void> {
    const requestId: number = ++this.nextRequestId;
    this.latestRequestId = requestId;
    const task: taskpool.Task = new taskpool.Task(
      `preview-${itemId}`, buildPreview, itemId, TASK_DURATION);
    task.onReceiveData((reportedItemId: string, processedFor: number) => {
      if (reportedItemId === itemId) {
        this.canceledWorkMs[requestId] = processedFor;
      }
    });
    this.activeTask = task;
    this.activeRequestId = requestId;
    this.record(requestId, itemId, '开始计算');
    return this.observeTask(task, requestId, itemId);
  }

  private cancelActive(): void {
    if (this.activeTask === null) {
      return;
    }

    const requestId: number = this.activeRequestId;
    this.cancelRequestedIds.push(requestId);
    this.record(requestId, String.fromCharCode(64 + requestId), '请求取消');
    try {
      taskpool.cancel(this.activeTask);
    } catch (error) {
      this.failedCount++;
      this.record(requestId, String.fromCharCode(64 + requestId), `取消失败：${error}`);
    }
  }

  private async runExperiment(mode: ExperimentMode): Promise<void> {
    if (this.isRunning) {
      return;
    }

    this.reset(mode);
    try {
      const taskA: Promise<void> = this.launch('A');
      await this.wait(SWITCH_GAP);
      if (mode === ExperimentMode.CancelOld) {
        this.cancelActive();
      }

      const taskB: Promise<void> = this.launch('B');
      await this.wait(SWITCH_GAP);
      if (mode === ExperimentMode.CancelOld) {
        this.cancelActive();
      }

      const taskC: Promise<void> = this.launch('C');
      await Promise.all([taskA, taskB, taskC]);
    } finally {
      this.activeTask = null;
      this.activeRequestId = 0;
      this.isRunning = false;
    }
  }

  build() {
    Column({ space: 14 }) {
      Column({ space: 4 }) {
        Text('快速切图：取消旧计算')
          .fontSize(25)
          .fontWeight(FontWeight.Bold)
          .fontColor('#17233D')
        Text('图片 A → B → C，每次间隔 100ms')
          .fontSize(14)
          .fontColor('#6B778C')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Row({ space: 10 }) {
        Button('只忽略旧结果')
          .layoutWeight(1)
          .height(46)
          .enabled(!this.isRunning)
          .backgroundColor('#E5484D')
          .onClick(() => {
            this.runExperiment(ExperimentMode.IgnoreOld);
          })
        Button('取消旧计算')
          .layoutWeight(1)
          .height(46)
          .enabled(!this.isRunning)
          .backgroundColor('#1677FF')
          .onClick(() => {
            this.runExperiment(ExperimentMode.CancelOld);
          })
      }
      .width('100%')

      Text(this.isRunning ? `${this.modeName}运行中…` : this.modeName)
        .width('100%')
        .fontSize(14)
        .fontColor(this.isRunning ? '#1677FF' : '#6B778C')

      Column({ space: 8 }) {
        Text('实验结果')
          .width('100%')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
        Text(`当前预览：图片 ${this.currentPreview}`)
          .width('100%')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#17233D')
        Text(`完整执行：${this.completedCount}    提前取消：${this.canceledCount}\n` +
          `丢弃结果：${this.discardedCount}    意外失败：${this.failedCount}\n` +
          `累计计算：${this.totalWorkMs}ms`)
          .width('100%')
          .fontSize(15)
          .lineHeight(24)
          .fontColor('#344563')
      }
      .width('100%')
      .padding(16)
      .backgroundColor(Color.White)
      .borderRadius(12)

      Column({ space: 8 }) {
        Text('事件时间线')
          .width('100%')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
        Scroll() {
          Text(this.timelineText)
            .width('100%')
            .fontSize(14)
            .lineHeight(23)
            .fontColor('#344563')
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .layoutWeight(1)
      .padding(16)
      .backgroundColor(Color.White)
      .borderRadius(12)
    }
    .width('100%')
    .height('100%')
    .padding(20)
    .backgroundColor('#F4F6FA')
  }
}
