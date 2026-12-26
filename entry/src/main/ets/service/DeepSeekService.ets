/**
 * DeepSeek AI 服务
 * 业务说明：接入 DeepSeek 官方 OpenAI 兼容接口（https://api.deepseek.com/chat/completions），
 *          提供两类能力：1) 词条 AI 深度讲解；2) AI 学习助手多轮对话。
 * 安全与降级：API Key 仅保存于本机首选项；未配置 Key 或网络/接口异常时，自动降级为
 *            「离线演示模式」（基于本地词库生成结构化讲解），保证模拟器无网络也可演示。
 */
import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PreferenceService, SettingsKeys } from './PreferenceService';
import { MockData } from '../model/MockData';
import { TranslateResult, Word } from '../model/Models';
import { TranslateService } from './TranslateService';

export interface AiMessage {
  role: string;     // system / user / assistant
  content: string;
}

export interface AiResult {
  ok: boolean;
  content: string;
  model: string;
  cost: number;
  message: string;
  demo: boolean;    // true 表示未调用真实模型，使用本地演示内容
  retryable: boolean;
}

interface DeepSeekMessage {
  role: string;
  content: string;
}

interface DeepSeekChoice {
  index?: number;
  message?: DeepSeekMessage;
  finish_reason?: string;
}

interface DeepSeekErrorDetail {
  message?: string;
  type?: string;
  code?: string;
}

interface DeepSeekErrorBody {
  error?: DeepSeekErrorDetail;
}

interface DeepSeekResponse {
  id?: string;
  model?: string;
  choices?: DeepSeekChoice[];
}

interface DeepSeekRequest {
  model: string;
  messages: DeepSeekMessage[];
  temperature: number;
  max_tokens: number;
  stream: boolean;
}

export class DeepSeekService {
  static readonly ENDPOINT: string = 'https://api.deepseek.com/chat/completions';
  static readonly MODEL_CHAT: string = 'deepseek-chat';
  static readonly MODEL_REASONER: string = 'deepseek-reasoner';
  static readonly MODEL_OPTIONS: string[] = ['deepseek-chat', 'deepseek-reasoner'];

  static apiKey(): string {
    return PreferenceService.getString(SettingsKeys.DEEPSEEK_KEY, '').trim();
  }

  static hasKey(): boolean {
    return DeepSeekService.apiKey().length > 0;
  }

  static maskKey(key: string): string {
    const text: string = key.trim();
    if (text.length <= 8) {
      return text.length === 0 ? '未配置' : '****';
    }
    return `${text.substring(0, 5)}****${text.substring(text.length - 4)}`;
  }

  static currentModel(): string {
    const model: string = PreferenceService.getString(SettingsKeys.DEEPSEEK_MODEL, DeepSeekService.MODEL_CHAT);
    return DeepSeekService.MODEL_OPTIONS.indexOf(model) >= 0 ? model : DeepSeekService.MODEL_CHAT;
  }

  static modelLabel(model: string): string {
    return model === DeepSeekService.MODEL_REASONER ? 'DeepSeek Reasoner（深度推理）' : 'DeepSeek Chat（快速对话）';
  }

