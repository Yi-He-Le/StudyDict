/**
 * 查询历史页
 * 覆盖能力：RDB 查询与删除、循环渲染列表、空数据条件渲染、路由参数传递、确认弹窗。
 */
import { router } from '@kit.ArkUI';
import { AppColor, AppSize } from '../common/Theme';
import { EmptyState, LoadingView } from '../components/CommonWidgets';
import { SearchHistoryItem } from '../model/Models';
import { RdbService } from '../service/RdbService';

@Entry
@Component
struct SearchHistoryPage {
  @State list: SearchHistoryItem[] = [];
  @State loading: boolean = true;

  aboutToAppear(): void {
    this.loadData();
  }

  onPageShow(): void {
    this.loadData();
  }

  async loadData(): Promise<void> {
    this.loading = true;
    this.list = await RdbService.queryHistory(50);
    this.loading = false;
  }

  async removeOne(item: SearchHistoryItem): Promise<void> {
    await RdbService.deleteHistory(item.id);
    this.getUIContext().getPromptAction().showToast({ message: '已删除该条记录', duration: 1500 });
    this.loadData();
  }

  confirmClear(): void {
    this.getUIContext().showAlertDialog({
      title: '清空查询历史',
      message: `将删除全部 ${this.list.length} 条记录，操作不可恢复。`,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '确认清空',
        fontColor: AppColor.DANGER,
        action: () => {
          RdbService.clearHistory().then(() => {
            this.getUIContext().getPromptAction().showToast({ message: '查询历史已清空', duration: 1500 });
            this.loadData();
          });
        }
      }
    });
  }

  @Builder
  header() {
    Row() {
      Text('‹')
        .fontSize(26)
        .fontColor(AppColor.TEXT)
        .width(34)
        .onClick(() => {
          router.back();
        })
      Text('查询历史')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Text(this.list.length > 0 ? '清空' : '')
        .fontSize(12)
        .fontColor(AppColor.DANGER)
        .onClick(() => {
          this.confirmClear();
        })
    }
    .width('100%')
    .height(48)
    .padding({ left: 10, right: AppSize.PAGE_PADDING })
    .backgroundColor(AppColor.CARD)
  }

  build() {
    Column() {
      this.header()

      if (this.loading) {
        LoadingView({ text: '正在读取历史记录…' })
      } else if (this.list.length === 0) {
        EmptyState({
          icon: '🕘',
          title: '暂无查询记录',
          desc: '在首页查过的单词会自动记录，方便再次查看',
          actionText: '去查词',
          onAction: () => {
            router.back();
          }
        })
      } else {
        List() {
          ForEach(this.list, (item: SearchHistoryItem) => {
            ListItem() {
              Row() {
                Column() {
                  Row() {
                    Text(item.keyword)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(AppColor.TEXT)
                    Text(item.hit === 1 ? '词库命中' : '在线查询')
                      .fontSize(9)
                      .fontColor(item.hit === 1 ? AppColor.SUCCESS : AppColor.WARN)
                      .backgroundColor(item.hit === 1 ? '#E8F8F1' : '#FFF4E5')
                      .borderRadius(5)
                      .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                      .margin({ left: 6 })
                  }
                  .alignItems(VerticalAlign.Center)

                  Text(item.time)
                    .fontSize(10)
                    .fontColor('#A9B2C1')
                    .margin({ top: 3 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .onClick(() => {
                  // 只给左侧内容区绑定跳转，避免点右侧删除按钮时误触进入详情
                  router.pushUrl({ url: 'pages/WordDetailPage', params: { word: item.keyword, from: 'history' } });
                })

                Text('✕')
                  .fontSize(13)
                  .fontColor('#B0B7C3')
                  .padding(8)
                  .onClick(() => {
                    this.removeOne(item);
                  })
              }
              .width('100%')
              .padding({ left: 14, right: 10, top: 12, bottom: 12 })
            }
            .margin({ bottom: 8 })
            .backgroundColor(AppColor.CARD)
            .borderRadius(12)
          }, (item: SearchHistoryItem) => `${item.id}`)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 10 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
