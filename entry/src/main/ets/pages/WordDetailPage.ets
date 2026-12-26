/**
 * 词条详情页（查词核心页面）
 * 覆盖能力：
 *   1) 接收首页路由参数（word / from），返回时通过 router.back 携带收藏结果；
 *   2) 条件渲染：加载中 / 未收录 / 正常词条，三种状态分别对应不同界面；
 *   3) HTTP 在线释义 + 请求失败降级为本地词库，并给出错误提示与重试；
 *   4) 收藏（RDB 写入 / 删除）+ 收藏按钮缩放动画 + Emitter 通知其他页面；
 *   5) 循环渲染相关词列表、生命周期 aboutToAppear / aboutToDisappear。
 */
import { router } from '@kit.ArkUI';
import { AppColor, AppSize, DateUtil } from '../common/Theme';
import { EmptyState, LevelDots, LoadingView, SectionHeader, TagChip } from '../components/CommonWidgets';
import { Word, WordBookItem, WordFetchResult, WordParam } from '../model/Models';
import { MockData } from '../model/MockData';
import { RdbService } from '../service/RdbService';
import { HttpService } from '../service/HttpService';
import { PreferenceService, SettingsKeys } from '../service/PreferenceService';
import { EmitterBus } from '../service/EmitterBus';
import { AiResult, DeepSeekService } from '../service/DeepSeekService';
import { SpeechService } from '../service/SpeechService';

const EMPTY_WORD: Word = {
  id: 0, word: '', phoneticUK: '', phoneticUS: '', pos: '', trans: '',
  enDef: '', example: '', exampleCn: '', tags: [], level: 1
};

@Entry
@Component
struct WordDetailPage {
  @State word: Word | null = null;
  @State keyword: string = '';
  @State from: string = 'home';
  @State loading: boolean = true;
  @State notFound: boolean = false;
  @State favorited: boolean = false;
  @State online: boolean = false;
  @State netMessage: string = '';
  @State netNotFound: boolean = false;
  @State retrying: boolean = false;
  @State favScale: number = 1;
  @State related: Word[] = [];
  @State aiLoading: boolean = false;
  @State aiContent: string = '';
  @State aiMeta: string = '';
  @State aiDemo: boolean = false;
  @State aiError: string = '';

  /** 收藏操作进行中：防止连点造成重复加入/删除 */
  /** 当前展示的词条（非空安全访问），供 @Builder 直接读取状态，保证在线释义返回后界面刷新 */
  private safeWord(): Word {
    return this.word === null ? EMPTY_WORD : this.word;
  }

  private favBusy: boolean = false;
  private changed: boolean = false;
  private pageAlive: boolean = true;
  private autoSpoken: boolean = false;

  aboutToAppear(): void {
    this.pageAlive = true;
    const params: WordParam = router.getParams() as WordParam;
    if (params !== undefined && params !== null && params.word !== undefined) {
      this.keyword = params.word.toLowerCase();
      this.from = params.from === undefined ? 'home' : params.from;
    }
    this.loadWord();
  }

  aboutToDisappear(): void {
    this.pageAlive = false;
    SpeechService.shutdown();
    console.info('[WordDetailPage] aboutToDisappear, 释放页面状态');
  }

  /** 系统返回键与左上角返回保持一致，确保收藏结果参数能回传给主页面 */
  onBackPress(): boolean {
    this.goBack();
    return true;
  }

  /** 先出本地释义保证秒开，再用 HTTP 在线释义校正；失败则提示并允许重试 */
  async loadWord(): Promise<void> {
    this.loading = true;
    this.notFound = false;
    this.online = false;
    this.netNotFound = false;
    this.autoSpoken = false;
    this.aiLoading = false;
    this.aiContent = '';
    this.aiMeta = '';
    this.aiError = '';
    this.aiDemo = false;
    const local: Word | undefined = MockData.wordOf(this.keyword);
    if (local !== undefined) {
      this.word = local;
      this.loading = false;
      this.buildRelated(local);
    }
    this.favorited = await RdbService.isFavorite(this.keyword);
    if (!this.pageAlive) {
      return;
    }

    const host: string = PreferenceService.getString(SettingsKeys.API_HOST, HttpService.DEFAULT_HOST);
    const result: WordFetchResult = await HttpService.fetchWord(host, this.keyword);
    if (!this.pageAlive) {
      return;
    }
    if (result.ok && result.word !== null) {
      this.word = result.word;
      this.online = true;
      this.netNotFound = false;
      this.netMessage = `在线释义 · ${result.cost}ms`;
      this.buildRelated(result.word);
    } else {
      this.online = false;
      this.netNotFound = result.notFound;
      this.netMessage = result.message;
      if (local === undefined) {
        this.notFound = true;
      }
    }
    this.loading = false;
    await this.autoAddIfNeeded();
    this.autoSpeakIfNeeded();
  }

