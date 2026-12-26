/**
 * 主页面：底部四个 Tab（首页 / 生词本 / 翻译 / 我的）
 * 覆盖能力：Tabs 容器、@Provide/@Consume 与状态联动、页面返回参数接收、
 *          启动第二个 UIAbility（ReviewAbility）、Emitter 跨 UIAbility 通知、页面生命周期 onPageShow。
 */
import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { AppColor, AppSize } from '../common/Theme';
import { HomeView } from '../view/HomeView';
import { WordBookView } from '../view/WordBookView';
import { TranslateView } from '../view/TranslateView';
import { ProfileView } from '../view/ProfileView';
import { EmitterBus } from '../service/EmitterBus';
import { RdbService } from '../service/RdbService';
import { WantUtil } from '../service/WantUtil';
import { WordBackResult } from '../model/Models';

@Entry
@Component
struct Index {
  @State currentIndex: number = 0;
  @State refreshToken: number = 0;
  @State wordCount: number = 0;
  @State dailyTip: string = '';
  private tabsController: TabsController = new TabsController();
  private lastReviewReturn: number = 0;
  private lastBackAt: number = 0;
  private onReviewFinished: (payload: string) => void = (payload: string) => {
    const parts: string[] = payload.split(',');
    const known: string = parts.length > 0 ? parts[0] : '0';
    const unknown: string = parts.length > 1 ? parts[1] : '0';
    this.dailyTip = `复习完成：认识 ${known} 个，待巩固 ${unknown} 个`;
    this.refreshToken = this.refreshToken + 1;
    this.loadWordCount();
    this.getUIContext().getPromptAction().showToast({ message: this.dailyTip, duration: 2200 });
  };
  private onBookChanged: (payload: string) => void = (payload: string) => {
    this.loadWordCount();
  };

  aboutToAppear(): void {
    // 订阅复习完成事件（来自第二个 UIAbility），刷新学习进度并提示
    EmitterBus.subscribe(EmitterBus.EVENT_REVIEW_FINISHED, this.onReviewFinished);
    // 收藏/删除生词后同步刷新顶部「生词 N」角标
    EmitterBus.subscribe(EmitterBus.EVENT_WORD_BOOK_CHANGED, this.onBookChanged);
  }

  aboutToDisappear(): void {
    EmitterBus.unsubscribe(EmitterBus.EVENT_REVIEW_FINISHED, this.onReviewFinished);
    EmitterBus.unsubscribe(EmitterBus.EVENT_WORD_BOOK_CHANGED, this.onBookChanged);
  }

  onPageShow(): void {
    // 从复习窗口点「返回词典 / 关闭」回来时，直接切回首页 Tab
    const returnAt: number | undefined = AppStorage.get<number>('reviewReturnAt');
    if (returnAt !== undefined && returnAt > this.lastReviewReturn) {
      this.lastReviewReturn = returnAt;
      this.switchTab(0);
    }
    this.loadWordCount();
    this.refreshToken = this.refreshToken + 1;
    this.handleBackParams();
  }

  /** 接收词条详情页 router.back 传回的结果 */
  handleBackParams(): void {
    const raw: Object = router.getParams();
    if (raw === undefined || raw === null) {
      return;
    }
    try {
      const result: WordBackResult = raw as WordBackResult;
      if (result.action === 'favorite' && result.word.length > 0) {
        // 同一次返回参数可能被后续 onPageShow 再次读到，用时间戳去重，避免重复弹提示
        if (result.at !== undefined && result.at === this.lastBackAt) {
          return;
        }
        if (result.at !== undefined) {
          this.lastBackAt = result.at;
        }
        this.getUIContext().getPromptAction().showToast({
          message: result.favorited ? `已把「${result.word}」加入生词本` : `已把「${result.word}」移出生词本`,
          duration: 1800
        });
      }
    } catch (err) {
      console.info('[Index] no back params');
    }
  }

  async loadWordCount(): Promise<void> {
    this.wordCount = await RdbService.countWords();
  }

