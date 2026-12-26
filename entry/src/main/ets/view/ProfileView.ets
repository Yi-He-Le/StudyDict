/**
 * 我的视图（我的 Tab）
 * 覆盖能力：RDB 统计聚合、首选项读取展示、启动第二个 UIAbility（Want 传参）、
 *          菜单式页面跳转、Emitter 订阅刷新。
 */
import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { AppColor, AppSize, DateUtil } from '../common/Theme';
import { SectionHeader, StatCard, TagChip } from '../components/CommonWidgets';
import { StatItem } from '../model/Models';
import { RdbService } from '../service/RdbService';
import { PreferenceService, SettingsKeys } from '../service/PreferenceService';
import { EmitterBus } from '../service/EmitterBus';
import { WantUtil } from '../service/WantUtil';
import { ExamGoal, ExamGoals } from '../model/ExamGoal';

interface MenuItem {
  key: string;
  icon: string;
  title: string;
  desc: string;
}

@Component
export struct ProfileView {
  onSwitchTab: (index: number) => void = () => {
  };
  @Prop @Watch('onActiveChanged') active: boolean = false;

  @State wordCount: number = 0;
  @State masteredCount: number = 0;
  @State historyCount: number = 0;
  @State dailyDone: number = 0;
  @State dailyGoal: number = 10;
  @State autoSpeak: boolean = true;
  @State autoAdd: boolean = false;
  @State dictSource: string = 'offline';
  @State goalKey: string = ExamGoals.DEFAULT_KEY;
  @State showGoalSheet: boolean = false;
  private onBookChanged: (payload: string) => void = (payload: string) => {
    this.loadData();
  };
  private onGoalChanged: (payload: string) => void = (payload: string) => {
    this.goalKey = payload.length > 0 ? payload : PreferenceService.getExamGoal();
    this.dailyGoal = PreferenceService.getNumber(SettingsKeys.DAILY_GOAL, this.goal().dailyGoal);
  };

  aboutToAppear(): void {
    this.loadData();
    EmitterBus.subscribe(EmitterBus.EVENT_WORD_BOOK_CHANGED, this.onBookChanged);
    EmitterBus.subscribe(EmitterBus.EVENT_GOAL_CHANGED, this.onGoalChanged);
  }

  aboutToDisappear(): void {
    EmitterBus.unsubscribe(EmitterBus.EVENT_WORD_BOOK_CHANGED, this.onBookChanged);
    EmitterBus.unsubscribe(EmitterBus.EVENT_GOAL_CHANGED, this.onGoalChanged);
  }

  onActiveChanged(): void {
    if (this.active) {
      this.loadData();
    }
  }

  async loadData(): Promise<void> {
    this.wordCount = await RdbService.countWords();
    this.masteredCount = await RdbService.countMastered();
    this.historyCount = await RdbService.countHistory();
    this.dailyGoal = PreferenceService.getNumber(SettingsKeys.DAILY_GOAL, 10);
    this.dailyDone = PreferenceService.getTodayDone(DateUtil.today());
    this.autoSpeak = PreferenceService.getBoolean(SettingsKeys.AUTO_SPEAK, true);
    this.autoAdd = PreferenceService.getBoolean(SettingsKeys.AUTO_ADD_BOOK, false);
    this.dictSource = PreferenceService.getString(SettingsKeys.DICT_SOURCE, 'offline');
    this.goalKey = PreferenceService.getExamGoal();
  }

  goal(): ExamGoal {
    return ExamGoals.find(this.goalKey);
  }

  goalWordCount(): number {
    return ExamGoals.wordCount(this.goal());
  }

  /** 切换备考目标：写入首选项、联动每日目标、广播给其他页面 */
  async applyGoal(goal: ExamGoal): Promise<void> {
    this.goalKey = goal.key;
    await PreferenceService.putValue(SettingsKeys.EXAM_GOAL, goal.key);
    await PreferenceService.putValue(SettingsKeys.DAILY_GOAL, goal.dailyGoal);
    this.dailyGoal = goal.dailyGoal;
    EmitterBus.publish(EmitterBus.EVENT_GOAL_CHANGED, goal.key);
    this.showGoalSheet = false;
    this.getUIContext().getPromptAction().showToast({
      message: `已切换为「${goal.name}」备考目标，每日建议 ${goal.dailyGoal} 词`,
      duration: 1800
    });
  }

  stats(): StatItem[] {
    return [
      { label: '生词本', value: `${this.wordCount}`, unit: '词' },
      { label: '已掌握', value: `${this.masteredCount}`, unit: '词' },
      { label: '查询次数', value: `${this.historyCount}`, unit: '次' }
    ];
  }

  menus(): MenuItem[] {
    return [
      { key: 'ai', icon: '🤖', title: 'AI 学习助手', desc: '接入 DeepSeek：词条讲解、造句与备考问答' },
      { key: 'review', icon: '🔁', title: '复习中心', desc: '独立的单词复习窗口（第二个 UIAbility）' },
      { key: 'web', icon: '📖', title: '学习资源', desc: '词根词缀与网络资料（Web 组件）' },
      { key: 'history', icon: '🕘', title: '查询历史', desc: `${this.historyCount} 条记录，可单条删除` },
      { key: 'settings', icon: '⚙️', title: '设置', desc: '偏好设置、接口地址、数据导出' },
      { key: 'about', icon: 'ℹ️', title: '关于本项目', desc: '参考对象、技术覆盖与版本信息' }
    ];
  }

