/**
 * 业务数据模型
 * 说明：统一使用 interface + 显式类型，既满足 ArkTS 静态检查，也便于与 RDB 字段映射。
 */

/** 词条 */
export interface Word {
  id: number;
  word: string;
  phoneticUK: string;
  phoneticUS: string;
  pos: string;          // 词性，如 v. / n. / adj.
  trans: string;        // 中文释义
  enDef: string;        // 英文释义
  example: string;      // 英文例句
  exampleCn: string;    // 例句译文
  tags: string[];       // CET4 / CET6 / 考研 / 高频
  level: number;        // 难度 1~3
}

/** 生词本记录（对应 RDB 表 word_book） */
export interface WordBookItem {
  id: number;
  wordId: number;
  word: string;
  trans: string;
  phonetic: string;
  addedAt: string;
  mastered: number;     // 0 未掌握 / 1 已掌握
  reviewCount: number;
}

/** 查询历史（对应 RDB 表 search_history） */
export interface SearchHistoryItem {
  id: number;
  keyword: string;
  time: string;
  hit: number;          // 1 命中词库 / 0 未命中
}

/** 每日一句 */
export interface Sentence {
  id: number;
  en: string;
  cn: string;
  author: string;
  tag: string;
}

/** 热搜词 */
export interface HotWord {
  word: string;
  trans: string;
  trend: number;
}

/** 翻译逐词对照项 */
export interface TranslateToken {
  source: string;
  target: string;
  pos: string;
  hit: boolean;
}

/** 翻译结果（含词典释义与逐词对照，供翻译页展示） */
export interface TranslateResult {
  ok: boolean;
  source: string;
  target: string;
  fromLabel: string;
  toLabel: string;
  engine: string;
  cost: number;
  message: string;
  word: Word | null;
  tokens: TranslateToken[];
  suggestions: string[];
  /** 是否因检测到拼写错误而中止翻译（true 时 target 为空，suggestions 为正确写法） */
  typo?: boolean;
}

/** 翻译历史记录（首选项 JSON 持久化） */
export interface TranslateHistoryItem {
  id: string;
  source: string;
  target: string;
  fromLabel: string;
  toLabel: string;
  time: string;
}

/** 首页跳转词条详情的入参 */
export interface WordParam {
  word: string;
  from: string;
}

/** 词条详情返回给上一页的结果 */
export interface WordBackResult {
  word: string;
  favorited: boolean;
  action: string;
  /** 本次返回的时间戳：用于识别同一次返回参数被 onPageShow 重复读取 */
  at?: number;
}

/** 复习中心 Want 参数 */
export interface ReviewWantParam {
  mode: string;
  count: number;
  from: string;
}

/** 复习中单个单词 */
export interface ReviewWord {
  id: number;
  word: string;
  trans: string;
  phonetic: string;
  reviewCount: number;
}

/** 复习结果页入参 */
export interface ReviewResultParam {
  known: number;
  unknown: number;
  total: number;
  seconds: number;
  mode: string;
}

/** 统计卡片数据 */
export interface StatItem {
  label: string;
  value: string;
  unit: string;
}

/** 本地检索结果（Worker 返回） */
export interface SearchResult {
  keyword: string;
  items: Word[];
  cost: number;
}

/** HTTP 查词结果 */
export interface WordFetchResult {
  ok: boolean;
  word: Word | null;
  online: boolean;
  /** 接口正常响应但未收录该词（区别于网络请求失败） */
  notFound: boolean;
  message: string;
  cost: number;
}
