@Concurrent
export function runTaskWithPossibleError(shouldFail: boolean): string {
  if (shouldFail) {
    throw new Error('TaskPool 任务主动抛出异常');
  }
  return 'TaskPool 正常任务执行成功';
}
