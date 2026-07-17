export interface ComputeResult {
  id: number;
  startTime: number;
  endTime: number;
  sum: number;
}

@Concurrent
export function computeSum(end: number): number {
  let sum: number = 0;
  for (let i = 0; i < end; i++) {
    sum += i;
  }
  return sum;
}

@Concurrent
export function computeSumWithTiming(id: number, end: number): ComputeResult {
  const startTime: number = Date.now();
  let sum: number = 0;

  for (let i = 0; i < end; i++) {
    sum += i;
  }

  return {
    id,
    startTime,
    endTime: Date.now(),
    sum
  };
}
