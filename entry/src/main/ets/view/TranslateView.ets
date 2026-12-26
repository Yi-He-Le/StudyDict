/**
 * 翻译视图（翻译 Tab · 有道风格）
 * 覆盖能力：语言方向切换与动画、输入校验、异步翻译状态、条件渲染（未翻译/翻译中/结果/未收录）、
 *          单词词典卡片（音标/词性/释义/例句/标签）、逐词对照、收藏到生词本、复制译文、
 *          翻译历史持久化（首选项）、快捷示例。
 */
import { pasteboard } from '@kit.BasicServicesKit';
import { router } from '@kit.ArkUI';
import { AppColor, AppSize, DateUtil } from '../common/Theme';
import { TagChip } from '../components/CommonWidgets';
import { TranslateHistoryItem, TranslateResult, TranslateToken, Word, WordBookItem } from '../model/Models';
import { TranslateService } from '../service/TranslateService';
import { PreferenceService } from '../service/PreferenceService';
import { RdbService } from '../service/RdbService';
import { EmitterBus } from '../service/EmitterBus';

const HISTORY_KEY: string = 'translateHistoryV2';

interface QuickItem {
  text: string;
  lang: string;
}

const QUICK_ITEMS: QuickItem[] = [
  { text: 'strong', lang: 'en' },
  { text: 'abandon', lang: 'en' },
  { text: 'beautiful', lang: 'en' },
  { text: '学习', lang: 'zh' },
  { text: 'practice makes perfect', lang: 'en' }
];

@Component
export struct TranslateView {
  @State fromLang: string = 'en';
  @State input: string = '';
  @State result: TranslateResult | null = null;
  @State translating: boolean = false;
  @State errorMsg: string = '';
  @State copied: boolean = false;
  @State cardScale: number = 0.96;
  @State favorited: boolean = false;
  @State swapAngle: number = 0;
  @State history: TranslateHistoryItem[] = [];

  private readonly maxLength: number = 200;
  /** 翻译请求序号：输入/切换语言/清空后丢弃过期的异步结果，避免旧结果覆盖新内容 */
  private reqSeq: number = 0;
  /** 收藏操作锁：防止连点重复加入/删除 */
  private favBusy: boolean = false;

  aboutToAppear(): void {
    this.loadHistory();
  }

  loadHistory(): void {
    const raw: string = PreferenceService.getString(HISTORY_KEY, '');
    if (raw.length === 0) {
      this.history = [];
      return;
    }
    try {
      this.history = JSON.parse(raw) as TranslateHistoryItem[];
    } catch (err) {
      this.history = [];
    }
  }

  saveHistory(res: TranslateResult): void {
    const item: TranslateHistoryItem = {
      id: `${Date.now()}`,
      source: res.source,
      target: res.target,
      fromLabel: res.fromLabel,
      toLabel: res.toLabel,
      time: DateUtil.timeText()
    };
    const next: TranslateHistoryItem[] = [item];
    this.history.forEach((old: TranslateHistoryItem) => {
      if (old.source !== item.source && next.length < 20) {
        next.push(old);
      }
    });
    this.history = next;
    PreferenceService.putValue(HISTORY_KEY, JSON.stringify(next));
  }

  clearHistory(): void {
    this.history = [];
    PreferenceService.putValue(HISTORY_KEY, '[]');
  }

  setLang(lang: string): void {
    if (this.fromLang === lang) {
      return;
    }
    this.fromLang = lang;
    this.reqSeq = this.reqSeq + 1;
    this.translating = false;
    this.result = null;
    this.errorMsg = '';
    this.copied = false;
    this.favorited = false;
  }

  swapLang(): void {
    this.swapAngle = this.swapAngle + 180;
    this.reqSeq = this.reqSeq + 1;
    this.translating = false;
    this.fromLang = TranslateService.swap(this.fromLang);
    if (this.result !== null && this.result.ok) {
      this.input = this.result.target;
    }
    this.result = null;
    this.errorMsg = '';
    this.copied = false;
    this.favorited = false;
  }

  validate(text: string): string {
    const raw: string = text.trim();
    if (raw.length === 0) {
      return '请先输入需要翻译的内容';
    }
    if (raw.length > this.maxLength) {
      return `内容过长，请控制在 ${this.maxLength} 个字符以内`;
    }
    return '';
  }

