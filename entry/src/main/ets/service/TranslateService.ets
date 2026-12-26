/**
 * 翻译服务（本地词典引擎 · 有道风格）
 * 能力：
 *   1) 英→中：单词/短语精确释义（返回词条详情与逐词对照）、句子逐词+短语匹配；
 *   2) 中→英：常用短语直译、词条释义反查、句子最长匹配切分；
 *   3) 未收录时给出相近词建议；
 *   4) 全部本地离线完成，并记录真实耗时供界面展示。
 */
import { PhraseItem } from '../model/DictionaryData';
import { MockData } from '../model/MockData';
import { TranslateResult, TranslateToken, Word } from '../model/Models';

interface DictIndex {
  words: Word[];
  byWord: Map<string, Word>;
  phraseEn: Map<string, string>;
  phraseZh: Map<string, string>;
  segZh: Map<string, string>;
  helperZh: Map<string, string>;
}

interface SuggestItem {
  word: string;
  score: number;
}

interface NearPhrase {
  phrase: string;
  detail: string;
}

export class TranslateService {
  private static indexCache: DictIndex | null = null;
  private static irregularCache: Map<string, string> | null = null;

  private static index(): DictIndex {
    if (TranslateService.indexCache !== null) {
      return TranslateService.indexCache;
    }
    const words: Word[] = MockData.words();
    const byWord: Map<string, Word> = new Map<string, Word>();
    const phraseEn: Map<string, string> = new Map<string, string>();
    const phraseZh: Map<string, string> = new Map<string, string>();
    const segZh: Map<string, string> = new Map<string, string>();
    const helperZh: Map<string, string> = new Map<string, string>();

    words.forEach((w: Word) => {
      byWord.set(w.word.toLowerCase(), w);
      segZh.set(w.trans, w.word);
      const segs: string[] = w.trans.split(/[；;，,、]/);
      segs.forEach((seg: string) => {
        const s: string = seg.trim();
        if (s.length >= 2 && !segZh.has(s)) {
          segZh.set(s, w.word);
        }
      });
    });
    MockData.phrases().forEach((p: PhraseItem) => {
      phraseEn.set(p.en.toLowerCase(), p.zh);
      phraseZh.set(p.zh, p.en);
    });
    // 中文常用虚词/代词
    helperZh.set('我', 'I');
    helperZh.set('你', 'you');
    helperZh.set('他', 'he');
    helperZh.set('她', 'she');
    helperZh.set('它', 'it');
    helperZh.set('我们', 'we');
    helperZh.set('你们', 'you');
    helperZh.set('他们', 'they');
    helperZh.set('很', 'very');
    helperZh.set('不', 'not');
    helperZh.set('是', 'is');
    helperZh.set('在', 'in');
    helperZh.set('和', 'and');
    helperZh.set('会', 'can');
    helperZh.set('能', 'can');
    helperZh.set('想', 'want to');
    helperZh.set('要', 'want to');
    helperZh.set('的', '');

    const idx: DictIndex = {
      words: words,
      byWord: byWord,
      phraseEn: phraseEn,
      phraseZh: phraseZh,
      segZh: segZh,
      helperZh: helperZh
    };
    TranslateService.indexCache = idx;
    return idx;
  }

  /** 英中互换 */
  static swap(from: string): string {
    return from === 'en' ? 'zh' : 'en';
  }

  static translate(text: string, from: string, to: string): TranslateResult {
    const startTime: number = Date.now();
    const source: string = text.trim();
    const fromLabel: string = from === 'en' ? '英语' : '中文';
    const toLabel: string = to === 'en' ? '英语' : '中文';
    if (source.length === 0) {
      return {
        ok: false, source: '', target: '', fromLabel: fromLabel, toLabel: toLabel,
        engine: '本地词典引擎', cost: 0, message: '请输入需要翻译的内容',
        word: null, tokens: [], suggestions: []
      };
    }
    if (from === 'en') {
      return TranslateService.translateEn(source, startTime, fromLabel, toLabel);
    }
    return TranslateService.translateZh(source, startTime, fromLabel, toLabel);
  }

