/**
 * 生词本视图（生词本 Tab）
 * 覆盖能力：RDB 查询 / 修改 / 删除、筛选分类（条件渲染区分「空生词本」与「筛选无结果」）、
 *          开关交互、文件导出与读回预览、Emitter 订阅刷新、启动第二个 UIAbility 并传递 Want 参数。
 */
import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { AppColor, AppSize } from '../common/Theme';
import { EmptyState, LoadingView, SectionHeader, StatCard, TagChip } from '../components/CommonWidgets';
import { StatItem, WordBookItem } from '../model/Models';
import { RdbService } from '../service/RdbService';
import { EmitterBus } from '../service/EmitterBus';
import { FileResult, FileService } from '../service/FileService';
import { WantUtil } from '../service/WantUtil';

@Component
export struct WordBookView {
  onSwitchTab: (index: number) => void = () => {
  };
  @Prop @Watch('onActiveChanged') active: boolean = false;

  @State list: WordBookItem[] = [];
  @State filter: number = 0; // 0 全部 / 1 待复习 / 2 已掌握
  @State loading: boolean = true;
  @State total: number = 0;
  @State mastered: number = 0;
  @State showFilePanel: boolean = false;
  @State fileTitle: string = '';
  @State fileContent: string = '';
  @State filePath: string = '';
  @State fileBytes: number = 0;
  /** 正在切换掌握状态的词条 id，防止开关回调重复触发 */
  private togglingId: number = -1;
  private onBookChanged: (payload: string) => void = (payload: string) => {
    this.loadData();
  };

  aboutToAppear(): void {
    this.loadData();
    EmitterBus.subscribe(EmitterBus.EVENT_WORD_BOOK_CHANGED, this.onBookChanged);
  }

  aboutToDisappear(): void {
    EmitterBus.unsubscribe(EmitterBus.EVENT_WORD_BOOK_CHANGED, this.onBookChanged);
  }

  onActiveChanged(): void {
    if (this.active) {
      this.loadData();
    }
  }

  async loadData(): Promise<void> {
    this.loading = true;
    const all: WordBookItem[] = await RdbService.queryWordBook();
    this.list = all;
    this.total = all.length;
    this.mastered = all.filter((item: WordBookItem) => item.mastered === 1).length;
    this.loading = false;
  }

  filtered(): WordBookItem[] {
    if (this.filter === 0) {
      return this.list;
    }
    if (this.filter === 1) {
      return this.list.filter((item: WordBookItem) => item.mastered === 0);
    }
    return this.list.filter((item: WordBookItem) => item.mastered === 1);
  }

  statItems(): StatItem[] {
    return [
      { label: '生词总数', value: `${this.total}`, unit: '词' },
      { label: '已掌握', value: `${this.mastered}`, unit: '词' },
      { label: '待复习', value: `${this.total - this.mastered}`, unit: '词' }
    ];
  }

  async toggleMastered(item: WordBookItem): Promise<void> {
    if (this.togglingId === item.id) {
      return;
    }
    this.togglingId = item.id;
    const next: number = item.mastered === 1 ? 0 : 1;
    try {
      const rows: number = await RdbService.updateMastered(item.id, next);
      if (rows > 0) {
        this.getUIContext().getPromptAction().showToast({
          message: next === 1 ? `已标记「${item.word}」为掌握` : `「${item.word}」已移回待复习`,
          duration: 1500
        });
        EmitterBus.publish(EmitterBus.EVENT_WORD_BOOK_CHANGED, item.word);
        await this.loadData();
      }
    } finally {
      this.togglingId = -1;
    }
  }

  async deleteWord(item: WordBookItem): Promise<void> {
    const rows: number = await RdbService.deleteWord(item.id);
    if (rows > 0) {
      this.getUIContext().getPromptAction().showToast({ message: `已从生词本删除「${item.word}」`, duration: 1500 });
      EmitterBus.publish(EmitterBus.EVENT_WORD_BOOK_CHANGED, item.word);
      this.loadData();
    }
  }

