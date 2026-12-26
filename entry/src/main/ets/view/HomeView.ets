/**
 * 首页视图（首页 Tab）
 * 覆盖能力：搜索输入校验、Worker 输入联想、条件渲染（加载/空/正常）、
 *          Swiper 轮播、Grid 快捷入口、热搜词 Flex 换行、最近查询列表、学习进度动画。
 */
import { router } from '@kit.ArkUI';
import { AppColor, AppSize, DateUtil } from '../common/Theme';
import { EmptyState, LoadingView, SectionHeader, TagChip } from '../components/CommonWidgets';
import { HotWord, SearchHistoryItem, SearchResult, Sentence, Word } from '../model/Models';
import { MockData } from '../model/MockData';
import { RdbService } from '../service/RdbService';
import { PreferenceService, SettingsKeys } from '../service/PreferenceService';
import { WordSearchService } from '../service/WordSearchService';
import { DeepSeekService } from '../service/DeepSeekService';
import { ExamGoal, ExamGoals } from '../model/ExamGoal';

interface GradientPair {
  start: string;
  end: string;
}

const GRADIENTS: GradientPair[] = [
  { start: '#3366FF', end: '#7A9BFF' },
  { start: '#7A5AF8', end: '#B39BFF' },
  { start: '#0BA5EC', end: '#67D9F9' },
  { start: '#10B981', end: '#5FD9A3' }
];

@Component
export struct HomeView {
  onSwitchTab: (index: number) => void = () => {
  };
  onOpenReview: () => void = () => {
  };
  @Prop @Watch('onActiveChanged') active: boolean = true;
  @Prop @Watch('onTokenChanged') refreshToken: number = 0;

  @State keyword: string = '';
  @State suggestions: Word[] = [];
  @State searching: boolean = false;
  @State searchCost: number = 0;
  @State history: SearchHistoryItem[] = [];
  @State sentences: Sentence[] = MockData.sentences();
  @State hotWords: HotWord[] = MockData.hotWords();
  @State dailyDone: number = 0;
  @State dailyGoal: number = 10;
  @State progressValue: number = 0;
  @State inputError: string = '';
  @State goalKey: string = ExamGoals.DEFAULT_KEY;
  @State aiHasKey: boolean = false;
  @State aiModel: string = DeepSeekService.MODEL_CHAT;

  private debounceTimer: number = -1;

  aboutToAppear(): void {
    this.refreshAll();
  }

  aboutToDisappear(): void {
    if (this.debounceTimer !== -1) {
      clearTimeout(this.debounceTimer);
      this.debounceTimer = -1;
    }
  }

  onActiveChanged(): void {
    if (this.active) {
      this.refreshAll();
    }
  }

  /** 主页面 onPageShow 触发的刷新令牌：从词条详情返回时更新查询历史与进度 */
  onTokenChanged(): void {
    if (this.active) {
      this.refreshAll();
    }
  }

  refreshAll(): void {
    this.goalKey = PreferenceService.getExamGoal();
    this.dailyGoal = PreferenceService.getNumber(SettingsKeys.DAILY_GOAL, 10);
    this.dailyDone = PreferenceService.getTodayDone(DateUtil.today());
    this.aiHasKey = DeepSeekService.hasKey();
    this.aiModel = DeepSeekService.currentModel();
    this.loadHistory();
    // 学习进度用动画过渡，体现状态切换
    this.getUIContext().animateTo({ duration: 500, curve: Curve.EaseOut }, () => {
      this.progressValue = this.dailyGoal === 0 ? 0 : Math.min(100, this.dailyDone * 100 / this.dailyGoal);
    });
  }

  async loadHistory(): Promise<void> {
    this.history = await RdbService.queryHistory(5);
  }

