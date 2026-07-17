export interface ComputeResult {
  startTime: number;
  endTime: number;
  sum: number;
}

@Concurrent
export function computeSumWithTiming(end: number): ComputeResult {
  const startTime: number = Date.now();
  let sum: number = 0;

  for (let i = 0; i < end; i++) {
    sum += i;
  }

  return {
    startTime,
    endTime: Date.now(),
    sum
  };
}
