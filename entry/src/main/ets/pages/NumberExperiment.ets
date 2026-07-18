import { taskpool } from '@kit.ArkTS';
import { NumberBenchmarkResult, runNumberBenchmark } from '../concurrent/NumberBenchmarkTask';

const ELEMENT_COUNT: number = 1000000;
const SAMPLE_COUNT: number = 2000000;
const PASSES: number = 5;
const ROUNDS: number = 12;

@Entry
@Component
struct NumberExperiment {
  @State isRunning: boolean = false;
  @State memoryResult: string = '尚未运行';
  @State benchmarkResult: string = '尚未运行';

  private int32Data: Int32Array | null = null;
  private float64Data: Float64Array | null = null;

  private formatMiB(bytes: number): string {
    return (bytes / 1024 / 1024).toFixed(2);
  }

  private average(values: number[]): number {
    let total: number = 0;
    for (let index: number = 0; index < values.length; index++) {
      total += values[index];
    }
    return total / values.length;
  }

  private median(values: number[]): number {
    const sorted: number[] = values.slice();
    sorted.sort((left: number, right: number) => left - right);
    const middle: number = sorted.length / 2;
    return (sorted[middle - 1] + sorted[middle]) / 2;
  }

  private range(values: number[]): string {
    let minimum: number = values[0];
    let maximum: number = values[0];
    for (let index: number = 1; index < values.length; index++) {
      minimum = Math.min(minimum, values[index]);
      maximum = Math.max(maximum, values[index]);
    }
    return `${minimum}～${maximum}ms`;
  }

  private formatScheme(name: string, values: number[]): string {
    return `${name}：中位数 ${this.median(values).toFixed(1)}ms，` +
      `平均 ${this.average(values).toFixed(1)}ms，范围 ${this.range(values)}`;
  }

  private runMemoryExperiment(): void {
    this.int32Data = new Int32Array(ELEMENT_COUNT);
    this.float64Data = new Float64Array(ELEMENT_COUNT);

    this.int32Data[0] = 1;
    this.int32Data[ELEMENT_COUNT - 1] = 1;
    this.float64Data[0] = 1.5;
    this.float64Data[ELEMENT_COUNT - 1] = 1.5;

    const intBytes: number = this.int32Data.byteLength;
    const floatBytes: number = this.float64Data.byteLength;
    this.memoryResult =
      `元素数量：${ELEMENT_COUNT}\n` +
      `Int32Array：${intBytes} B（${this.formatMiB(intBytes)} MiB）\n` +
      `Float64Array：${floatBytes} B（${this.formatMiB(floatBytes)} MiB）\n` +
      `内存比例：1 : ${(floatBytes / intBytes).toFixed(1)}`;
  }