  onMenu(key: string): void {
    if (key === 'review') {
      this.openReviewAbility();
    } else if (key === 'ai') {
      router.pushUrl({ url: 'pages/AiAssistantPage' });
    } else if (key === 'web') {
      router.pushUrl({ url: 'pages/WebDictPage', params: { word: '', from: 'profile' } });
    } else if (key === 'history') {
      router.pushUrl({ url: 'pages/SearchHistoryPage' });
    } else if (key === 'settings') {
      router.pushUrl({ url: 'pages/SettingsPage' });
    } else {
      router.pushUrl({ url: 'pages/AboutPage' });
    }
  }

  openReviewAbility(): void {
    if (this.wordCount === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '生词本为空，先去查词收藏吧', duration: 1800 });
      return;
    }
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const want = WantUtil.reviewWant(this.wordCount, 'profile');
    context.startAbility(want).then(() => {
      console.info('[ProfileView] ReviewAbility started');
    }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: '复习中心启动失败', duration: 1500 });
    });
  }

  @Builder
  userCard() {
    Row() {
      Text('何')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .width(52)
        .height(52)
        .textAlign(TextAlign.Center)
        .borderRadius(26)
        .backgroundColor('#33FFFFFF')

      Column() {
        Row() {
          Text('何佳乐')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text(this.goal().badge)
            .fontSize(10)
            .fontColor(Color.White)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .backgroundColor('#33FFFFFF')
            .borderRadius(8)
            .margin({ left: 6 })
            .onClick(() => {
              this.showGoalSheet = true;
            })
        }
        .alignItems(VerticalAlign.Center)

        Text('学号 2024030202034 · 软件工程')
          .fontSize(11)
          .fontColor('#DCE6FF')
          .margin({ top: 5 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })

      Column() {
        Text(`${this.dailyDone}`)
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
        Text('今日已学')
          .fontSize(9)
          .fontColor('#DCE6FF')
          .margin({ top: 2 })
      }
    }
    .width('100%')
    .padding(16)
    .borderRadius(AppSize.CARD_RADIUS)
    .linearGradient({
      angle: 120,
      colors: [['#3366FF', 0], ['#7A5AF8', 1]]
    })
    .shadow({ radius: 16, color: '#403366FF', offsetY: 6 })
  }

  @Builder
  goalCard() {
    Column() {
      Row() {
        Text(this.goal().icon)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.goal().color)
          .width(40)
          .height(40)
          .textAlign(TextAlign.Center)
          .backgroundColor(this.goal().bg)
          .borderRadius(20)

        Column() {
          Row() {
            Text(this.goal().fullName)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColor.TEXT)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            TagChip({
              text: '当前目标',
              textColor: this.goal().color,
              bgColor: this.goal().bg
            })
          }
          .margin({ left: 0 })

          Text(`词库 ${this.goalWordCount()} 词 · 建议每日 ${this.goal().dailyGoal} 词`)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ top: 4 })
          Text(this.goal().desc)
            .fontSize(10)
            .fontColor(AppColor.MUTED)
            .margin({ top: 2 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 10 })

        Text('切换 ›')
          .fontSize(12)
          .fontColor(AppColor.PRIMARY)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor(AppColor.PRIMARY_LIGHT)
          .borderRadius(12)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .onClick(() => {
      this.showGoalSheet = true;
    })
  }

  @Builder
  goalSheet() {
    Column() {
      Row() {
        Text('选择备考目标')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColor.TEXT)
          .layoutWeight(1)
        Text('✕')
          .fontSize(16)
          .fontColor(AppColor.MUTED)
          .padding(4)
          .onClick(() => {
            this.showGoalSheet = false;
          })
      }
      .width('100%')

      Text('目标决定首页「每日一词」的取词范围和推荐每日学习量，切换后立即生效并持久保存')
        .fontSize(11)
        .fontColor(AppColor.SUB)
        .margin({ top: 4, bottom: 12 })
        .width('100%')

      Scroll() {
        Column({ space: 10 }) {
          ForEach(ExamGoals.LIST, (goal: ExamGoal) => {
            Row() {
              Text(goal.icon)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(goal.color)
                .width(40)
                .height(40)
                .textAlign(TextAlign.Center)
                .backgroundColor(goal.bg)
                .borderRadius(20)

              Column() {
                Row() {
                  Text(goal.name)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppColor.TEXT)
                  Text(goal.fullName)
                    .fontSize(10)
                    .fontColor(AppColor.SUB)
                    .margin({ left: 6 })
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                }

                Text(`${goal.desc}`)
                  .fontSize(10)
                  .fontColor(AppColor.SUB)
                  .margin({ top: 3 })
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })

                Text(`词库 ${ExamGoals.wordCount(goal)} 词 · 建议每日 ${goal.dailyGoal} 词`)
                  .fontSize(10)
                  .fontColor(AppColor.MUTED)
                  .margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              .margin({ left: 10 })

              if (this.goalKey === goal.key) {
                Text('✓')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .width(24)
                  .height(24)
                  .textAlign(TextAlign.Center)
                  .backgroundColor(goal.color)
                  .borderRadius(12)
              } else {
                Text('选择')
                  .fontSize(11)
                  .fontColor(AppColor.SUB)
                  .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                  .backgroundColor('#F0F2F7')
                  .borderRadius(10)
              }
            }
            .width('100%')
            .padding(11)
            .backgroundColor(this.goalKey === goal.key ? goal.bg : '#F8FAFC')
            .borderRadius(14)
            .border({
              width: this.goalKey === goal.key ? 1.5 : 0,
              color: goal.color
            })
            .onClick(() => {
              this.applyGoal(goal);
            })
          }, (goal: ExamGoal) => goal.key)
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .margin({ top: 2 })

      Text('已选目标会写入首选项（Preferences），应用重启后依然保持')
        .fontSize(10)
        .fontColor(AppColor.MUTED)
        .margin({ top: 10 })
        .width('100%')
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 16 })
    .backgroundColor(AppColor.CARD)
  }

  @Builder
  menuRow(item: MenuItem) {
    Row() {
      Text(item.icon)
        .fontSize(18)
        .width(38)
        .height(38)
        .textAlign(TextAlign.Center)
        .backgroundColor('#F5F7FB')
        .borderRadius(11)
      Column() {
        Text(item.title)
          .fontSize(14)
          .fontColor(AppColor.TEXT)
        Text(item.desc)
          .fontSize(10)
          .fontColor(AppColor.SUB)
          .margin({ top: 2 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })
      Text('›')
        .fontSize(18)
        .fontColor('#C7CEDB')
    }
    .width('100%')
    .padding({ top: 11, bottom: 11 })
    .onClick(() => {
      this.onMenu(item.key);
    })
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        this.userCard()
        this.goalCard()

        Row({ space: 10 }) {
          ForEach(this.stats(), (item: StatItem) => {
            StatCard({ item: item, accent: AppColor.PURPLE })
          }, (item: StatItem) => `${item.label}-${item.value}-${item.unit}`)
        }
        .width('100%')

        Column() {
          Row() {
            Text('今日目标')
              .fontSize(12)
              .fontColor(AppColor.SUB)
              .layoutWeight(1)
            Text(`${this.dailyDone} / ${this.dailyGoal} 词`)
              .fontSize(12)
              .fontColor(AppColor.TEXT)
          }
          .width('100%')
          Progress({
            value: Math.min(100, this.dailyGoal === 0 ? 0 : this.dailyDone * 100 / this.dailyGoal),
            total: 100,
            type: ProgressType.Linear
          })
            .width('100%')
            .height(6)
            .color(AppColor.SUCCESS)
            .backgroundColor('#E8F8F1')
            .margin({ top: 8 })
        }
        .width('100%')
        .padding(14)
        .backgroundColor(AppColor.CARD)
        .borderRadius(AppSize.CARD_RADIUS)

        Column() {
          SectionHeader({ title: '学习与设置', subtitle: '', actionText: '' })
          Column() {
            ForEach(this.menus(), (item: MenuItem) => {
              this.menuRow(item)
              Divider().color(AppColor.LINE).strokeWidth(0.5)
            }, (item: MenuItem) => `${item.key}-${item.desc}`)
          }
          .padding({ left: 14, right: 14 })
        }
        .width('100%')
        .backgroundColor(AppColor.CARD)
        .borderRadius(AppSize.CARD_RADIUS)

        Row({ space: 8 }) {
          TagChip({
            text: this.autoSpeak ? '自动发音 开' : '自动发音 关',
            textColor: this.autoSpeak ? AppColor.SUCCESS : AppColor.SUB,
            bgColor: this.autoSpeak ? '#E8F8F1' : '#F5F7FB'
          })
          TagChip({
            text: this.autoAdd ? '查词自动收藏 开' : '查词自动收藏 关',
            textColor: this.autoAdd ? AppColor.SUCCESS : AppColor.SUB,
            bgColor: this.autoAdd ? '#E8F8F1' : '#F5F7FB'
          })
          TagChip({
            text: this.dictSource === 'online' ? '词典源 在线优先' : '词典源 本地优先',
            textColor: AppColor.PURPLE,
            bgColor: '#F4F0FF'
          })
        }
        .width('100%')

        Text('轻词典 v1.0.0 · 参照网易有道词典核心业务复刻')
          .fontSize(10)
          .fontColor('#B0B7C3')
          .textAlign(TextAlign.Center)
          .width('100%')
          .margin({ top: 8, bottom: 20 })
      }
      .width('100%')
      .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
    .scrollBar(BarState.Off)
    .bindSheet($$this.showGoalSheet, this.goalSheet(), {
      height: 620,
      dragBar: true,
      backgroundColor: '#FFFFFF',
      showClose: false
    })
  }
}
