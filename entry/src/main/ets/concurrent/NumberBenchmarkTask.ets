export interface NumberBenchmarkResult {
  sampleCount: number;
  passes: number;
  rounds: number;
  valuesPerRound: number;
  mixedSingleTimes: number[];
  mixedDualTimes: number[];
  separatedTimes: number[];
  mixedSingleChecksum: number;
  mixedDualChecksum: number;
  separatedChecksum: number;
}

@Concurrent
export function runNumberBenchmark(sampleCount: number, passes: number, rounds: number,
  integerStep: number, floatingStep: number): NumberBenchmarkResult {
  const half: number = sampleCount / 2;
  const mixedValues: number[] = new Array<number>(sampleCount);
  const integerValues: number[] = new Array<number>(half);
  const floatingValues: number[] = new Array<number>(half);

  for (let index: number = 0; index < half; index++) {
    mixedValues[index * 2] = integerStep;
    mixedValues[index * 2 + 1] = floatingStep;
    integerValues[index] = integerStep;
    floatingValues[index] = floatingStep;
  }

  let warmupMixedSingle: number = 0;
  for (let index: number = 0; index < sampleCount; index++) {
    warmupMixedSingle += mixedValues[index];
  }

  let warmupInteger: number = 0;
  let warmupFloating: number = 0;
  for (let index: number = 0; index < sampleCount; index++) {
    if ((index & 1) === 0) {
      warmupInteger += mixedValues[index];
    } else {
      warmupFloating += mixedValues[index];
    }
  }
  const warmupMixedDual: number = warmupInteger + warmupFloating;

  let warmupSeparatedInteger: number = 0;
  let warmupSeparatedFloating: number = 0;
  for (let index: number = 0; index < half; index++) {
    warmupSeparatedInteger += integerValues[index];
  }
  for (let index: number = 0; index < half; index++) {
    warmupSeparatedFloating += floatingValues[index];
  }
  const warmupSeparated: number = warmupSeparatedInteger + warmupSeparatedFloating;

  const orderTable: number[] = [
    0, 1, 2,
    1, 2, 0,
    2, 0, 1,
    2, 1, 0,
    0, 2, 1,
    1, 0, 2
  ];
  const mixedSingleTimes: number[] = [];
  const mixedDualTimes: number[] = [];
  const separatedTimes: number[] = [];
  let mixedSingleChecksum: number = warmupMixedSingle;
  let mixedDualChecksum: number = warmupMixedDual;
  let separatedChecksum: number = warmupSeparated;

  for (let round: number = 0; round < rounds; round++) {
    const orderOffset: number = (round % 6) * 3;
    for (let position: number = 0; position < 3; position++) {
      const mode: number = orderTable[orderOffset + position];

      if (mode === 0) {
        let sum: number = round;
        const startedAt: number = Date.now();
        for (let pass: number = 0; pass < passes; pass++) {
          for (let index: number = 0; index < sampleCount; index++) {
            sum += mixedValues[index];
          }
        }
        mixedSingleTimes.push(Date.now() - startedAt);
        mixedSingleChecksum += sum;
      } else if (mode === 1) {
        let integerSum: number = round;
        let floatingSum: number = 0;
        const startedAt: number = Date.now();
        for (let pass: number = 0; pass < passes; pass++) {
          for (let index: number = 0; index < sampleCount; index++) {
            if ((index & 1) === 0) {
              integerSum += mixedValues[index];
            } else {
              floatingSum += mixedValues[index];
            }
          }
        }
        const sum: number = integerSum + floatingSum;
        mixedDualTimes.push(Date.now() - startedAt);
        mixedDualChecksum += sum;
      } else {
        let integerSum: number = round;
        let floatingSum: number = 0;
        const startedAt: number = Date.now();
        for (let pass: number = 0; pass < passes; pass++) {
          for (let index: number = 0; index < half; index++) {
            integerSum += integerValues[index];
          }
          for (let index: number = 0; index < half; index++) {
            floatingSum += floatingValues[index];
          }
        }
        const sum: number = integerSum + floatingSum;
        separatedTimes.push(Date.now() - startedAt);
        separatedChecksum += sum;
      }
    }
  }

  return {
    sampleCount: sampleCount,
    passes: passes,
    rounds: rounds,
    valuesPerRound: sampleCount * passes,
    mixedSingleTimes: mixedSingleTimes,
    mixedDualTimes: mixedDualTimes,
    separatedTimes: separatedTimes,
    mixedSingleChecksum: mixedSingleChecksum,
    mixedDualChecksum: mixedDualChecksum,
    separatedChecksum: separatedChecksum
  };
}
