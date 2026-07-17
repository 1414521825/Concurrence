import { ErrorEvent, MessageEvents, taskpool, worker } from '@kit.ArkTS';
import { ComputeResult, computeSumWithTiming } from '../concurrent/ComputeTask';

const TEST_ROUNDS: number = 5;
const COMPUTE_END: number = 100_000_000;
const WORKER_PATH: string = 'entry/ets/workers/ComputeWorker.ets';

interface RunRecord {
  round: number;
  totalTime: number;
  computeTime: number;
}

@Entry
@Component
struct Index {
  @State status: string = '空闲';
  @State resultText: string = '请选择一组实验';
  @State isRunning: boolean = false;
  private activeWorker: worker.ThreadWorker | null = null;

  aboutToDisappear(): void {
    this.terminateActiveWorker();
  }

  private terminateActiveWorker(): void {
    if (!this.activeWorker) {
      return;
    }

    try {
      this.activeWorker.terminate();
    } catch (error) {
      console.error(`终止 Worker 失败：${error}`);
    }
    this.activeWorker = null;
  }

  private executeWorkerTask(
    currentWorker: worker.ThreadWorker
  ): Promise<ComputeResult> {
    return new Promise<ComputeResult>((resolve, reject) => {
      currentWorker.onmessage = (event: MessageEvents): void => {
        resolve(event.data as ComputeResult);
      };
      currentWorker.onerror = (error: ErrorEvent): void => {
        reject(new Error(error.message));
      };

      try {
        currentWorker.postMessage({ end: COMPUTE_END });
      } catch (error) {
        reject(new Error(`${error}`));
      }
    });
  }

  private createRecord(
    round: number,
    totalStartTime: number,
    result: ComputeResult
  ): RunRecord {
    return {
      round,
      totalTime: Date.now() - totalStartTime,
      computeTime: result.endTime - result.startTime
    };
  }

  private formatRecords(title: string, records: RunRecord[]): string {
    const lines: string[] = [title, '轮次 | 总耗时 | 计算耗时 | 额外开销'];
    let laterTotal: number = 0;

    for (const record of records) {
      const overhead: number = Math.max(0, record.totalTime - record.computeTime);
      lines.push(
        `${record.round} | ${record.totalTime}ms | ${record.computeTime}ms | ${overhead}ms`
      );
      if (record.round > 1) {
        laterTotal += record.totalTime;
      }
    }

    if (records.length === TEST_ROUNDS) {
      lines.push(`首次总耗时：${records[0].totalTime}ms`);
      lines.push(`后续平均：${Math.round(laterTotal / (TEST_ROUNDS - 1))}ms`);
    }
    return lines.join('\n');
  }

  private updateProgress(title: string, records: RunRecord[]): void {
    this.status = `执行中：${records.length}/${TEST_ROUNDS}`;
    this.resultText = this.formatRecords(title, records);
  }

  async testColdWorker(): Promise<void> {
    const title: string = '每轮重新创建 Worker';
    const records: RunRecord[] = [];
    this.isRunning = true;
    this.status = '准备中';
    this.resultText = title;

    try {
      for (let round = 1; round <= TEST_ROUNDS; round++) {
        const totalStartTime: number = Date.now();
        this.activeWorker = new worker.ThreadWorker(WORKER_PATH);
        const result: ComputeResult = await this.executeWorkerTask(this.activeWorker);

        records.push(this.createRecord(round, totalStartTime, result));
        this.terminateActiveWorker();
        this.updateProgress(title, records);
      }
      this.status = '完成';
    } catch (error) {
      this.status = '失败';
      this.resultText += `\n错误：${error}`;
    } finally {
      this.terminateActiveWorker();
      this.isRunning = false;
    }
  }

  async testReusedWorker(): Promise<void> {
    const title: string = '复用同一个 Worker';
    const records: RunRecord[] = [];
    this.isRunning = true;
    this.status = '准备中';
    this.resultText = title;

    try {
      for (let round = 1; round <= TEST_ROUNDS; round++) {
        const totalStartTime: number = Date.now();
        if (!this.activeWorker) {
          this.activeWorker = new worker.ThreadWorker(WORKER_PATH);
        }
        const result: ComputeResult = await this.executeWorkerTask(this.activeWorker);

        records.push(this.createRecord(round, totalStartTime, result));
        this.updateProgress(title, records);
      }
      this.status = '完成';
    } catch (error) {
      this.status = '失败';
      this.resultText += `\n错误：${error}`;
    } finally {
      this.terminateActiveWorker();
      this.isRunning = false;
    }
  }

  async testTaskPoolReuse(): Promise<void> {
    const title: string = '连续执行 TaskPool 任务';
    const records: RunRecord[] = [];
    this.isRunning = true;
    this.status = '准备中';
    this.resultText = title;

    try {
      for (let round = 1; round <= TEST_ROUNDS; round++) {
        const totalStartTime: number = Date.now();
        const task: taskpool.Task = new taskpool.Task(
          computeSumWithTiming,
          COMPUTE_END
        );
        const result: ComputeResult = await taskpool.execute(task) as ComputeResult;

        records.push(this.createRecord(round, totalStartTime, result));
        this.updateProgress(title, records);
      }
      this.status = '完成';
    } catch (error) {
      this.status = '失败';
      this.resultText += `\n错误：${error}`;
    } finally {
      this.isRunning = false;
    }
  }

  build() {
    Column({ space: 16 }) {
      Text('线程启动与复用实验')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)

      Text(`状态：${this.status}`)
        .fontSize(18)
        .fontColor(this.isRunning ? Color.Red : Color.Green)

      Button('Worker 每轮重新创建')
        .width('100%')
        .height(48)
        .enabled(!this.isRunning)
        .onClick(() => {
          this.testColdWorker();
        })

      Button('Worker 创建一次并复用')
        .width('100%')
        .height(48)
        .enabled(!this.isRunning)
        .onClick(() => {
          this.testReusedWorker();
        })

      Button('TaskPool 连续执行')
        .width('100%')
        .height(48)
        .enabled(!this.isRunning)
        .onClick(() => {
          this.testTaskPoolReuse();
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