  private static translateEn(source: string, startTime: number, fromLabel: string,
    toLabel: string): TranslateResult {
    const idx: DictIndex = TranslateService.index();
    const lower: string = source.toLowerCase().replace(/\s+/g, ' ').trim();
    const engine: string = '本地词典引擎 · Mock';

    // 1) 常用短语精确匹配
    const phrase: string | undefined = idx.phraseEn.get(lower);
    if (phrase !== undefined) {
      return {
        ok: true, source: source, target: phrase, fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime, message: '短语直译',
        word: null,
        tokens: [{ source: source, target: phrase, pos: 'phr.', hit: true }],
        suggestions: []
      };
    }

    // 2) 单词精确匹配（返回完整词典释义）；未命中时尝试词形还原（makes→make / studies→study / went→go）
    let word: Word | undefined = idx.byWord.get(lower);
    let lemmaNote: string = '';
    if (word === undefined && !lower.includes(' ')) {
      const lemma: Word | undefined = TranslateService.lookupLemma(lower, idx);
      if (lemma !== undefined) {
        word = lemma;
        lemmaNote = ' · 词形还原';
      }
    }
    if (word !== undefined) {
      return {
        ok: true, source: source, target: word.trans, fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime, message: `词典释义${lemmaNote}`,
        word: word,
        tokens: [{ source: source, target: word.trans, pos: word.pos, hit: true }],
        suggestions: []
      };
    }

    const rawTokens: string[] = lower.replace(/[^a-z\s'-]/g, ' ').split(/\s+/)
      .filter((t: string) => t.length > 0);

    // 3) 单个词未收录：给出拼写建议
    if (rawTokens.length <= 1) {
      const query: string = rawTokens.length === 1 ? rawTokens[0] : lower;
      const suggestions: string[] = TranslateService.suggestEn(query, idx);
      return {
        ok: false, source: source, target: '', fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime,
        message: suggestions.length > 0 ? '本地词库未收录该词，试试这些相近词条' : '本地词库暂未收录该表达',
        word: null, tokens: [], suggestions: suggestions
      };
    }

    // 4) 整句疑似把已知短语拼错：不自动纠正、不输出译文，先提示拼写错误并给出正确写法
    const near: NearPhrase | null = TranslateService.nearPhrase(rawTokens, idx);
    if (near !== null) {
      return {
        ok: false, source: source, target: '', fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime, typo: true,
        message: `拼写有误：${near.detail}（未翻译，请确认正确写法）`,
        word: null, tokens: [], suggestions: [near.phrase]
      };
    }

    // 5) 句子：短语精确匹配 + 逐词翻译（含词形还原）
    const tokens: TranslateToken[] = [];
    const hits: string[] = [];
    const missedTokens: string[] = [];
    let missed: number = 0;
    let i: number = 0;
    while (i < rawTokens.length) {
      let matched: boolean = false;
      const maxLen: number = Math.min(4, rawTokens.length - i);
      for (let len: number = maxLen; len >= 1; len--) {
        const key: string = rawTokens.slice(i, i + len).join(' ');
        const zh: string | undefined = idx.phraseEn.get(key);
        if (zh !== undefined) {
          tokens.push({ source: key, target: zh, pos: len > 1 ? 'phr.' : '', hit: true });
          hits.push(zh);
          i += len;
          matched = true;
          break;
        }
      }
      if (matched) {
        continue;
      }
      const token: string = rawTokens[i];
      let item: Word | undefined = idx.byWord.get(token);
      if (item === undefined) {
        item = TranslateService.lookupLemma(token, idx);
      }
      if (item !== undefined) {
        tokens.push({ source: token, target: item.trans, pos: item.pos, hit: true });
        hits.push(item.trans);
      } else {
        tokens.push({ source: token, target: '', pos: '', hit: false });
        missedTokens.push(token);
        missed++;
      }
      i++;
    }

    // 句中有未收录词且疑似拼写错误（与词库中某词编辑距离为 1）：不输出“猜出来的译文”，提示正确写法
    if (missedTokens.length > 0) {
      const fixes: string[] = [];
      const correctedTokens: string[] = [];
      const kept: string[] = [];
      rawTokens.forEach((tk: string) => {
        if (missedTokens.indexOf(tk) >= 0 && kept.indexOf(tk) < 0) {
          const fix: string | undefined = TranslateService.closestWord(tk, idx);
          if (fix !== undefined) {
            kept.push(tk);
            fixes.push(`${tk} → ${fix}`);
            correctedTokens.push(fix);
            return;
          }
        }
        correctedTokens.push(tk);
      });
      if (fixes.length > 0) {
        return {
          ok: false, source: source, target: '', fromLabel: fromLabel, toLabel: toLabel,
          engine: engine, cost: Date.now() - startTime, typo: true,
          message: `拼写有误：${fixes.join('，')}（未翻译，请确认正确写法）`,
          word: null, tokens: [], suggestions: [correctedTokens.join(' ')]
        };
      }
    }

    if (hits.length === 0) {
      return {
        ok: false, source: source, target: '', fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime,
        message: '本地词库暂未收录该表达，可尝试更短的短语或单个单词',
        word: null, tokens: tokens, suggestions: []
      };
    }

    const message: string = missed > 0
      ? '部分词语未收录，已翻译可识别的内容'
      : '逐词对照翻译完成';

    return {
      ok: true, source: source, target: hits.join(''), fromLabel: fromLabel, toLabel: toLabel,
      engine: engine, cost: Date.now() - startTime,
      message: message,
      word: null, tokens: tokens, suggestions: []
    };
  }

  private static translateZh(source: string, startTime: number, fromLabel: string,
    toLabel: string): TranslateResult {
    const idx: DictIndex = TranslateService.index();
    const engine: string = '本地词典引擎 · Mock';

    // 1) 中文短语直译
    const phrase: string | undefined = idx.phraseZh.get(source);
    if (phrase !== undefined) {
      return {
        ok: true, source: source, target: phrase, fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime, message: '短语直译',
        word: null,
        tokens: [{ source: source, target: phrase, pos: 'phr.', hit: true }],
        suggestions: []
      };
    }

    // 2) 词条释义反查（单词级）
    const directWordKey: string | undefined = idx.segZh.get(source);
    if (directWordKey !== undefined) {
      const word: Word | undefined = idx.byWord.get(directWordKey);
      const target: string = word !== undefined ? word.word : directWordKey;
      return {
        ok: true, source: source, target: target, fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime, message: '词典释义',
        word: word !== undefined ? word : null,
        tokens: [{ source: source, target: target, pos: word !== undefined ? word.pos : '', hit: true }],
        suggestions: []
      };
    }

    // 3) 句子：最长匹配切分
    const tokens: TranslateToken[] = [];
    const hits: string[] = [];
    let skipped: number = 0;
    let i: number = 0;
    while (i < source.length) {
      let matched: boolean = false;
      const maxLen: number = Math.min(8, source.length - i);
      for (let len: number = maxLen; len >= 1; len--) {
        const sub: string = source.substring(i, i + len);
        let target: string | undefined = idx.phraseZh.get(sub);
        let pos: string = 'phr.';
        if (target === undefined) {
          const seg: string | undefined = idx.segZh.get(sub);
          if (seg !== undefined) {
            const w: Word | undefined = idx.byWord.get(seg);
            target = w !== undefined ? w.word : seg;
            pos = w !== undefined ? w.pos : '';
          }
        }
        if (target === undefined && len === 1) {
          target = idx.helperZh.get(sub);
          pos = '';
        }
        if (target !== undefined) {
          tokens.push({ source: sub, target: target, pos: pos, hit: true });
          if (target.length > 0) {
            hits.push(target);
          }
          i += len;
          matched = true;
          break;
        }
      }
      if (!matched) {
        tokens.push({ source: source.substring(i, i + 1), target: '', pos: '', hit: false });
        skipped++;
        i++;
      }
    }

    if (hits.length === 0) {
      const suggestions: string[] = TranslateService.suggestZh(source, idx);
      return {
        ok: false, source: source, target: '', fromLabel: fromLabel, toLabel: toLabel,
        engine: engine, cost: Date.now() - startTime,
        message: '本地词库暂未收录该表达，可尝试常用短语或单个词',
        word: null, tokens: [], suggestions: suggestions
      };
    }

    return {
      ok: true, source: source, target: hits.join(' '), fromLabel: fromLabel, toLabel: toLabel,
      engine: engine, cost: Date.now() - startTime,
      message: skipped > 0 ? '部分文字未匹配，已翻译可识别的内容' : '逐词对照翻译完成',
      word: null, tokens: tokens, suggestions: []
    };
  }

  /** 常见不规则词形 → 原形（用于词形还原） */
  private static irregularMap(): Map<string, string> {
    if (TranslateService.irregularCache !== null) {
      return TranslateService.irregularCache;
    }
    const m: Map<string, string> = new Map<string, string>();
    const pairs: string[][] = [
      ['am', 'be'], ['is', 'be'], ['are', 'be'], ['was', 'be'], ['were', 'be'], ['been', 'be'],
      ['has', 'have'], ['had', 'have'], ['having', 'have'],
      ['does', 'do'], ['did', 'do'], ['done', 'do'], ['doing', 'do'],
      ['went', 'go'], ['gone', 'go'], ['came', 'come'], ['saw', 'see'], ['seen', 'see'],
      ['got', 'get'], ['gotten', 'get'], ['gave', 'give'], ['given', 'give'],
      ['took', 'take'], ['taken', 'take'], ['knew', 'know'], ['known', 'know'],
      ['said', 'say'], ['made', 'make'], ['thought', 'think'], ['felt', 'feel'],
      ['kept', 'keep'], ['found', 'find'], ['told', 'tell'], ['spoke', 'speak'],
      ['spoken', 'speak'], ['wrote', 'write'], ['written', 'write'], ['ate', 'eat'],
      ['eaten', 'eat'], ['drank', 'drink'], ['slept', 'sleep'], ['ran', 'run'],
      ['bought', 'buy'], ['taught', 'teach'], ['children', 'child'], ['men', 'man'],
      ['women', 'woman'], ['better', 'good'], ['best', 'good'], ['worse', 'bad'],
      ['worst', 'bad'], ['read', 'read']
    ];
    pairs.forEach((p: string[]) => {
      m.set(p[0], p[1]);
    });
    TranslateService.irregularCache = m;
    return m;
  }

  /** 词形还原后查词：makes→make, studied→study, stopped→stop, running→run, went→go */
  private static lookupLemma(token: string, idx: DictIndex): Word | undefined {
    let t: string = token.toLowerCase();
    if (t.endsWith("'s") && t.length > 2) {
      t = t.substring(0, t.length - 2);
    }
    const direct: Word | undefined = idx.byWord.get(t);
    if (direct !== undefined) {
      return direct;
    }
    const irregular: string | undefined = TranslateService.irregularMap().get(t);
    if (irregular !== undefined) {
      return idx.byWord.get(irregular);
    }
    const tryWord = (candidate: string): Word | undefined => idx.byWord.get(candidate);

    if (t.length > 4 && t.endsWith('ies')) {
      const w: Word | undefined = tryWord(`${t.substring(0, t.length - 3)}y`);
      if (w !== undefined) {
        return w;
      }
    }
    if (t.length > 4 && t.endsWith('ied')) {
      const w: Word | undefined = tryWord(`${t.substring(0, t.length - 3)}y`);
      if (w !== undefined) {
        return w;
      }
    }
    if (t.length > 3 && t.endsWith('es')) {
      let w: Word | undefined = tryWord(t.substring(0, t.length - 2));
      if (w === undefined) {
        w = tryWord(t.substring(0, t.length - 1));
      }
      if (w !== undefined) {
        return w;
      }
    }
    if (t.length > 3 && t.endsWith('s') && !t.endsWith('ss')) {
      const w: Word | undefined = tryWord(t.substring(0, t.length - 1));
      if (w !== undefined) {
        return w;
      }
    }
    if (t.length > 4 && t.endsWith('ed')) {
      const base: string = t.substring(0, t.length - 2);
      const cands: string[] = [base, `${base}e`];
      if (base.length > 2 && base.charAt(base.length - 1) === base.charAt(base.length - 2)) {
        cands.push(base.substring(0, base.length - 1));
      }
      for (const cand of cands) {
        const w: Word | undefined = tryWord(cand);
        if (w !== undefined) {
          return w;
        }
      }
    }
    if (t.length > 5 && t.endsWith('ing')) {
      const base: string = t.substring(0, t.length - 3);
      const cands: string[] = [base, `${base}e`];
      if (base.length > 2 && base.charAt(base.length - 1) === base.charAt(base.length - 2)) {
        cands.push(base.substring(0, base.length - 1));
      }
      for (const cand of cands) {
        const w: Word | undefined = tryWord(cand);
        if (w !== undefined) {
          return w;
        }
      }
    }
    return undefined;
  }

  /** 编辑距离：用于拼写容错与相近词推荐 */
  private static levenshtein(a: string, b: string): number {
    const m: number = a.length;
    const n: number = b.length;
    if (m === 0) {
      return n;
    }
    if (n === 0) {
      return m;
    }
    const prev: number[] = [];
    const cur: number[] = [];
    for (let j: number = 0; j <= n; j++) {
      prev.push(j);
    }
    for (let i: number = 1; i <= m; i++) {
      cur.length = 0;
      cur.push(i);
      for (let j: number = 1; j <= n; j++) {
        const cost: number = a.charAt(i - 1) === b.charAt(j - 1) ? 0 : 1;
        const del: number = prev[j] + 1;
        const ins: number = cur[j - 1] + 1;
        const sub: number = prev[j - 1] + cost;
        let best: number = del < ins ? del : ins;
        if (sub < best) {
          best = sub;
        }
        cur.push(best);
      }
      for (let j: number = 0; j <= n; j++) {
        prev[j] = cur[j];
      }
    }
    return prev[n];
  }

  /** 整句与已知短语仅差一处拼写：practice makeds perfect / pratice makes perfect → 返回正确短语与差异说明（只提示，不自动翻译） */
  private static nearPhrase(span: string[], idx: DictIndex): NearPhrase | null {
    if (span.length < 2) {
      return null;
    }
    let best: NearPhrase | null = null;
    idx.phraseEn.forEach((zh: string, en: string) => {
      if (best !== null) {
        return;
      }
      const parts: string[] = en.split(' ');
      if (parts.length !== span.length) {
        return;
      }
      let total: number = 0;
      const diffs: string[] = [];
      for (let k: number = 0; k < parts.length; k++) {
        const d: number = TranslateService.levenshtein(span[k], parts[k]);
        if (d > 1) {
          return;
        }
        if (d === 1) {
          total += 1;
          diffs.push(`${span[k]} → ${parts[k]}`);
        }
      }
      // 只提示“整体仅一处拼写错误”的短语，避免误判
      if (total === 1) {
        best = { phrase: en, detail: diffs.join('，') };
      }
    });
    return best;
  }

  /** 单个未收录词的最近正确拼写（仅接受编辑距离为 1 的词，找不到返回 undefined） */
  private static closestWord(token: string, idx: DictIndex): string | undefined {
    if (token.length < 3) {
      return undefined;
    }
    let best: string | undefined = undefined;
    let bestDist: number = 2;
    idx.words.forEach((item: Word) => {
      const w: string = item.word.toLowerCase();
      if (w === token) {
        return;
      }
      const d: number = TranslateService.levenshtein(token, w);
      if (d < bestDist) {
        bestDist = d;
        best = item.word;
      }
    });
    return best;
  }

  private static suggestEn(key: string, idx: DictIndex): string[] {
    const k: string = key.trim().toLowerCase();
    if (k.length === 0) {
      return [];
    }
    const scored: SuggestItem[] = [];
    idx.words.forEach((item: Word) => {
      const w: string = item.word.toLowerCase();
      if (w === k) {
        return;
      }
      const dist: number = TranslateService.levenshtein(k, w);
      const prefixHit: boolean = w.startsWith(k) || (k.length >= 3 && k.startsWith(w));
      if (dist <= 2 || prefixHit) {
        scored.push({ word: item.word, score: prefixHit ? dist - 0.5 : dist });
      }
    });
    scored.sort((a: SuggestItem, b: SuggestItem) => a.score - b.score);
    const list: string[] = [];
    scored.forEach((s: SuggestItem) => {
      if (list.length < 5) {
        list.push(s.word);
      }
    });
    return list;
  }

  private static suggestZh(source: string, idx: DictIndex): string[] {
    const list: string[] = [];
    if (source.length < 2) {
      return list;
    }
    const probe: string = source.substring(0, 2);
    idx.words.forEach((item: Word) => {
      if (list.length >= 5) {
        return;
      }
      if (item.trans.indexOf(probe) >= 0) {
        list.push(item.word);
      }
    });
    return list;
  }
}
