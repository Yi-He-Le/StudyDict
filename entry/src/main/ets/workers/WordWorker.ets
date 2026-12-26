/**
 * 本地词库检索 Worker（子线程）
 * 对应开发要求：使用 Worker 处理实际业务任务，并将结果返回主线程更新界面。
 * 业务场景：输入联想。用户每次输入都会对词库做模糊匹配与打分排序，
 *          数据量增大后计算耗时上升，放在子线程可避免输入卡顿。
 */
import { ErrorEvent, MessageEvents, ThreadWorkerGlobalScope, worker } from '@kit.ArkTS';

interface WordLite {
  id: number;
  word: string;
  phoneticUK: string;
  phoneticUS: string;
  pos: string;
  trans: string;
  enDef: string;
  example: string;
  exampleCn: string;
  tags: string[];
  level: number;
}

interface SearchTask {
  keyword: string;
  words: WordLite[];
}

interface SearchOutput {
  keyword: string;
  items: WordLite[];
  cost: number;
}

const workerPort: ThreadWorkerGlobalScope = worker.workerPort;

/** 打分：完全匹配 > 前缀匹配 > 包含匹配 > 首字母相近 */
function scoreOf(word: string, keyword: string): number {
  const target: string = word.toLowerCase();
  if (target === keyword) {
    return 1000;
  }
  if (target.startsWith(keyword)) {
    return 800 - (target.length - keyword.length) * 2;
  }
  const index: number = target.indexOf(keyword);
  if (index >= 0) {
    return 600 - index * 10 - (target.length - keyword.length);
  }
  if (keyword.length >= 2 && target.indexOf(keyword.substring(0, 2)) === 0) {
    return 300;
  }
  return -1;
}

workerPort.onmessage = (event: MessageEvents) => {
  const startTime: number = Date.now();
  const task: SearchTask = event.data as SearchTask;
  const keyword: string = task.keyword.trim().toLowerCase();
  const hits: WordLite[] = [];
  if (keyword.length > 0) {
    // hits 与 scores 必须同步 push，保证插入排序时下标一一对应
    const scores: number[] = [];
    task.words.forEach((item: WordLite) => {
      const score: number = scoreOf(item.word, keyword);
      if (score >= 0) {
        hits.push(item);
        scores.push(score);
      }
    });
    // 按分数从高到低排序（简单插入排序，词库规模小且无额外依赖）
    for (let i = 1; i < hits.length; i++) {
      const currentWord: WordLite = hits[i];
      const currentScore: number = scores[i];
      let j: number = i - 1;
      while (j >= 0 && scores[j] < currentScore) {
        hits[j + 1] = hits[j];
        scores[j + 1] = scores[j];
        j = j - 1;
      }
      hits[j + 1] = currentWord;
      scores[j + 1] = currentScore;
    }
  }
  const output: SearchOutput = {
    keyword: task.keyword,
    items: hits.slice(0, 8),
    cost: Date.now() - startTime
  };
  workerPort.postMessage(output);
};

workerPort.onerror = (err: ErrorEvent) => {
  console.error(`[WordWorker] error: ${err.message}`);
};