  private async runCalculationExperiment(): Promise<void> {
    if (this.isRunning) {
      return;
    }

    this.isRunning = true;
    this.benchmarkResult = '运行中…';
    try {
      const task: taskpool.Task = new taskpool.Task(
        'number-benchmark', runNumberBenchmark, SAMPLE_COUNT, PASSES, ROUNDS, 1, 1.5);
      const result: NumberBenchmarkResult =
        await taskpool.execute(task) as NumberBenchmarkResult;
      const mixedSingleMedian: number = this.median(result.mixedSingleTimes);
      const mixedDualMedian: number = this.median(result.mixedDualTimes);
      const separatedMedian: number = this.median(result.separatedTimes);
      const dualDifferenceRate: number = (mixedDualMedian - mixedSingleMedian) / mixedSingleMedian * 100;
      const separatedDifferenceRate: number =
        (separatedMedian - mixedSingleMedian) / mixedSingleMedian * 100;
      const checksumsMatch: boolean =
        result.mixedSingleChecksum === result.mixedDualChecksum &&
        result.mixedSingleChecksum === result.separatedChecksum;

      this.benchmarkResult =
        `每轮 ${result.valuesPerRound} 个值，共 ${result.rounds} 轮\n` +
        `${this.formatScheme('A 混合单累加器', result.mixedSingleTimes)}\n` +
        `${this.formatScheme('B 混合双累加器', result.mixedDualTimes)}\n` +
        `${this.formatScheme('C 预先分类', result.separatedTimes)}\n` +
        `B 相对 A：${dualDifferenceRate >= 0 ? '+' : ''}${dualDifferenceRate.toFixed(1)}%\n` +
        `C 相对 A：${separatedDifferenceRate >= 0 ? '+' : ''}${separatedDifferenceRate.toFixed(1)}%\n` +
        `结果校验：${checksumsMatch ? '一致' : '不一致'}\n\n` +
        `每轮原始耗时（ms）\n` +
        `A：${result.mixedSingleTimes.join(', ')}\n` +
        `B：${result.mixedDualTimes.join(', ')}\n` +
        `C：${result.separatedTimes.join(', ')}`;
    } catch (error) {
      this.benchmarkResult = `运行失败：${error}`;
    } finally {
      this.isRunning = false;
    }
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Column({ space: 4 }) {
          Text('ArkTS number 实验')
            .fontSize(25)
            .fontWeight(FontWeight.Bold)
            .fontColor('#17233D')
          Text('区分语言类型、确定的存储大小和运行时计算表现')
            .fontSize(14)
            .fontColor('#6B778C')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Column({ space: 8 }) {
          Text('先明确一个事实')
            .width('100%')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
          Text('整数 1 和小数 1.5 在 ArkTS 中都是 number。普通 number 没有公开承诺“整数几字节、小数几字节”。')
            .width('100%')
            .fontSize(15)
            .lineHeight(23)
            .fontColor('#344563')
          Text(`Number.isInteger(1) = ${Number.isInteger(1)}\n` +
            `Number.isInteger(1.5) = ${Number.isInteger(1.5)}`)
            .width('100%')
            .fontSize(14)
            .lineHeight(22)
            .fontColor('#1677FF')
        }
        .width('100%')
        .padding(16)
        .backgroundColor(Color.White)
        .borderRadius(12)

        Column({ space: 10 }) {
          Text('实验一：确定的内存差异')
            .width('100%')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
          Text('创建相同长度的 Int32Array 和 Float64Array，直接读取底层缓冲区 byteLength。')
            .width('100%')
            .fontSize(14)
            .lineHeight(22)
            .fontColor('#6B778C')
          Button('运行内存实验')
            .width('100%')
            .height(44)
            .enabled(!this.isRunning)
            .backgroundColor('#1677FF')
            .onClick(() => {
              this.runMemoryExperiment();
            })
          Text(this.memoryResult)
            .width('100%')
            .fontSize(14)
            .lineHeight(23)
            .fontColor('#344563')
        }
        .width('100%')
        .padding(16)
        .backgroundColor(Color.White)
        .borderRadius(12)

        Column({ space: 10 }) {
          Text('实验二：计算表现')
            .width('100%')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
          Text('A：混合数组使用单累加器；B：相同混合数组按奇偶进入双累加器；C：预先分类的两个数组分别累加。输入构造不计时。')
            .width('100%')
            .fontSize(14)
            .lineHeight(22)
            .fontColor('#6B778C')
          Button(this.isRunning ? '运行中…' : '运行计算实验')
            .width('100%')
            .height(44)
            .enabled(!this.isRunning)
            .backgroundColor('#7C5CFC')
            .onClick(() => {
              this.runCalculationExperiment();
            })
          Text(this.benchmarkResult)
            .width('100%')
            .fontSize(14)
            .lineHeight(23)
            .fontColor('#344563')
          Text('三组按六种先后顺序轮换。A 对 B 观察分类判断是否值得；A 对 C 观察数据天然分组时的理想收益。')
            .width('100%')
            .fontSize(13)
            .lineHeight(20)
            .fontColor('#E06C00')
        }
        .width('100%')
        .padding(16)
        .backgroundColor(Color.White)
        .borderRadius(12)
      }
      .width('100%')
      .padding(20)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F4F6FA')
  }
}