  startTranslate(text: string): void {
    const error: string = this.validate(text);
    this.errorMsg = error;
    if (error.length > 0) {
      this.getUIContext().getPromptAction().showToast({ message: error, duration: 1800 });
      return;
    }
    const raw: string = text.trim();
    this.input = raw;
    this.translating = true;
    this.result = null;
    this.copied = false;
    this.favorited = false;
    const to: string = this.fromLang === 'en' ? 'zh' : 'en';
    const seq: number = this.reqSeq + 1;
    this.reqSeq = seq;
    // 异步时序：让「翻译中」状态可见
    setTimeout(() => {
      if (seq !== this.reqSeq) {
        return;
      }
      const res: TranslateResult = TranslateService.translate(raw, this.fromLang, to);
      this.translating = false;
      this.result = res;
      if (res.ok) {
        this.cardScale = 0.96;
        this.getUIContext().animateTo({ duration: 260, curve: Curve.EaseOut }, () => {
          this.cardScale = 1;
        });
        this.saveHistory(res);
        if (res.word !== null) {
          this.checkFavorite(res.word.word);
        }
      } else {
        this.errorMsg = res.message;
      }
    }, 280);
  }

  async checkFavorite(word: string): Promise<void> {
    const fav: boolean = await RdbService.isFavorite(word);
    // 异步返回时若结果已经切换为别的单词，丢弃旧状态避免覆盖
    if (this.result !== null && this.result.word !== null && this.result.word.word === word) {
      this.favorited = fav;
    }
  }

  clearInput(): void {
    this.reqSeq = this.reqSeq + 1;
    this.translating = false;
    this.input = '';
    this.result = null;
    this.errorMsg = '';
    this.copied = false;
    this.favorited = false;
  }

