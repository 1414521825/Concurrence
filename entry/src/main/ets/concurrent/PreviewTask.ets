import { taskpool } from '@kit.ArkTS';

export interface PreviewTaskResult {
  itemId: string;
  processedFor: number;
  canceled: boolean;
  checksum: number;
}

@Concurrent
export function buildPreview(itemId: string, durationMs: number): PreviewTaskResult {
  const startedAt: number = Date.now();
  let checksum: number = 0;

  while (Date.now() - startedAt < durationMs) {
    for (let index: number = 0; index < 50000; index++) {
      checksum = (checksum + index + itemId.charCodeAt(0)) % 1000000007;
    }

    if (taskpool.Task.isCanceled()) {
      const processedFor: number = Date.now() - startedAt;
      try {
        taskpool.Task.sendData(itemId, processedFor);
      } catch (error) {
        console.error(`取消耗时上报失败：${error}`);
      }
      return {
        itemId: itemId,
        processedFor: processedFor,
        canceled: true,
        checksum: checksum
      };
    }
  }

  return {
    itemId: itemId,
    processedFor: Date.now() - startedAt,
    canceled: false,
    checksum: checksum
  };
}