  switchTab(index: number): void {
    this.currentIndex = index;
    this.tabsController.changeIndex(index);
  }

  /** 启动复习中心（第二个 UIAbility），通过 Want 传递参数 */
  async openReview(): Promise<void> {
    // 以数据库实时数量为准，避免刚收藏完立即点「开始复习」时用旧的 wordCount 误判为空
    const count: number = await RdbService.countWords();
    this.wordCount = count;
    if (count === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '生词本为空，先收藏几个单词吧', duration: 1800 });
      return;
    }
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const want = WantUtil.reviewWant(count, 'index');
    context.startAbility(want).then(() => {
      console.info('[Index] ReviewAbility started');
    }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: '复习中心启动失败', duration: 1500 });
    });
  }

  @Builder
  tabItem(index: number, title: string, icon: string) {
    Column() {
      Text(icon)
        .fontSize(19)
        .opacity(this.currentIndex === index ? 1 : 0.5)
      Text(title)
        .fontSize(10)
        .fontWeight(this.currentIndex === index ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.currentIndex === index ? AppColor.PRIMARY : '#98A2B3')
        .margin({ top: 3 })
    }
    .width('94%')
    .height(50)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.currentIndex === index ? '#EEF4FF' : Color.Transparent)
    .borderRadius(14)
  }

  build() {
    Column() {
      Row() {
        Row() {
          Text('词')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .width(34)
            .height(34)
            .textAlign(TextAlign.Center)
            .borderRadius(11)
            .linearGradient({
              angle: 135,
              colors: [['#3366FF', 0], ['#7A5AF8', 1]]
            })
          Column() {
            Text('轻词典')
              .fontSize(19)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColor.TEXT)
            Text('查词 · 翻译 · 生词本 · 复习')
              .fontSize(10)
              .fontColor(AppColor.SUB)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: 10 })
        }
        .layoutWeight(1)

        Row({ space: 8 }) {
          Text(`生词 ${this.wordCount}`)
            .fontSize(11)
            .fontColor(AppColor.PRIMARY)
            .fontWeight(FontWeight.Medium)
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .backgroundColor(AppColor.PRIMARY_LIGHT)
            .borderRadius(14)
          Text('⚙')
            .fontSize(15)
            .width(32)
            .height(32)
            .textAlign(TextAlign.Center)
            .backgroundColor(AppColor.CARD)
            .borderRadius(16)
            .shadow({ radius: 8, color: '#0F000000', offsetY: 2 })
            .onClick(() => {
              router.pushUrl({ url: 'pages/SettingsPage' });
            })
        }
      }
      .width('100%')
      .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 10, bottom: 8 })

      Tabs({ barPosition: BarPosition.End, controller: this.tabsController }) {
        TabContent() {
          HomeView({
            onSwitchTab: (index: number) => {
              this.switchTab(index);
            },
            onOpenReview: () => {
              this.openReview();
            },
            active: this.currentIndex === 0,
            refreshToken: this.refreshToken
          })
        }
        .tabBar(this.tabItem(0, '首页', '🏠'))

        TabContent() {
          WordBookView({
            onSwitchTab: (index: number) => {
              this.switchTab(index);
            },
            active: this.currentIndex === 1
          })
        }
        .tabBar(this.tabItem(1, '生词本', '📒'))

        TabContent() {
          TranslateView()
        }
        .tabBar(this.tabItem(2, '翻译', '🌐'))

        TabContent() {
          ProfileView({
            onSwitchTab: (index: number) => {
              this.switchTab(index);
            },
            active: this.currentIndex === 3
          })
        }
        .tabBar(this.tabItem(3, '我的', '👤'))
      }
      .barHeight(60)
      .barMode(BarMode.Fixed)
      .barBackgroundColor('#FFFFFF')
      .scrollable(false)
      .animationDuration(200)
      .onChange((index: number) => {
        this.currentIndex = index;
      })
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