  /** 若开启「自动发音」，进入词条详情自动朗读一次当前单词 */
  private autoSpeakIfNeeded(): void {
    if (this.word === null || this.autoSpoken || !this.pageAlive) {
      return;
    }
    if (!PreferenceService.getBoolean(SettingsKeys.AUTO_SPEAK, true)) {
      return;
    }
    this.autoSpoken = true;
    SpeechService.speak(this.word.word);
  }

  /** 手动点击朗读按钮：设备不支持时给出明确提示 */
  private async speakCurrent(): Promise<void> {
    if (this.word === null) {
      return;
    }
    const ok: boolean = await SpeechService.speak(this.word.word);
    if (!ok) {
      this.getUIContext().getPromptAction().showToast({
        message: '当前设备暂不支持语音朗读，可参考音标发音',
        duration: 1800
      });
    }
  }

  /** 仅重新请求在线释义，不重置已加载的词条与 AI 讲解；带重试中状态与结果提示 */
  async retryOnline(): Promise<void> {
    if (this.retrying) {
      return;
    }
    this.retrying = true;
    const host: string = PreferenceService.getString(SettingsKeys.API_HOST, HttpService.DEFAULT_HOST);
    const result: WordFetchResult = await HttpService.fetchWord(host, this.keyword);
    if (!this.pageAlive) {
      return;
    }
    this.retrying = false;
    if (result.ok && result.word !== null) {
      this.word = result.word;
      this.online = true;
      this.netNotFound = false;
      this.netMessage = `在线释义 · ${result.cost}ms`;
      this.buildRelated(result.word);
      this.getUIContext().getPromptAction().showToast({ message: '已切换为在线释义', duration: 1600 });
    } else {
      this.online = false;
      this.netNotFound = result.notFound;
      this.netMessage = result.message;
      this.getUIContext().getPromptAction().showToast({ message: result.message, duration: 2200 });
    }
  }

  /** 若开启「查词自动加入生词本」，首次查看时自动收藏 */
  async autoAddIfNeeded(): Promise<void> {
    if (this.word === null || this.favorited || this.favBusy) {
      return;
    }
    const autoAdd: boolean = PreferenceService.getBoolean(SettingsKeys.AUTO_ADD_BOOK, false);
    if (!autoAdd) {
      return;
    }
    const ok: boolean = await this.addToBook(this.word);
    if (ok) {
      this.getUIContext().getPromptAction().showToast({ message: '已按设置自动加入生词本', duration: 1500 });
    }
  }

  /** 调用 DeepSeek 对当前词条做深度讲解；未配置 Key 或失败时由服务层给出离线演示内容 */
  async runAiExplain(): Promise<void> {
    if (this.word === null || this.aiLoading) {
      return;
    }
    this.aiLoading = true;
    this.aiError = '';
    const result: AiResult = await DeepSeekService.explainWord(this.word);
    if (!this.pageAlive) {
      return;
    }
    this.aiLoading = false;
    this.aiContent = result.content;
    this.aiMeta = result.message;
    this.aiDemo = result.demo;
    this.aiError = result.ok ? '' : result.message;
  }

  buildRelated(current: Word): void {
    const all: Word[] = MockData.words();
    const list: Word[] = [];
    all.forEach((item: Word) => {
      if (item.id === current.id) {
        return;
      }
      const shared: boolean = item.tags.some((tag: string) => current.tags.indexOf(tag) >= 0);
      if (shared && list.length < 3) {
        list.push(item);
      }
    });
    this.related = list;
  }

  async addToBook(current: Word): Promise<boolean> {
    const item: WordBookItem = {
      id: 0,
      wordId: current.id,
      word: current.word,
      trans: current.trans,
      phonetic: current.phoneticUK,
      addedAt: DateUtil.nowDateTime(),
      mastered: 0,
      reviewCount: 0
    };
    const rowId: number = await RdbService.addWord(item);
    if (rowId <= 0) {
      return false;
    }
    this.favorited = true;
    this.changed = true;
    EmitterBus.publish(EmitterBus.EVENT_WORD_BOOK_CHANGED, current.word);
    return true;
  }