  exportFile(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const result: FileResult = FileService.exportWordBook(context, this.list);
    this.getUIContext().getPromptAction().showToast({ message: result.message, duration: 1800 });
    if (result.ok) {
      this.fileTitle = `导出成功 · ${result.bytes} 字节`;
      this.fileContent = result.content;
      this.filePath = result.path;
      this.fileBytes = result.bytes;
      this.showFilePanel = true;
    }
  }

  readFile(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const result: FileResult = FileService.readExport(context);
    if (result.ok) {
      this.fileTitle = `文件读回成功 · ${result.bytes} 字节`;
      this.fileContent = result.content;
      this.filePath = result.path;
      this.fileBytes = result.bytes;
      this.showFilePanel = true;
    } else {
      this.getUIContext().getPromptAction().showToast({ message: result.message, duration: 1800 });
    }
  }

  /** 启动第二个 UIAbility：复习中心，通过 Want 传递复习模式与词数 */
  startReview(): void {
    if (this.list.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '生词本为空，先去查词收藏吧', duration: 1800 });
      return;
    }
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const want = WantUtil.reviewWant(this.list.length, 'wordbook');
    context.startAbility(want).then(() => {
      console.info('[WordBookView] ReviewAbility started');
    }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: '复习中心启动失败', duration: 1500 });
    });
  }

  @Builder
  filterBar() {
    Row({ space: 8 }) {
      ForEach([0, 1, 2], (value: number) => {
        Text(value === 0 ? '全部' : (value === 1 ? '待复习' : '已掌握'))
          .fontSize(12)
          .fontColor(this.filter === value ? Color.White : AppColor.SUB)
          .backgroundColor(this.filter === value ? AppColor.PRIMARY : '#FFFFFF')
          .borderRadius(14)
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .animation({ duration: 200, curve: Curve.EaseOut })
          .onClick(() => {
            this.getUIContext().animateTo({ duration: 200 }, () => {
              this.filter = value;
            });
          })
      }, (value: number) => `${value}`)
    }
    .width('100%')
    .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, bottom: 8 })
  }

  @Builder
  wordBookItem(item: WordBookItem) {
    Column() {
      Row() {
        Column() {
          Row() {
            Text(item.word)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColor.TEXT)
            if (item.mastered === 1) {
              TagChip({ text: '已掌握', textColor: AppColor.SUCCESS, bgColor: '#E8F8F1' })
                .margin({ left: 6 })
            }
          }
          .alignItems(VerticalAlign.Center)

          Text(item.phonetic)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ top: 3 })

          Text(item.trans)
            .fontSize(13)
            .fontColor(AppColor.TEXT)
            .margin({ top: 4 })
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(`复习 ${item.reviewCount} 次 · 收藏于 ${item.addedAt}`)
            .fontSize(10)
            .fontColor('#A9B2C1')
            .margin({ top: 6 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column() {
          Toggle({ type: ToggleType.Switch, isOn: item.mastered === 1 })
            .selectedColor(AppColor.SUCCESS)
            .width(44)
            .height(24)
            .onChange((isOn: boolean) => {
              // 数据刷新导致 isOn 同步变化时也会触发 onChange，这里只在用户真实切换时处理
              if (isOn === (item.mastered === 1)) {
                return;
              }
              this.toggleMastered(item);
            })
          Text('掌握')
            .fontSize(9)
            .fontColor(AppColor.SUB)
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')

      Row() {
        Text('查释义')
          .fontSize(12)
          .fontColor(AppColor.PRIMARY)
          .onClick(() => {
            router.pushUrl({ url: 'pages/WordDetailPage', params: { word: item.word, from: 'wordbook' } });
          })
        Blank()
        Text('删除')
          .fontSize(12)
          .fontColor(AppColor.DANGER)
          .onClick(() => {
            this.deleteWord(item);
          })
      }
      .width('100%')
      .margin({ top: 10 })
      .padding({ top: 8 })
      .border({ width: { top: 0.5 }, color: AppColor.LINE })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .shadow({ radius: 12, color: '#0A2F6BFF', offsetY: 4 })
    .margin({ bottom: AppSize.CARD_GAP })
  }

  @Builder
  filePanel() {
    Column() {
      Row() {
        Text(this.fileTitle)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColor.TEXT)
          .layoutWeight(1)
        Text('关闭')
          .fontSize(13)
          .fontColor(AppColor.PRIMARY)
          .onClick(() => {
            this.showFilePanel = false;
          })
      }
      .width('100%')

      Text(`路径：${this.filePath}`)
        .fontSize(10)
        .fontColor(AppColor.SUB)
        .width('100%')
        .margin({ top: 6 })

      Scroll() {
        Text(this.fileContent)
          .fontSize(10)
          .fontColor('#334155')
          .fontFamily('monospace')
          .width('100%')
      }
      .height(200)
      .width('100%')
      .margin({ top: 8 })
      .padding(8)
      .backgroundColor('#F7F9FD')
      .borderRadius(8)

      Button('删除该文件')
        .fontSize(12)
        .height(34)
        .width('100%')
        .backgroundColor('#FEF3F2')
        .fontColor(AppColor.DANGER)
        .margin({ top: 10 })
        .onClick(() => {
          const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
          FileService.removeExport(context);
          this.showFilePanel = false;
          this.getUIContext().getPromptAction().showToast({ message: '文件已删除', duration: 1500 });
        })
    }
    .width('86%')
    .padding(16)
    .backgroundColor(AppColor.CARD)
    .borderRadius(18)
    .shadow({ radius: 24, color: '#33000000', offsetY: 8 })
    .onClick(() => {
      // 阻止点击面板内部时冒泡到遮罩层
    })
  }

  build() {
    Stack() {
      Column() {
        Row() {
          Column() {
            Text('我的生词本')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColor.TEXT)
            Text('每天复习一点，记得更牢')
              .fontSize(11)
              .fontColor(AppColor.SUB)
              .margin({ top: 4 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Text(`${this.total} 词`)
            .fontSize(11)
            .fontColor(AppColor.PRIMARY)
            .fontWeight(FontWeight.Medium)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .backgroundColor(AppColor.PRIMARY_LIGHT)
            .borderRadius(14)
        }
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 6 })

        Row({ space: 10 }) {
          ForEach(this.statItems(), (item: StatItem) => {
            StatCard({ item: item, accent: AppColor.PRIMARY })
          }, (item: StatItem) => `${item.label}-${item.value}-${item.unit}`)
        }
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 8 })

        Row({ space: 8 }) {
          Button('导出 CSV')
            .fontSize(12)
            .height(34)
            .layoutWeight(1)
            .backgroundColor('#FFFFFF')
            .fontColor(AppColor.TEXT)
            .onClick(() => {
              this.exportFile();
            })
          Button('读回文件')
            .fontSize(12)
            .height(34)
            .layoutWeight(1)
            .backgroundColor('#FFFFFF')
            .fontColor(AppColor.TEXT)
            .onClick(() => {
              this.readFile();
            })
          Button('开始复习')
            .fontSize(12)
            .height(34)
            .layoutWeight(1)
            .backgroundColor(AppColor.PRIMARY)
            .fontColor(Color.White)
            .onClick(() => {
              this.startReview();
            })
        }
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 10, bottom: 10 })

        this.filterBar()

        if (this.loading) {
          LoadingView({ text: '正在读取生词本…' })
        } else if (this.list.length === 0) {
          EmptyState({
            icon: '📒',
            title: '生词本还是空的',
            desc: '在词条详情页点击「加入生词本」，或开启「查词自动加入生词本」',
            actionText: '去首页查词',
            onAction: () => {
              this.onSwitchTab(0);
            }
          })
        } else if (this.filtered().length === 0) {
          EmptyState({
            icon: '🗂',
            title: this.filter === 1 ? '没有待复习的单词' : '还没有已掌握的单词',
            desc: '切换上方筛选条件查看其他单词',
            actionText: '查看全部',
            onAction: () => {
              this.filter = 0;
            }
          })
        } else {
          List() {
            ForEach(this.filtered(), (item: WordBookItem) => {
              ListItem() {
                this.wordBookItem(item)
              }
            }, (item: WordBookItem) => `${item.id}`)
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING })
          .scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .height('100%')

      if (this.showFilePanel) {
        Column() {
          this.filePanel()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .onClick(() => {
          this.showFilePanel = false;
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