  /** 输入变化：180ms 防抖后交给 Worker 做词库模糊检索 */
  onKeywordChange(value: string): void {
    this.keyword = value;
    this.inputError = '';
    if (this.debounceTimer !== -1) {
      clearTimeout(this.debounceTimer);
      this.debounceTimer = -1;
    }
    if (value.trim().length === 0) {
      this.suggestions = [];
      this.searching = false;
      return;
    }
    this.searching = true;
    this.debounceTimer = setTimeout(() => {
      this.runSearch(value);
    }, 180);
  }

  runSearch(value: string): void {
    WordSearchService.search(value, MockData.words()).then((result: SearchResult) => {
      if (result.keyword !== this.keyword) {
        return;
      }
      this.suggestions = result.items;
      this.searchCost = result.cost;
      this.searching = false;
    });
  }

  /** 输入校验：非空、长度、格式 */
  validate(value: string): string {
    const text: string = value.trim();
    if (text.length === 0) {
      return '请输入要查询的单词';
    }
    if (text.length > 30) {
      return '查询内容不能超过 30 个字符';
    }
    if (!/^[a-zA-Z\s'-]+$/.test(text)) {
      return '单词查询仅支持英文字母';
    }
    return '';
  }

  openWord(word: string, from: string): void {
    const error: string = this.validate(word);
    if (error.length > 0) {
      this.inputError = error;
      this.getUIContext().getPromptAction().showToast({ message: error, duration: 1800 });
      return;
    }
    if (this.debounceTimer !== -1) {
      clearTimeout(this.debounceTimer);
      this.debounceTimer = -1;
    }
    // 跳转前先收起搜索联想并清空关键词，避免跳转瞬间闪出「本地词库暂无匹配」空状态
    this.getUIContext().animateTo({ duration: 200 }, () => {
      this.searching = false;
      this.suggestions = [];
      this.keyword = '';
      this.inputError = '';
    });
    this.getUIContext().getFocusController().clearFocus();
    router.pushUrl({ url: 'pages/WordDetailPage', params: { word: word.trim().toLowerCase(), from: from } })
      .catch(() => {
        this.getUIContext().getPromptAction().showToast({ message: '页面跳转失败', duration: 1500 });
      });
  }

  async openWordWithHistory(word: string, from: string): Promise<void> {
    const error: string = this.validate(word);
    if (error.length > 0) {
      this.inputError = error;
      return;
    }
    const hit: number = MockData.wordOf(word) === undefined ? 0 : 1;
    await RdbService.insertHistory(word.trim().toLowerCase(), DateUtil.nowDateTime(), hit);
    this.openWord(word, from);
  }

  @Builder
  searchBar() {
    Column() {
      Row() {
        Row() {
          Text('🔍')
            .fontSize(15)
            .margin({ right: 6 })
          TextInput({ placeholder: '输入单词查询，如 strong', text: this.keyword })
            .layoutWeight(1)
            .height(44)
            .backgroundColor(Color.Transparent)
            .fontSize(14)
            .padding({ left: 0, right: 0 })
            .placeholderColor('#A9B2C1')
            .onChange((value: string) => {
              this.onKeywordChange(value);
            })
            .onSubmit(() => {
              this.openWordWithHistory(this.keyword, 'home');
            })
          if (this.keyword.length > 0) {
            Text('✕')
              .fontSize(12)
              .fontColor('#9AA3B2')
              .padding({ left: 8, right: 2 })
              .onClick(() => {
                this.onKeywordChange('');
              })
          }
        }
        .layoutWeight(1)
        .height(46)
        .padding({ left: 14, right: 10 })
        .backgroundColor(AppColor.CARD)
        .borderRadius(23)
        .shadow({ radius: 14, color: '#142F6BFF', offsetY: 4 })

        Button('查词')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .height(44)
          .width(64)
          .borderRadius(22)
          .backgroundColor(AppColor.PRIMARY)
          .linearGradient({ angle: 90, colors: [[AppColor.PRIMARY, 0], ['#5B8CFF', 1]] })
          .fontColor(Color.White)
          .margin({ left: 8 })
          .shadow({ radius: 12, color: '#333366FF', offsetY: 4 })
          .onClick(() => {
            this.openWordWithHistory(this.keyword, 'home');
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.inputError.length > 0) {
        Text(this.inputError)
          .fontSize(11)
          .fontColor(AppColor.DANGER)
          .width('100%')
          .margin({ top: 6, left: 8 })
      }
    }
    .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 4, bottom: 12 })
  }

  @Builder
  suggestionPanel() {
    Column() {
      Row() {
        Text(this.searching ? '正在检索本地词库…' : `匹配到 ${this.suggestions.length} 个词条 · ${this.searchCost}ms`)
          .fontSize(11)
          .fontColor(AppColor.SUB)
          .layoutWeight(1)
        if (!this.searching) {
          TagChip({ text: 'Worker 子线程检索', textColor: AppColor.PURPLE, bgColor: '#F4F0FF' })
        }
      }
      .width('100%')
      .padding({ bottom: 6 })

      if (this.searching) {
        LoadingView({ text: 'Worker 正在模糊匹配…' })
      } else if (this.suggestions.length === 0) {
        EmptyState({
          icon: '🔍',
          title: '本地词库暂无匹配',
          desc: '仍可直接查词，将尝试请求在线释义接口',
          actionText: '直接查询「' + this.keyword + '」',
          onAction: () => {
            this.openWordWithHistory(this.keyword, 'home');
          }
        })
      } else {
        Column() {
          ForEach(this.suggestions, (item: Word) => {
            Row() {
              Column() {
                Row() {
                  Text(item.word)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppColor.TEXT)
                  Text(item.pos)
                    .fontSize(10)
                    .fontColor(AppColor.PURPLE)
                    .margin({ left: 6 })
                }

                Text(item.trans)
                  .fontSize(12)
                  .fontColor(AppColor.SUB)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text('释义 ›')
                .fontSize(12)
                .fontColor(AppColor.PRIMARY)
            }
            .width('100%')
            .padding({ top: 10, bottom: 10 })
            .onClick(() => {
              this.openWordWithHistory(item.word, 'suggest');
            })

            Divider().color(AppColor.LINE).strokeWidth(0.5)
          }, (item: Word) => item.word)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(12)
    .margin({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING })
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
  }

  @Builder
  dailyWordCard() {
    Column() {
      Row() {
        TagChip({ text: '每日一词', textColor: AppColor.PRIMARY, bgColor: AppColor.PRIMARY_LIGHT })
        Blank()
        Text(`${this.goal().name}核心词 · ${this.goal().tag}`)
          .fontSize(10)
          .fontColor(AppColor.MUTED)
      }
      .width('100%')

      Row() {
        Column() {
          Row() {
            Text(this.dailyWord().word)
              .fontSize(23)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColor.TEXT)
            Text(this.dailyWord().pos)
              .fontSize(11)
              .fontColor(AppColor.PURPLE)
              .margin({ left: 8 })
          }
          .alignItems(VerticalAlign.Center)

          Text(`${this.dailyWord().phoneticUK}  ${this.dailyWord().phoneticUS}`)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ top: 3 })

          Text(this.dailyWord().trans)
            .fontSize(13)
            .fontColor(AppColor.TEXT)
            .margin({ top: 6 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(this.dailyWord().example)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ top: 6 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text('›')
          .fontSize(22)
          .fontColor('#C7CEDB')
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 14, color: '#102F6BFF', offsetY: 4 })
    .margin({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 12 })
    .onClick(() => {
      this.openWordWithHistory(this.dailyWord().word, 'daily');
    })
  }

  /** 首页 AI 学习助手独立功能块：支持直接带问题进入 AI 页面 */
  @Builder
  aiBlock() {
    Column() {
      Row() {
        Text('🤖')
          .fontSize(22)
          .width(42)
          .height(42)
          .textAlign(TextAlign.Center)
          .backgroundColor('#33FFFFFF')
          .borderRadius(14)
        Column() {
          Row() {
            Text('AI 学习助手')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            Text(this.aiHasKey ? 'DeepSeek 已接入' : '离线演示')
              .fontSize(9)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.aiHasKey ? '#0B7A4B' : '#B54708')
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .backgroundColor(this.aiHasKey ? '#D1FADF' : '#FFF1D6')
              .borderRadius(8)
              .margin({ left: 8 })
          }
          .alignItems(VerticalAlign.Center)

          Text(this.aiHasKey
            ? `${this.aiModel} · 单词讲解 / 造句 / 备考规划，随时问`
            : '未配置 Key 也能离线体验，点下方配置接入 DeepSeek')
            .fontSize(10)
            .fontColor('#E6FFFFFF')
            .margin({ top: 4 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 10 })

        Text('›')
          .fontSize(22)
          .fontColor('#CCFFFFFF')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        this.openAi('');
      })

      Row({ space: 8 }) {
        ForEach(this.aiShortcuts(), (item: AiShortcut) => {
          Row() {
            Text(item.icon)
              .fontSize(12)
            Text(item.title)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
              .margin({ left: 4 })
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .padding({ top: 9, bottom: 9 })
          .backgroundColor('#26FFFFFF')
          .borderRadius(12)
          .onClick(() => {
            this.openAi(item.prompt);
          })
        }, (item: AiShortcut) => item.title)
      }
      .width('100%')
      .margin({ top: 14 })

      if (!this.aiHasKey) {
        Row() {
          Text('去设置页配置 DeepSeek API Key，解锁实时大模型问答')
            .fontSize(10)
            .fontColor('#E6FFFFFF')
            .layoutWeight(1)
          Text('去配置 ›')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
        .width('100%')
        .margin({ top: 10 })
        .onClick(() => {
          router.pushUrl({ url: 'pages/SettingsPage' });
        })
      }
    }
    .width('100%')
    .padding(14)
    .margin({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 12 })
    .borderRadius(AppSize.CARD_RADIUS)
    .linearGradient({
      angle: 120,
      colors: [['#5A4FEC', 0], ['#9B7BFF', 1]]
    })
    .shadow({ radius: 16, color: '#335A4FEC', offsetY: 6 })
  }

  aiShortcuts(): AiShortcut[] {
    return [
      { icon: '📖', title: '讲单词', prompt: `讲解 ${this.dailyWord().word}` },
      { icon: '💬', title: '自由问答', prompt: '' },
      { icon: '🎯', title: '备考规划', prompt: `帮我制定${this.goal().name}备考计划` }
    ];
  }

  openAi(prompt: string): void {
    router.pushUrl({ url: 'pages/AiAssistantPage', params: { prompt: prompt } })
      .catch(() => {
        this.getUIContext().getPromptAction().showToast({ message: '页面跳转失败', duration: 1500 });
      });
  }

  goal(): ExamGoal {
    return ExamGoals.find(this.goalKey);
  }

  /** 每日一词：优先从当前备考目标词库中按日期取词 */
  dailyWord(): Word {
    const pool: Word[] = ExamGoals.pool(this.goal());
    const list: Word[] = pool.length > 0 ? pool : MockData.words();
    const index: number = new Date().getDate() % list.length;
    return list[index];
  }

  @Builder
  goalBar() {
    Row() {
      Text('🎯')
        .fontSize(13)
      Text(`备考目标：${this.goal().badge}`)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .margin({ left: 6 })
        .layoutWeight(1)
      Text(`${this.goal().tag} 词库 ${ExamGoals.wordCount(this.goal())} 词`)
        .fontSize(10)
        .fontColor(this.goal().color)
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .backgroundColor(this.goal().bg)
        .borderRadius(8)
      Text('切换 ›')
        .fontSize(11)
        .fontColor(AppColor.PRIMARY)
        .margin({ left: 8 })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 9, bottom: 9 })
    .backgroundColor(AppColor.CARD)
    .borderRadius(14)
    .shadow({ radius: 10, color: '#0D2F6BFF', offsetY: 3 })
    .onClick(() => {
      this.onSwitchTab(3);
    })
  }

  @Builder
  sentenceSwiper() {
    Swiper() {
      ForEach(this.sentences, (item: Sentence, index: number) => {
        Column() {
          Row() {
            TagChip({ text: item.tag, textColor: '#FFFFFF', bgColor: '#33FFFFFF' })
            Blank()
            Text('每日一句')
              .fontSize(10)
              .fontColor('#E6FFFFFF')
          }
          .width('100%')

          Text(item.en)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .margin({ top: 10 })
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(item.cn)
            .fontSize(12)
            .fontColor('#E6FFFFFF')
            .margin({ top: 6 })
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(`— ${item.author}`)
            .fontSize(10)
            .fontColor('#CCFFFFFF')
            .margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .height('100%')
        .padding(16)
        .borderRadius(AppSize.CARD_RADIUS)
        .linearGradient({
          angle: 135,
          colors: [[GRADIENTS[index % GRADIENTS.length].start, 0],
            [GRADIENTS[index % GRADIENTS.length].end, 1]]
        })
      }, (item: Sentence) => `${item.id}`)
    }
    .autoPlay(true)
    .interval(4000)
    .loop(true)
    .indicator(Indicator.dot().selectedColor(Color.White).color('#66FFFFFF'))
    .height(158)
    .margin({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING })
  }

  @Builder
  quickEntries() {
    Grid() {
      ForEach(this.quickEntryData(), (item: QuickEntry) => {
        GridItem() {
          Column() {
            Text(item.icon)
              .fontSize(20)
              .width(46)
              .height(46)
              .textAlign(TextAlign.Center)
              .backgroundColor(item.bg)
              .borderRadius(16)
            Text(item.title)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColor.TEXT)
              .margin({ top: 7 })
          }
          .alignItems(HorizontalAlign.Center)
          .onClick(() => {
            this.onQuickEntry(item.key);
          })
        }
      }, (item: QuickEntry) => item.key)
    }
    .columnsTemplate('1fr 1fr 1fr 1fr 1fr')
    .rowsTemplate('1fr')
    .height(98)
    .padding({ left: 8, right: 8, top: 6 })
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 14, color: '#0D2F6BFF', offsetY: 4 })
    .margin({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 12 })
  }

  quickEntryData(): QuickEntry[] {
    return [
      { key: 'book', title: '生词本', icon: '📒', bg: '#EEF4FF' },
      { key: 'review', title: '复习中心', icon: '🔁', bg: '#F4F0FF' },
      { key: 'translate', title: '翻译', icon: '🌐', bg: '#E8F8F1' },
      { key: 'web', title: '学习资源', icon: '📖', bg: '#FFF4E5' },
      { key: 'ai', title: 'AI 助手', icon: '🤖', bg: '#F0EBFF' }
    ];
  }

  onQuickEntry(key: string): void {
    if (key === 'book') {
      this.onSwitchTab(1);
    } else if (key === 'translate') {
      this.onSwitchTab(2);
    } else if (key === 'review') {
      this.onOpenReview();
    } else if (key === 'ai') {
      router.pushUrl({ url: 'pages/AiAssistantPage' });
    } else {
      router.pushUrl({ url: 'pages/WebDictPage', params: { word: '', from: 'home' } });
    }
  }

  @Builder
  hotWordSection() {
    Column() {
      SectionHeader({ title: '热搜词', subtitle: '近 24 小时校园查询热度' })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.hotWords, (item: HotWord, index: number) => {
          Row() {
            Text(`${index + 1}`)
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(index < 3 ? Color.White : AppColor.SUB)
              .width(18)
              .height(18)
              .textAlign(TextAlign.Center)
              .backgroundColor(index === 0 ? '#F04438' : (index === 1 ? '#F79009' : (index === 2 ? '#12B76A' : '#F2F5FA')))
              .borderRadius(9)
              .margin({ right: 6 })
            Text(item.word)
              .fontSize(12)
              .fontColor(AppColor.TEXT)
          }
          .padding({ left: 6, right: 12, top: 6, bottom: 6 })
          .margin({ right: 8, bottom: 8 })
          .backgroundColor(AppColor.CARD)
          .borderRadius(15)
          .shadow({ radius: 6, color: '#0D000000', offsetY: 2 })
          .onClick(() => {
            this.openWordWithHistory(item.word, 'hot');
          })
        }, (item: HotWord) => item.word)
      }
      .width('100%')
      .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING })
    }
  }

  @Builder
  historySection() {
    Column() {
      SectionHeader({
        title: '最近查询',
        actionText: this.history.length > 0 ? '全部记录' : '',
        onAction: () => {
          router.pushUrl({ url: 'pages/SearchHistoryPage' });
        }
      })
      if (this.history.length === 0) {
        EmptyState({ icon: '🕘', title: '还没有查询记录', desc: '查过的单词会自动记录在这里' })
      } else {
        Row() {
          ForEach(this.history.slice(0, 3), (item: SearchHistoryItem) => {
            Text(item.keyword)
              .fontSize(12)
              .fontColor(AppColor.TEXT)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .margin({ right: 8 })
              .backgroundColor('#F5F7FB')
              .borderRadius(12)
              .onClick(() => {
                this.openWordWithHistory(item.keyword, 'history');
              })
          }, (item: SearchHistoryItem) => `${item.id}`)
        }
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING })
      }
    }
  }

  @Builder
  progressCard() {
    Column() {
      Row() {
        Column() {
          Text(`今日学习目标 · ${this.goal().name}`)
            .fontSize(11)
            .fontColor('#DCE6FF')
          Row() {
            Text(`${this.dailyDone}`)
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            Text(` / ${this.dailyGoal} 词`)
              .fontSize(12)
              .fontColor('#DCE6FF')
              .margin({ left: 4, bottom: 4 })
          }
          .alignItems(VerticalAlign.Bottom)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('开始复习')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .height(34)
          .backgroundColor(Color.White)
          .fontColor(AppColor.PRIMARY)
          .borderRadius(17)
          .onClick(() => {
            this.onOpenReview();
          })
      }
      .width('100%')

      Progress({ value: this.progressValue, total: 100, type: ProgressType.Linear })
        .width('100%')
        .height(6)
        .color(Color.White)
        .backgroundColor('#40FFFFFF')
        .margin({ top: 12 })
    }
    .width('100%')
    .padding(16)
    .margin({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 12 })
    .borderRadius(AppSize.CARD_RADIUS)
    .linearGradient({
      angle: 120,
      colors: [['#3366FF', 0], ['#6C8CFF', 1]]
    })
    .shadow({ radius: 16, color: '#403366FF', offsetY: 6 })
  }

  build() {
    Column() {
      this.searchBar()
      if (this.keyword.length > 0) {
        this.suggestionPanel()
      } else {
        Scroll() {
          Column() {
            this.goalBar()
            this.sentenceSwiper()
            this.dailyWordCard()
            this.aiBlock()
            this.quickEntries()
            this.progressCard()
            this.hotWordSection()
            this.historySection()
            Text(`当前词库：${this.goal().fullName} · 内置 ${ExamGoals.wordCount(this.goal())} 词 · 离线可用`)
              .fontSize(10)
              .fontColor('#B0B7C3')
              .textAlign(TextAlign.Center)
              .width('100%')
              .margin({ top: 18, bottom: 18 })
          }
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .margin({ top: 4 })
        .padding({ top: 4 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}

interface QuickEntry {
  key: string;
  title: string;
  icon: string;
  bg: string;
}

interface AiShortcut {
  icon: string;
  title: string;
  prompt: string;
}
