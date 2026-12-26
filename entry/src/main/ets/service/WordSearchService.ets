/**
 * 本地检索服务（主线程侧 Worker 管理）
 * 负责创建 ThreadWorker、投递词库任务、接收结果并销毁线程；
 * 若 Worker 不可用则降级为主线程检索，保证输入联想始终可用。
 */
import { ErrorEvent, MessageEvents, worker } from '@kit.ArkTS';
import { SearchResult, Word } from '../model/Models';

interface SearchTask {
  keyword: string;
  words: Word[];
}

export class WordSearchService {
  private static readonly WORKER_PATH: string = 'entry/ets/workers/WordWorker.ets';

  static search(keyword: string, words: Word[]): Promise<SearchResult> {
    return new Promise<SearchResult>((resolve) => {
      const task: SearchTask = { keyword: keyword, words: words };
      try {
        const threadWorker: worker.ThreadWorker = new worker.ThreadWorker(WordSearchService.WORKER_PATH);
        threadWorker.onmessage = (event: MessageEvents) => {
          resolve(event.data as SearchResult);
          threadWorker.terminate();
        };
        threadWorker.onerror = (err: ErrorEvent) => {
          console.error(`[WordSearchService] worker error: ${err.message}`);
          resolve(WordSearchService.fallback(keyword, words));
          threadWorker.terminate();
        };
        threadWorker.postMessage(task);
      } catch (err) {
        console.error('[WordSearchService] create worker failed, fallback to main thread');
        resolve(WordSearchService.fallback(keyword, words));
      }
    });
  }

  /** 降级方案：主线程实现同样的打分规则 */
  private static fallback(keyword: string, words: Word[]): SearchResult {
    const startTime: number = Date.now();
    const key: string = keyword.trim().toLowerCase();
    const items: Word[] = [];
    if (key.length > 0) {
      words.forEach((item: Word) => {
        const target: string = item.word.toLowerCase();
        if (target.indexOf(key) >= 0) {
          items.push(item);
        }
      });
      items.sort((a: Word, b: Word) => {
        const aExact: number = a.word.toLowerCase() === key ? 0 : 1;
        const bExact: number = b.word.toLowerCase() === key ? 0 : 1;
        if (aExact !== bExact) {
          return aExact - bExact;
        }
        return a.word.length - b.word.length;
      });
    }
    return { keyword: keyword, items: items.slice(0, 8), cost: Date.now() - startTime };
  }
}