  /** 真实请求 DeepSeek；未配置 Key 时直接返回 NO_KEY，由上层降级演示 */
  private static async request(messages: AiMessage[], temperature: number,
    maxTokens: number): Promise<AiResult> {
    const key: string = DeepSeekService.apiKey();
    if (key.length === 0) {
      return {
        ok: false, content: '', model: '', cost: 0,
        message: '未配置 DeepSeek API Key', demo: false, retryable: false
      };
    }
    const model: string = DeepSeekService.currentModel();
    const startTime: number = Date.now();
    const body: DeepSeekRequest = {
      model: model,
      messages: messages,
      temperature: temperature,
      max_tokens: maxTokens,
      stream: false
    };
    const header: Record<string, string> = {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${key}`
    };
    const options: http.HttpRequestOptions = {
      method: http.RequestMethod.POST,
      header: header,
      extraData: JSON.stringify(body),
      connectTimeout: 15000,
      readTimeout: 60000,
      expectDataType: http.HttpDataType.STRING
    };
    const request: http.HttpRequest = http.createHttp();
    try {
      const response: http.HttpResponse = await request.request(DeepSeekService.ENDPOINT, options);
      const cost: number = Date.now() - startTime;
      const text: string = response.result as string;
      if (response.responseCode !== http.ResponseCode.OK) {
        return {
          ok: false, content: '', model: model, cost: cost,
          message: DeepSeekService.errorText(response.responseCode, text),
          demo: false, retryable: response.responseCode >= 500 || response.responseCode === 429
        };
      }
      const data: DeepSeekResponse = JSON.parse(text) as DeepSeekResponse;
      const choices: DeepSeekChoice[] = data.choices === undefined ? [] : data.choices;
      const first: DeepSeekChoice | undefined = choices.length > 0 ? choices[0] : undefined;
      const content: string = first === undefined || first.message === undefined ||
      first.message.content === undefined ? '' : first.message.content.trim();
      if (content.length === 0) {
        return {
          ok: false, content: '', model: model, cost: cost,
          message: '模型返回了空内容，请重试', demo: false, retryable: true
        };
      }
      return {
        ok: true, content: content, model: model, cost: cost,
        message: `DeepSeek · ${model} · ${(cost / 1000).toFixed(2)}s`,
        demo: false, retryable: false
      };
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[DeepSeekService] request failed: ${e.code} ${e.message}`);
      return {
        ok: false, content: '', model: model, cost: Date.now() - startTime,
        message: `AI 请求失败（${e.code !== undefined ? e.code : '网络异常'}），请检查网络或 API Key`,
        demo: false, retryable: true
      };
    } finally {
      request.destroy();
    }
  }

  private static errorText(code: number, body: string): string {
    let detail: string = '';
    try {
      const parsed: DeepSeekErrorBody = JSON.parse(body) as DeepSeekErrorBody;
      if (parsed.error !== undefined && parsed.error.message !== undefined) {
        detail = parsed.error.message;
      }
    } catch (e) {
      detail = '';
    }
    if (code === 401) {
      return 'API Key 无效或已失效（401），请到设置检查 Key';
    }
    if (code === 402) {
      return 'DeepSeek 账户余额不足（402），请充值后重试';
    }
    if (code === 429) {
      return '请求过于频繁（429），请稍后再试';
    }
    if (code >= 500) {
      return `DeepSeek 服务暂时不可用（${code}），请稍后重试`;
    }
    return `DeepSeek 请求失败（HTTP ${code}）${detail.length > 0 ? '：' + detail : ''}`;
  }

  /** 测试连通性：保存 Key 后调用，发送极小请求 */
  static async testConnection(): Promise<AiResult> {
    const result: AiResult = await DeepSeekService.request([
      { role: 'system', content: '你是一个连通性测试助手。' },
      { role: 'user', content: '只回复两个字：可用' }
    ], 0, 16);
    if (result.ok && !result.demo) {
      result.content = '连接成功，模型已可用';
      result.message = `已连通 ${result.model} · ${(result.cost / 1000).toFixed(2)}s`;
    }
    return result;
  }

  /** 词条 AI 深度讲解 */
  static async explainWord(word: Word): Promise<AiResult> {
    if (!DeepSeekService.hasKey()) {
      return DeepSeekService.demoResult(DeepSeekService.demoExplain(word));
    }
    const system: string = '你是一位耐心、专业的英语词汇老师，正在给中国大学生讲解单词。' +
      '请使用简体中文，按【核心释义】【记忆技巧】【常见搭配】【易混辨析】【拓展例句】五个小标题输出，' +
      '每部分简洁实用，总字数控制在 350 字以内；不要使用 markdown 代码块或井号标题。';
    const prompt: string = `请讲解单词：${word.word} ${word.phoneticUK}，${word.pos} ${word.trans}；` +
      `词库标签：${word.tags.join('、')}；内置例句：${word.example}（${word.exampleCn}）。` +
      '请补充更有画面感的记忆技巧、2~3 个高频搭配、1 个易混词辨析和 1 个新例句。';
    const messages: AiMessage[] = [
      { role: 'system', content: system },
      { role: 'user', content: prompt }
    ];
    const result: AiResult = await DeepSeekService.request(messages, 1.1, 750);
    if (!result.ok) {
      // 网络或接口失败时给出本地演示内容，同时在 message 中保留失败原因，界面可重试
      const fallback: AiResult = DeepSeekService.demoResult(DeepSeekService.demoExplain(word));
      fallback.message = `${result.message} · 已展示离线演示内容`;
      fallback.retryable = result.retryable;
      return fallback;
    }
    return result;
  }

  /** AI 学习助手多轮对话 */
  static async assistantReply(history: AiMessage[], prompt: string, goalName: string,
    dailyGoal: number): Promise<AiResult> {
    if (!DeepSeekService.hasKey()) {
      return DeepSeekService.demoResult(DeepSeekService.demoAssistant(prompt, goalName, dailyGoal));
    }
    const model: string = DeepSeekService.currentModel();
    const system: string = `你是「轻词典」App 内置的 AI 英语学习助手，接入了 DeepSeek 模型。` +
      `用户当前备考目标：${goalName}，每日建议学习 ${dailyGoal} 个单词。` +
      '请用简体中文回答，语气亲切、条理清晰，回答控制在 350 字以内，可举 1~2 个英文例句；' +
      '不要使用 markdown 代码块或井号标题，用换行和短横线分段即可。';
    const messages: AiMessage[] = [{ role: 'system', content: system }];
    // 仅保留最近 8 条历史，避免请求体过大
    const start: number = history.length > 8 ? history.length - 8 : 0;
    for (let i = start; i < history.length; i++) {
      messages.push({ role: history[i].role, content: history[i].content });
    }
    messages.push({ role: 'user', content: prompt });
    const result: AiResult = await DeepSeekService.request(messages, 1.2, 900);
    if (!result.ok) {
      const fallback: AiResult = DeepSeekService.demoResult(
        DeepSeekService.demoAssistant(prompt, goalName, dailyGoal));
      fallback.message = `${result.message} · 已切换离线演示回答`;
      fallback.retryable = result.retryable;
      return fallback;
    }
    return result;
  }

  private static demoResult(content: string): AiResult {
    return {
      ok: true, content: content, model: 'offline-demo', cost: 0,
      message: '离线演示模式 · 在设置中配置 DeepSeek API Key 后可联网生成',
      demo: true, retryable: false
    };
  }

  /** 离线演示：基于本地词库生成结构化词条讲解 */
  static demoExplain(word: Word): string {
    const related: Word[] = MockData.words().filter((item: Word) => {
      return item.word !== word.word && item.tags.some((tag: string) => word.tags.indexOf(tag) >= 0);
    }).slice(0, 2);
    const peer: string = related.length > 0 ? related.map((item: Word) => `${item.word}（${item.trans}）`).join('、') : '同主题词汇';
    const tagText: string = word.tags.join(' / ');
    const scene: string = word.exampleCn.replace(/[。.!！?？]+$/g, '');
    return `【核心释义】\n${word.word} ${word.phoneticUK}（美 ${word.phoneticUS}），${word.pos} ${word.trans}。\n\n` +
      `【记忆技巧】\n把 ${word.word} 放进例句场景里记：${scene}。先读出声，再遮住中文回译「${word.example}」，能复述出来就记住了。\n\n` +
      `【常见搭配】\n结合释义“${word.trans}”，重点掌握 ${word.word} 与名词、动词的固定组合，以及它在 ${tagText} 语境中的高频用法。\n\n` +
      `【易混辨析】\n可对比同标签词：${peer}，注意词性与使用场景的差别。\n\n` +
      `【拓展例句】\n${word.example}\n${word.exampleCn}`;
  }

  /** 离线演示：本地问答兜底（识别词库单词 / 中文翻译 / 学习计划 / 通用引导） */
  static demoAssistant(prompt: string, goalName: string, dailyGoal: number): string {
    const text: string = prompt.trim();
    const lower: string = text.toLowerCase();
    const tokens: string[] = lower.split(/[^a-zA-Z'-]+/);
    for (let i = 0; i < tokens.length; i++) {
      if (tokens[i].length < 2) {
        continue;
      }
      const hit: Word | undefined = MockData.wordOf(tokens[i]);
      if (hit !== undefined) {
        return `${DeepSeekService.demoExplain(hit)}\n\n—— 以上为离线演示内容（未配置 DeepSeek API Key）。`;
      }
    }
    if (/[\u4e00-\u9fa5]/.test(text)) {
      const result: TranslateResult = TranslateService.translate(text, 'zh', 'en');
      if (result.ok && result.target.length > 0) {
        return `【本地翻译】\n${text} → ${result.target}\n\n补充：${goalName}备考中，把这类表达放进例句里练习效果更好。\n\n—— 以上为离线演示内容（未配置 DeepSeek API Key）。`;
      }
    }
    if (text.indexOf('计划') >= 0 || text.indexOf('备考') >= 0 || text.indexOf('怎么学') >= 0) {
      return `【${goalName} 备考建议】\n` +
        `1. 每天新学 ${dailyGoal} 词，用「每日一词」和词库积累核心词；\n` +
        `2. 每天复习 2 倍新词量，在生词本里标记已掌握，优先攻克未掌握词；\n` +
        `3. 每周做 1 套真题，把生词收藏后进入复习中心过一遍；\n` +
        `4. 用「AI 学习助手」随时问词义辨析和造句。\n\n` +
        `—— 以上为离线演示内容（未配置 DeepSeek API Key）。`;
    }
    return `当前是离线演示模式：尚未在「设置 → DeepSeek AI」中配置 API Key。\n\n` +
      `我已经内置了本地能力，可以试着问我：\n` +
      `- 输入一个单词，如 “讲解 abandon”\n` +
      `- 输入中文句子，如 “每天进步一点点” 让我翻译\n` +
      `- 问 “${goalName}怎么制定备考计划”\n\n` +
      `配置 DeepSeek API Key 后，我会由 DeepSeek 大模型实时回答任何英语学习问题。`;
  }
}