  async removeFromBook(current: Word): Promise<boolean> {
    const list: WordBookItem[] = await RdbService.queryWordBook();
    const hit: WordBookItem | undefined = list.find((item: WordBookItem) => item.word === current.word);
    if (hit !== undefined) {
      const rows: number = await RdbService.deleteWord(hit.id);
      if (rows <= 0) {
        return false;
      }
    }
    this.favorited = false;
    this.changed = true;
    EmitterBus.publish(EmitterBus.EVENT_WORD_BOOK_CHANGED, current.word);
    return true;
  }

  async toggleFavorite(): Promise<void> {
    if (this.word === null || this.favBusy) {
      return;
    }
    this.favBusy = true;
    // 收藏按钮缩放反馈动画
    this.getUIContext().animateTo({ duration: 160, curve: Curve.EaseOut }, () => {
      this.favScale = 1.28;
    });
    setTimeout(() => {
      if (!this.pageAlive) {
        return;
      }
      this.getUIContext().animateTo({ duration: 200, curve: Curve.Friction }, () => {
        this.favScale = 1;
      });
    }, 170);

    try {
      if (this.favorited) {
        const ok: boolean = await this.removeFromBook(this.word);
        if (ok) {
          this.getUIContext().getPromptAction().showToast({ message: '已移出生词本', duration: 1500 });
        } else {
          this.getUIContext().getPromptAction().showToast({ message: '移出生词本失败，请重试', duration: 1500 });
        }
      } else {
        const ok: boolean = await this.addToBook(this.word);
        if (ok) {
          this.getUIContext().getPromptAction().showToast({ message: '已加入生词本', duration: 1500 });
        } else {
          this.getUIContext().getPromptAction().showToast({ message: '加入生词本失败，请重试', duration: 1500 });
        }
      }
    } finally {
      this.favBusy = false;
    }
  }

  goBack(): void {
    if (this.changed) {
      router.back({
        url: 'pages/Index',
        params: { word: this.keyword, favorited: this.favorited, action: 'favorite', at: Date.now() }
      });
    } else {
      router.back();
    }
  }