  copyResult(): void {
    if (this.result === null || !this.result.ok) {
      return;
    }
    const data: pasteboard.PasteData =
      pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.result.target);
    pasteboard.getSystemPasteboard().setData(data).then(() => {
      this.copied = true;
      this.getUIContext().getPromptAction().showToast({ message: '译文已复制', duration: 1500 });
      setTimeout(() => {
        this.copied = false;
      }, 1500);
    }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: '复制失败', duration: 1500 });
    });
  }

  async toggleFavorite(): Promise<void> {
    if (this.result === null || this.result.word === null || this.favBusy) {
      return;
    }
    this.favBusy = true;
    const current: Word = this.result.word;
    try {
      if (this.favorited) {
        const list: WordBookItem[] = await RdbService.queryWordBook();
        const hit: WordBookItem | undefined = list.find((item: WordBookItem) => item.word === current.word);
        if (hit !== undefined) {
          const rows: number = await RdbService.deleteWord(hit.id);
          if (rows <= 0) {
            this.getUIContext().getPromptAction().showToast({ message: '移出生词本失败，请重试', duration: 1500 });
            return;
          }
        }
        if (this.isCurrentWord(current.word)) {
          this.favorited = false;
        }
        this.getUIContext().getPromptAction().showToast({ message: '已移出生词本', duration: 1500 });
      } else {
        const item: WordBookItem = {
          id: 0, wordId: current.id, word: current.word, trans: current.trans,
          phonetic: current.phoneticUK, addedAt: DateUtil.nowDateTime(), mastered: 0, reviewCount: 0
        };
        const rowId: number = await RdbService.addWord(item);
        if (rowId <= 0) {
          this.getUIContext().getPromptAction().showToast({ message: '加入生词本失败，请重试', duration: 1500 });
          return;
        }
        if (this.isCurrentWord(current.word)) {
          this.favorited = true;
        }
        this.getUIContext().getPromptAction().showToast({ message: '已加入生词本', duration: 1500 });
      }
      EmitterBus.publish(EmitterBus.EVENT_WORD_BOOK_CHANGED, current.word);
    } finally {
      this.favBusy = false;
    }
  }

  /** 当前翻译结果是否仍为指定单词 */
  private isCurrentWord(word: string): boolean {
    return this.result !== null && this.result.word !== null && this.result.word.word === word;
  }

  openDetail(word: string): void {
    router.pushUrl({ url: 'pages/WordDetailPage', params: { word: word, from: 'translate' } });
  }

  historyTap(item: TranslateHistoryItem): void {
    this.fromLang = item.fromLabel === '英语' ? 'en' : 'zh';
    this.startTranslate(item.source);
  }

  @Builder
  header() {
    Row() {
      Column() {
        Text('文本翻译')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColor.TEXT)
        Text('单词 · 短语 · 短句，离线也能查')
          .fontSize(11)
          .fontColor(AppColor.SUB)
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row({ space: 5 }) {
        Circle().width(6).height(6).fill(AppColor.SUCCESS)
        Text('离线词典')
          .fontSize(10)
          .fontColor(AppColor.SUCCESS)
      }
      .padding({ left: 9, right: 9, top: 6, bottom: 6 })
      .backgroundColor('#E8F8F1')
      .borderRadius(12)
    }
    .width('100%')
  }

  @Builder
  langBar() {
    Row() {
      Text('英 → 中')
        .fontSize(13)
        .fontWeight(this.fromLang === 'en' ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.fromLang === 'en' ? Color.White : AppColor.SUB)
        .textAlign(TextAlign.Center)
        .height(38)
        .layoutWeight(1)
        .backgroundColor(this.fromLang === 'en' ? AppColor.PRIMARY : Color.Transparent)
        .borderRadius(12)
        .onClick(() => {
          this.setLang('en');
        })

      Row() {
        Text('⇄')
          .fontSize(16)
          .fontColor(AppColor.PRIMARY)
          .fontWeight(FontWeight.Bold)
          .rotate({ angle: this.swapAngle })
          .animation({ duration: 320, curve: Curve.EaseInOut })
      }
      .width(44)
      .height(38)
      .justifyContent(FlexAlign.Center)
      .onClick(() => {
        this.swapLang();
      })

      Text('中 → 英')
        .fontSize(13)
        .fontWeight(this.fromLang === 'zh' ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.fromLang === 'zh' ? Color.White : AppColor.SUB)
        .textAlign(TextAlign.Center)
        .height(38)
        .layoutWeight(1)
        .backgroundColor(this.fromLang === 'zh' ? AppColor.PRIMARY : Color.Transparent)
        .borderRadius(12)
        .onClick(() => {
          this.setLang('zh');
        })
    }
    .width('100%')
    .padding(4)
    .backgroundColor(AppColor.CARD)
    .borderRadius(16)
    .shadow({ radius: 14, color: '#142F6BFF', offsetY: 4 })
  }

  @Builder
  inputCard() {
    Column() {
      Row() {
        Text(this.fromLang === 'en' ? '输入英文' : '输入中文')
          .fontSize(11)
          .fontColor(AppColor.MUTED)
        Blank()
        Text(`${this.input.length} / ${this.maxLength}`)
          .fontSize(10)
          .fontColor(this.input.length > this.maxLength ? AppColor.DANGER : AppColor.MUTED)
      }
      .width('100%')

      TextArea({
        placeholder: this.fromLang === 'en' ? '输入单词或句子，如 strong / I love you' : '输入中文词语或句子，如 学习 / 熟能生巧',
        text: this.input
      })
        .height(104)
        .width('100%')
        .backgroundColor(Color.Transparent)
        .fontSize(16)
        .placeholderColor('#B6BFCD')
        .padding({ left: 0, right: 0, top: 8, bottom: 4 })
        .onChange((value: string) => {
          this.input = value;
          if (this.errorMsg.length > 0) {
            this.errorMsg = '';
          }
        })

      Row() {
        if (this.errorMsg.length > 0) {
          Text(this.errorMsg)
            .fontSize(11)
            .fontColor(AppColor.DANGER)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        } else {
          Text(this.fromLang === 'en' ? '支持单词、短语与短句' : '支持常用中文词与短语')
            .fontSize(10)
            .fontColor('#B0B9C6')
            .layoutWeight(1)
        }
        if (this.input.length > 0) {
          Text('清空')
            .fontSize(11)
            .fontColor(AppColor.PRIMARY)
            .padding({ left: 10, right: 2, top: 2, bottom: 2 })
            .onClick(() => {
              this.clearInput();
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 10 })
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 14, color: '#102F6BFF', offsetY: 4 })
  }

  @Builder
  translateButton() {
    Button(this.translating ? '翻译中…' : '开始翻译')
      .width('100%')
      .height(48)
      .fontSize(15)
      .fontWeight(FontWeight.Medium)
      .fontColor(Color.White)
      .borderRadius(16)
      .backgroundColor(AppColor.PRIMARY)
      .linearGradient({
        angle: 90,
        colors: [[AppColor.PRIMARY, 0], ['#5B8CFF', 1]]
      })
      .shadow({ radius: 16, color: '#333366FF', offsetY: 6 })
      .enabled(!this.translating)
      .onClick(() => {
        this.startTranslate(this.input);
      })
  }

  @Builder
  wordBlock(word: Word) {
    Column() {
      Row() {
        Text(word.word)
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColor.TEXT)
        Text(word.pos)
          .fontSize(11)
          .fontColor(AppColor.PURPLE)
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
          .backgroundColor('#F4F0FF')
          .borderRadius(8)
          .margin({ left: 8 })
      }
      .alignItems(VerticalAlign.Center)

      Text(`英 ${word.phoneticUK}   美 ${word.phoneticUS}`)
        .fontSize(11)
        .fontColor(AppColor.SUB)
        .margin({ top: 5 })

      Text(word.trans)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .lineHeight(24)
        .margin({ top: 10 })

      Divider().color(AppColor.LINE).strokeWidth(1).margin({ top: 12 })

      Text('英文释义')
        .fontSize(11)
        .fontColor(AppColor.MUTED)
        .margin({ top: 12 })
      Text(word.enDef)
        .fontSize(12)
        .fontColor(AppColor.SUB)
        .lineHeight(18)
        .margin({ top: 4 })

      Column() {
        Text(word.example)
          .fontSize(12)
          .fontColor(AppColor.TEXT)
          .lineHeight(18)
        Text(word.exampleCn)
          .fontSize(11)
          .fontColor(AppColor.SUB)
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(10)
      .backgroundColor(AppColor.PRIMARY_SOFT)
      .borderRadius(12)
      .margin({ top: 10 })

      Row({ space: 6 }) {
        ForEach(word.tags, (tag: string) => {
          TagChip({ text: tag })
        }, (tag: string) => tag)
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  tokenBlock(res: TranslateResult) {
    Column() {
      Text(res.target)
        .fontSize(res.word !== null ? 22 : 17)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .lineHeight(26)
        .width('100%')

      if (res.tokens.length > 0) {
        Text('逐词对照')
          .fontSize(11)
          .fontColor(AppColor.MUTED)
          .margin({ top: 14 })
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(res.tokens, (token: TranslateToken, index: number) => {
            Column() {
              Text(token.source)
                .fontSize(11)
                .fontColor(token.hit ? AppColor.SUB : AppColor.MUTED)
                .maxLines(1)
              Text(token.hit && token.target.length > 0 ? token.target : '—')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(token.hit ? AppColor.TEXT : AppColor.MUTED)
                .margin({ top: 2 })
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Center)
            .constraintSize({ maxWidth: 120 })
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .margin({ right: 6, bottom: 6 })
            .backgroundColor(token.hit ? AppColor.FIELD : '#FAFBFC')
            .borderRadius(10)
          }, (token: TranslateToken, index: number) => `${index}-${token.source}`)
        }
        .width('100%')
        .margin({ top: 8 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  resultCard(res: TranslateResult) {
    Column() {
      Row() {
        TagChip({ text: `${res.fromLabel} → ${res.toLabel}` })
        Blank()
        Text(`${res.cost} ms · ${res.message}`)
          .fontSize(10)
          .fontColor(AppColor.MUTED)
      }
      .width('100%')

      Divider().color(AppColor.LINE).strokeWidth(1).margin({ top: 12, bottom: 12 })

      if (res.word !== null) {
        this.wordBlock(res.word)
      } else {
        this.tokenBlock(res)
      }

      Row({ space: 8 }) {
        Button(this.copied ? '已复制' : '复制译文')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .height(38)
          .layoutWeight(1)
          .borderRadius(12)
          .backgroundColor(this.copied ? '#E8F8F1' : AppColor.PRIMARY_LIGHT)
          .fontColor(this.copied ? AppColor.SUCCESS : AppColor.PRIMARY)
          .onClick(() => {
            this.copyResult();
          })

        if (res.word !== null) {
          Button(this.favorited ? '★ 已收藏' : '☆ 收藏')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .height(38)
            .layoutWeight(1)
            .borderRadius(12)
            .backgroundColor(this.favorited ? '#FFF6E5' : AppColor.PRIMARY)
            .fontColor(this.favorited ? AppColor.WARN : Color.White)
            .onClick(() => {
              this.toggleFavorite();
            })
        }

        if (res.word !== null) {
          Button('查词详情')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .height(38)
            .layoutWeight(1)
            .borderRadius(12)
            .backgroundColor('#F1F5FF')
            .fontColor(AppColor.PRIMARY)
            .onClick(() => {
              if (res.word !== null) {
                this.openDetail(res.word.word);
              }
            })
        }
      }
      .width('100%')
      .margin({ top: 14 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 16, color: '#122F6BFF', offsetY: 5 })
    .scale({ x: this.cardScale, y: this.cardScale })
  }

  @Builder
  noResultCard(res: TranslateResult) {
    Column() {
      Row() {
        Text(res.typo === true ? '✏️' : '🔎')
          .fontSize(22)
          .width(46)
          .height(46)
          .textAlign(TextAlign.Center)
          .backgroundColor(res.typo === true ? '#FFF4E5' : AppColor.PRIMARY_SOFT)
          .borderRadius(16)
        Column() {
          Text(res.typo === true ? '检测到拼写错误' : '没找到匹配的释义')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(res.typo === true ? AppColor.WARN : AppColor.TEXT)
          Text(res.message)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ top: 3 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 10 })
      }
      .width('100%')

      if (res.suggestions.length > 0) {
        Text(res.typo === true ? '点击正确写法重新翻译' : '试试这些相近词条')
          .fontSize(11)
          .fontColor(AppColor.MUTED)
          .margin({ top: 12 })
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(res.suggestions, (item: string) => {
            Text(item)
              .fontSize(12)
              .fontColor(AppColor.PRIMARY)
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .backgroundColor(AppColor.PRIMARY_SOFT)
              .borderRadius(12)
              .margin({ right: 8, top: 8 })
              .onClick(() => {
                this.startTranslate(item);
              })
          }, (item: string) => item)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 12, color: '#102F6BFF', offsetY: 4 })
  }

  @Builder
  quickSection() {
    Column() {
      Text('试试这些')
        .fontSize(12)
        .fontColor(AppColor.SUB)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(QUICK_ITEMS, (item: QuickItem) => {
          Text(item.text)
            .fontSize(12)
            .fontColor(AppColor.TEXT)
            .padding({ left: 12, right: 12, top: 7, bottom: 7 })
            .margin({ right: 8, top: 8 })
            .backgroundColor(AppColor.CARD)
            .borderRadius(14)
            .onClick(() => {
              this.fromLang = item.lang;
              this.startTranslate(item.text);
            })
        }, (item: QuickItem) => item.text)
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 4, right: 4 })
  }

  @Builder
  historySection() {
    Column() {
      Row() {
        Text('最近翻译')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColor.TEXT)
        Blank()
        Text('清空')
          .fontSize(11)
          .fontColor(AppColor.SUB)
          .onClick(() => {
            this.clearHistory();
          })
      }
      .width('100%')
      .margin({ bottom: 2 })

      ForEach(this.history.slice(0, 6), (item: TranslateHistoryItem) => {
        Row() {
          Column() {
            Row() {
              Text(item.source)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColor.TEXT)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .constraintSize({ maxWidth: 180 })
              Text(`${item.fromLabel} → ${item.toLabel}`)
                .fontSize(10)
                .fontColor(AppColor.MUTED)
                .margin({ left: 6 })
            }
            Text(item.target)
              .fontSize(11)
              .fontColor(AppColor.SUB)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 3 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Text(item.time)
            .fontSize(10)
            .fontColor(AppColor.MUTED)
        }
        .width('100%')
        .padding({ top: 10, bottom: 10 })
        .border({ width: { bottom: 1 }, color: AppColor.LINE })
        .onClick(() => {
          this.historyTap(item);
        })
      }, (item: TranslateHistoryItem) => item.id)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 12, color: '#0D2F6BFF', offsetY: 4 })
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        this.header()
        this.langBar()
        this.inputCard()
        this.translateButton()

        if (this.translating) {
          Row({ space: 8 }) {
            LoadingProgress().width(18).height(18).color(AppColor.PRIMARY)
            Text('正在查询词典引擎…')
              .fontSize(12)
              .fontColor(AppColor.SUB)
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ top: 8 })
        } else if (this.result === null) {
          Column() {
            Text('🌐')
              .fontSize(30)
              .margin({ bottom: 8 })
            Text('输入内容后点击「开始翻译」')
              .fontSize(13)
              .fontColor(AppColor.TEXT)
            Text('支持单词释义、短语直译与逐词对照翻译')
              .fontSize(11)
              .fontColor(AppColor.MUTED)
              .margin({ top: 4 })
          }
          .width('100%')
          .padding({ top: 22, bottom: 22 })
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)
        } else if (this.result.ok) {
          this.resultCard(this.result)
        } else {
          this.noResultCard(this.result)
        }

        this.quickSection()

        if (this.history.length > 0) {
          this.historySection()
        }

        Text('翻译引擎：本地词典 + 常用短语 · 离线可用')
          .fontSize(10)
          .fontColor('#B0B9C6')
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 4, bottom: 20 })
      }
      .width('100%')
      .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 6 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
