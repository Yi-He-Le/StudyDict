/**
 * 复习结果页
 * 覆盖能力：接收路由参数、条件渲染、循环渲染（复用 WordCard 组件）、动画、关闭 UIAbility。
 */
import { common, Want } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { AppColor, AppSize, DateUtil } from '../common/Theme';
import { StatCard, TagChip } from '../components/CommonWidgets';
import { WordCard } from '../components/WordCard';
import { ReviewResultParam, StatItem, Word, WordBookItem } from '../model/Models';
import { MockData } from '../model/MockData';
import { RdbService } from '../service/RdbService';

@Entry
@Component
struct ReviewResultPage {
  @State known: number = 0;
  @State unknown: number = 0;
  @State total: number = 0;
  @State seconds: number = 0;
  @State mode: string = 'wordbook';
  @State reviewWords: Word[] = [];
  @State rate: number = 0;
  private leaving: boolean = false;
  private closing: boolean = false;

  /** 系统返回键：回到词典主窗口 */
  onBackPress(): boolean {
    this.closeAbility();
    return true;
  }

  aboutToAppear(): void {
    const params: ReviewResultParam = router.getParams() as ReviewResultParam;
    if (params !== undefined && params !== null && params.total !== undefined) {
      const total: number = params.total > 0 ? params.total : 0;
      this.total = total;
      // 容错：认识数不超过总词数，待巩固数不超过剩余词数
      this.known = Math.max(0, Math.min(params.known, total));
      this.unknown = Math.max(0, Math.min(params.unknown, total - this.known));
      this.seconds = params.seconds;
      this.mode = params.mode;
    }
    this.loadReviewWords();
    // 掌握率限制在 0~100 之间，环形进度与百分比都只显示 0%~100%
    const target: number = this.total === 0 ? 0 : Math.min(100, Math.max(0, this.known * 100 / this.total));
    this.getUIContext().animateTo({ duration: 700, curve: Curve.EaseOut }, () => {
      this.rate = target;
    });
  }

  /** 取未掌握的单词作为「本轮重点」，复用 WordCard 组件展示 */
  async loadReviewWords(): Promise<void> {
    // 复习页的写入在后台执行，稍等片刻再查询，确保掌握状态已落库
    await new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, 250);
    });
    const list: WordBookItem[] = await RdbService.queryWordBook();
    const pending: WordBookItem[] = list.filter((item: WordBookItem) => item.mastered === 0).slice(0, 3);
    const words: Word[] = [];
    pending.forEach((item: WordBookItem) => {
      const hit: Word | undefined = MockData.wordOf(item.word);
      if (hit !== undefined) {
        words.push(hit);
      } else {
        const fallback: Word = {
          id: item.wordId, word: item.word, phoneticUK: item.phonetic, phoneticUS: item.phonetic,
          pos: '', trans: item.trans, enDef: '', example: '', exampleCn: '', tags: ['生词本'], level: 2
        };
        words.push(fallback);
      }
    });
    this.reviewWords = words;
  }

  statList(): StatItem[] {
    return [
      { label: '认识', value: `${this.known}`, unit: '词' },
      { label: '待巩固', value: `${this.unknown}`, unit: '词' },
      { label: '用时', value: DateUtil.clockText(this.seconds), unit: '' }
    ];
  }

  closeAbility(): void {
    if (this.closing) {
      return;
    }
    this.closing = true;
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    // 先显式拉起主窗口 EntryAbility（自动回到词典主界面），等待其真正切换前台后再关闭复习窗口
    const want: Want = {
      bundleName: 'com.hejiale.dictapp',
      moduleName: 'entry',
      abilityName: 'EntryAbility',
      parameters: { 'from': 'review' }
    };
    context.startAbility(want).then(() => {
      setTimeout(() => {
        context.terminateSelf();
      }, 350);
    }).catch(() => {
      setTimeout(() => {
        context.terminateSelf();
      }, 150);
    });
  }

  build() {
    Column() {
      Row() {
        Text('复习结果')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColor.TEXT)
          .layoutWeight(1)
        Text('完成')
          .fontSize(13)
          .fontColor(AppColor.PRIMARY)
          .onClick(() => {
            this.closeAbility();
          })
      }
      .width('100%')
      .height(48)
      .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING })
      .backgroundColor(AppColor.CARD)

      Scroll() {
        Column({ space: 12 }) {
          Column() {
            Stack() {
              Progress({ value: this.rate, total: 100, type: ProgressType.Ring })
                .width(120)
                .height(120)
                .color(AppColor.PRIMARY)
                .backgroundColor('#E8EEFA')
                .style({ strokeWidth: 10 })
              Column() {
                Text(`${Math.round(this.rate)}%`)
                  .fontSize(26)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(AppColor.PRIMARY)
                Text('掌握率')
                  .fontSize(10)
                  .fontColor(AppColor.SUB)
              }
            }

            Text(this.rate >= 80 ? '🎉 状态很棒，继续保持！' : '💪 待巩固的单词已回到生词本')
              .fontSize(13)
              .fontColor(AppColor.TEXT)
              .margin({ top: 10 })

            Row({ space: 6 }) {
              TagChip({ text: `模式：${this.mode}`, textColor: AppColor.PURPLE, bgColor: '#F4F0FF' })
              TagChip({ text: `共 ${this.total} 词` })
            }
            .margin({ top: 8 })
          }
          .width('100%')
          .padding({ top: 22, bottom: 22 })
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          Row({ space: 10 }) {
            ForEach(this.statList(), (item: StatItem) => {
              StatCard({ item: item, accent: AppColor.PRIMARY })
            }, (item: StatItem) => item.label)
          }
          .width('100%')

          if (this.reviewWords.length > 0) {
            Column() {
              Row() {
                Text('本轮重点词')
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(AppColor.TEXT)
                  .layoutWeight(1)
                Text('已自动加入下次复习')
                  .fontSize(10)
                  .fontColor(AppColor.SUB)
              }
              .width('100%')
              .margin({ bottom: 8 })

              ForEach(this.reviewWords, (item: Word) => {
                WordCard({ word: item, showExample: false })
                  .margin({ bottom: 10 })
              }, (item: Word) => `${item.id}`)
            }
            .width('100%')
          }

          Row({ space: 10 }) {
            Button('再来一轮')
              .fontSize(14)
              .height(44)
              .layoutWeight(1)
              .backgroundColor('#FFFFFF')
              .fontColor(AppColor.TEXT)
              .onClick(() => {
                if (this.leaving) {
                  return;
                }
                this.leaving = true;
                router.replaceUrl({ url: 'pages/ReviewPage' }).then(() => {
                  this.leaving = false;
                }).catch(() => {
                  this.leaving = false;
                });
              })
            Button('返回词典')
              .fontSize(14)
              .height(44)
              .layoutWeight(1)
              .backgroundColor(AppColor.PRIMARY)
              .fontColor(Color.White)
              .onClick(() => {
                this.closeAbility();
              })
          }
          .width('100%')
          .margin({ top: 6, bottom: 24 })
        }
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 10 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