  @Builder
  header() {
    Row() {
      Text('‹')
        .fontSize(24)
        .fontColor(AppColor.TEXT)
        .width(34)
        .height(34)
        .textAlign(TextAlign.Center)
        .backgroundColor(AppColor.CARD)
        .borderRadius(17)
        .shadow({ radius: 8, color: '#0D000000', offsetY: 2 })
        .onClick(() => {
          this.goBack();
        })
      Text('词条释义')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Text('网络释义')
        .fontSize(11)
        .fontColor(AppColor.PRIMARY)
        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
        .backgroundColor(AppColor.PRIMARY_LIGHT)
        .borderRadius(14)
        .onClick(() => {
          router.pushUrl({
            url: 'pages/WebDictPage',
            params: { word: this.keyword, from: 'detail' }
          });
        })
    }
    .width('100%')
    .height(56)
    .padding({ left: 12, right: AppSize.PAGE_PADDING })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  wordHeader() {
    Column() {
      Row() {
        Column() {
          Row({ space: 8 }) {
            Text(this.safeWord().word)
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColor.TEXT)
            Text('🔊')
              .fontSize(16)
              .width(34)
              .height(34)
              .textAlign(TextAlign.Center)
              .backgroundColor(AppColor.PRIMARY_LIGHT)
              .borderRadius(17)
              .onClick(() => {
                this.speakCurrent();
              })
          }
          .alignItems(VerticalAlign.Center)

          Column({ space: 3 }) {
            Text(`英 ${this.safeWord().phoneticUK}`)
              .fontSize(11)
              .fontColor(AppColor.SUB)
            Text(`美 ${this.safeWord().phoneticUS}`)
              .fontSize(11)
              .fontColor(AppColor.SUB)
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ top: 6 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column() {
          Text(this.favorited ? '★' : '☆')
            .fontSize(24)
            .fontColor(this.favorited ? AppColor.WARN : '#C7CEDB')
            .width(46)
            .height(46)
            .textAlign(TextAlign.Center)
            .backgroundColor(this.favorited ? '#FFF6E5' : '#F4F7FC')
            .borderRadius(23)
            .scale({ x: this.favScale, y: this.favScale })
          Text(this.favorited ? '已收藏' : '收藏')
            .fontSize(9)
            .fontColor(AppColor.SUB)
            .margin({ top: 4 })
        }
        .onClick(() => {
          this.toggleFavorite();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Row({ space: 6 }) {
        Text(this.safeWord().pos)
          .fontSize(11)
          .fontColor(AppColor.PURPLE)
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .backgroundColor('#F4F0FF')
          .borderRadius(8)
        Text(this.safeWord().trans)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColor.TEXT)
          .lineHeight(24)
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .margin({ top: 14 })

      Row({ space: 6 }) {
        ForEach(this.safeWord().tags, (tag: string) => {
          TagChip({ text: tag })
        }, (tag: string) => tag)
        Blank()
        LevelDots({ level: this.safeWord().level })
        Text('难度')
          .fontSize(9)
          .fontColor(AppColor.SUB)
          .margin({ left: 2 })
      }
      .width('100%')
      .margin({ top: 12 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .linearGradient({
      angle: 160,
      colors: [['#F2F7FF', 0], ['#FFFFFF', 1]]
    })
    .shadow({ radius: 14, color: '#0F2F6BFF', offsetY: 4 })
  }

  @Builder
  definitionBlock() {
    Column() {
      Row() {
        Row()
          .width(3)
          .height(12)
          .backgroundColor(AppColor.PRIMARY)
          .borderRadius(2)
          .margin({ right: 6 })
        Text('英文释义')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColor.TEXT)
      }
      .alignItems(VerticalAlign.Center)

      Text(this.safeWord().enDef)
        .fontSize(13)
        .fontColor(AppColor.SUB)
        .lineHeight(20)
        .width('100%')
        .margin({ top: 8 })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(16)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 12, color: '#0A2F6BFF', offsetY: 4 })
  }

  @Builder
  exampleBlock() {
    Column() {
      Row() {
        Row()
          .width(3)
          .height(12)
          .backgroundColor(AppColor.PURPLE)
          .borderRadius(2)
          .margin({ right: 6 })
        Text('例句')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColor.TEXT)
          .layoutWeight(1)
        TagChip({ text: '双语对照', textColor: AppColor.PURPLE, bgColor: '#F4F0FF' })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Column() {
        Text(this.safeWord().example)
          .fontSize(14)
          .fontColor(AppColor.TEXT)
          .lineHeight(21)
          .width('100%')
        Text(this.safeWord().exampleCn)
          .fontSize(12)
          .fontColor(AppColor.SUB)
          .lineHeight(19)
          .width('100%')
          .margin({ top: 5 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding(12)
      .backgroundColor('#F7F9FF')
      .borderRadius(12)
      .margin({ top: 10 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 12, color: '#0A2F6BFF', offsetY: 4 })
  }

  @Builder
  aiBlock() {
    Column() {
      Row() {
        Text('✨')
          .fontSize(16)
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .backgroundColor('#F0EBFF')
          .borderRadius(12)
        Column() {
          Text('AI 深度讲解')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppColor.TEXT)
          Text('DeepSeek 生成记忆技巧 · 常见搭配 · 易混辨析')
            .fontSize(10)
            .fontColor(AppColor.SUB)
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 10 })
        TagChip({
          text: this.aiLoading ? '生成中' : (this.aiContent.length > 0 ? (this.aiDemo ? '离线演示' : 'DeepSeek') : 'AI'),
          textColor: AppColor.PURPLE,
          bgColor: '#F4F0FF'
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.aiLoading) {
        Row() {
          LoadingProgress()
            .width(18)
            .height(18)
            .color(AppColor.PURPLE)
          Text(this.aiDemo || !DeepSeekService.hasKey() ? '正在生成讲解…' : 'DeepSeek 正在分析这个词，请稍候…')
            .fontSize(12)
            .fontColor(AppColor.SUB)
            .margin({ left: 8 })
        }
        .width('100%')
        .padding({ top: 12, bottom: 4, left: 2 })
      } else if (this.aiContent.length > 0) {
        Text(this.aiContent)
          .fontSize(13)
          .lineHeight(22)
          .fontColor(AppColor.TEXT)
          .width('100%')
          .margin({ top: 10 })
          .copyOption(CopyOptions.LocalDevice)
        Row() {
          Text(this.aiMeta)
            .fontSize(9)
            .fontColor(this.aiDemo ? AppColor.WARN : AppColor.MUTED)
            .layoutWeight(1)
          if (this.aiDemo) {
            Text('配置 DeepSeek Key')
              .fontSize(10)
              .fontColor(AppColor.PURPLE)
              .margin({ right: 8 })
              .onClick(() => {
                router.pushUrl({ url: 'pages/SettingsPage' });
              })
          }
          Text('↻ 重新生成')
            .fontSize(11)
            .fontColor(AppColor.PRIMARY)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .backgroundColor(AppColor.PRIMARY_LIGHT)
            .borderRadius(10)
            .onClick(() => {
              this.runAiExplain();
            })
        }
        .width('100%')
        .margin({ top: 10 })
      } else {
        Text(this.aiError.length > 0
          ? `生成失败：${this.aiError}`
          : '点击下方按钮，由 DeepSeek 生成词根词缀、记忆方法和拓展例句（未配置 API Key 时展示离线演示内容）')
          .fontSize(11)
          .fontColor(this.aiError.length > 0 ? AppColor.DANGER : AppColor.SUB)
          .lineHeight(18)
          .width('100%')
          .margin({ top: 8 })
        Button('✨ 一键生成 AI 讲解')
          .fontSize(12)
          .height(36)
          .width('100%')
          .backgroundColor(AppColor.PURPLE)
          .fontColor(Color.White)
          .borderRadius(12)
          .margin({ top: 10 })
          .onClick(() => {
            this.runAiExplain();
          })
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FCFBFF')
    .borderRadius(AppSize.CARD_RADIUS)
    .border({ width: 1, color: '#E9E1FF' })
    .shadow({ radius: 12, color: '#0A7A5AF8', offsetY: 4 })
  }

  @Builder
  relatedBlock() {
    Column() {
      SectionHeader({ title: '相关词', subtitle: '同标签词条推荐' })
      Column() {
        ForEach(this.related, (item: Word) => {
          Row() {
            Column() {
              Text(item.word)
                .fontSize(14)
                .fontColor(AppColor.TEXT)
              Text(item.trans)
                .fontSize(11)
                .fontColor(AppColor.SUB)
                .margin({ top: 2 })
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Text('›')
              .fontSize(16)
              .fontColor('#C7CEDB')
          }
          .width('100%')
          .padding({ top: 9, bottom: 9 })
          .onClick(() => {
            router.replaceUrl({ url: 'pages/WordDetailPage', params: { word: item.word, from: 'related' } });
          })
          Divider().color(AppColor.LINE).strokeWidth(0.5)
        }, (item: Word) => item.word)
      }
      .padding({ left: 14, right: 14 })
      .backgroundColor(AppColor.CARD)
      .borderRadius(AppSize.CARD_RADIUS)
    }
    .width('100%')
  }

  build() {
    Column() {
      this.header()

      if (this.loading) {
        LoadingView({ text: '正在查询释义…' })
      } else if (this.notFound || this.word === null) {
        Column() {
          EmptyState({
            icon: '🔎',
            title: `词库暂未收录「${this.keyword}」`,
            desc: this.netMessage.length > 0 ? this.netMessage : '可尝试切换在线词典源，或检查设置中的接口地址',
            actionText: '重新查询',
            onAction: () => {
              this.loadWord();
            }
          })
          Row({ space: 10 }) {
            Button('去网络释义')
              .fontSize(13)
              .height(38)
              .layoutWeight(1)
              .backgroundColor(AppColor.PRIMARY)
              .fontColor(Color.White)
              .onClick(() => {
                router.pushUrl({
                  url: 'pages/WebDictPage',
                  params: { word: this.keyword, from: 'detail' }
                });
              })
            Button('返回')
              .fontSize(13)
              .height(38)
              .layoutWeight(1)
              .backgroundColor('#FFFFFF')
              .fontColor(AppColor.TEXT)
              .onClick(() => {
                this.goBack();
              })
          }
          .width('100%')
          .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING })
        }
        .layoutWeight(1)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            if (this.netMessage.length > 0) {
              Row() {
                Text(this.online ? `🟢 ${this.netMessage}` : this.netMessage)
                  .fontSize(11)
                  .fontColor(this.online ? AppColor.SUCCESS : (this.netNotFound ? AppColor.PRIMARY : '#B42318'))
                  .layoutWeight(1)
                if (!this.online && !this.netNotFound) {
                  Text(this.retrying ? '重试中…' : '重试在线')
                    .fontSize(11)
                    .fontColor(this.retrying ? AppColor.MUTED : AppColor.PRIMARY)
                    .onClick(() => {
                      this.retryOnline();
                    })
                }
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor(this.online ? '#E8F8F1' : (this.netNotFound ? '#F0F5FF' : '#FEF3F2'))
              .borderRadius(8)
            }

            this.wordHeader()
            this.definitionBlock()
            this.exampleBlock()
            this.aiBlock()
            this.relatedBlock()
            Text(`数据来源：${this.online ? '自建 Mock 接口' : '内置本地词库'} · 查询时间 ${DateUtil.nowDateTime()}`)
              .fontSize(10)
              .fontColor('#B0B7C3')
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 6, bottom: 20 })
          }
          .width('100%')
          .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 10 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
