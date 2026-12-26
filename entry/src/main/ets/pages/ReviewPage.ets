/**
 * 复习卡片页（ReviewAbility 首页）
 * 覆盖能力：
 *   1) 读取上一个 UIAbility 通过 Want 传入的参数（复习模式 / 词数）；
 *   2) 卡片翻转动画、进度动画、条件渲染（加载 / 无生词 / 正常卡片）；
 *   3) RDB 修改掌握状态与复习次数、Preferences 记录今日学习量；
 *   4) 生命周期：aboutToDisappear 中清理定时器，避免资源泄漏；
 *   5) 通过 router 携带参数跳转结果页。
 */
import { common, Want } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppColor, AppSize, DateUtil } from '../common/Theme';
import { EmptyState, LoadingView } from '../components/CommonWidgets';
import { ReviewWord, WordBookItem } from '../model/Models';
import { RdbService } from '../service/RdbService';
import { PreferenceService } from '../service/PreferenceService';
import { EmitterBus } from '../service/EmitterBus';

@Entry
@Component
struct ReviewPage {
  @State words: ReviewWord[] = [];
  @State index: number = 0;
  @State angle: number = 0;
  @State known: number = 0;
  @State unknown: number = 0;
  @State seconds: number = 0;
  @State loading: boolean = true;
  @State mode: string = 'wordbook';
  @State from: string = 'unknown';
  @State progress: number = 0;

  private timerId: number = -1;
  /** 作答锁：异步写入数据库期间禁止重复点击，避免同一个词被重复计数、掌握率超过 100% */
  private busy: boolean = false;
  /** 是否已经提交结果，防止重复跳转结果页 */
  private finished: boolean = false;

  aboutToAppear(): void {
    const mode: string | undefined = AppStorage.get<string>('reviewMode');
    const from: string | undefined = AppStorage.get<string>('reviewFrom');
    this.mode = mode === undefined ? 'wordbook' : mode;
    this.from = from === undefined ? 'unknown' : from;
    this.loadWords();
  }

  aboutToDisappear(): void {
    this.stopTimer();
    console.info('[ReviewPage] aboutToDisappear: 定时器已清理');
  }

  /** 系统返回键：同样回到词典主窗口，而不是把复习窗口退到后台 */
  onBackPress(): boolean {
    this.returnToMain();
    return true;
  }

  async loadWords(): Promise<void> {
    this.loading = true;
    const book: WordBookItem[] = await RdbService.queryWordBook();
    const countText: string = AppStorage.get<string>('reviewCount') ?? '';
    const parsed: number = Number(countText);
    const limit: number = parsed > 0 ? parsed : book.length;
    const picked: WordBookItem[] = book.slice(0, limit);
    const list: ReviewWord[] = picked.map((item: WordBookItem) => {
      const word: ReviewWord = {
        id: item.id,
        word: item.word,
        trans: item.trans,
        phonetic: item.phonetic,
        reviewCount: item.reviewCount
      };
      return word;
    });
    this.words = list;
    this.loading = false;
    if (list.length > 0) {
      this.startTimer();
    }
  }

  startTimer(): void {
    if (this.timerId !== -1) {
      return;
    }
    this.timerId = setInterval(() => {
      this.seconds = this.seconds + 1;
    }, 1000);
  }

  stopTimer(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  /** 点击卡片翻转查看释义 */
  flip(): void {
    this.getUIContext().animateTo({ duration: 420, curve: Curve.EaseInOut }, () => {
      this.angle = this.angle === 0 ? 180 : 0;
    });
  }

  answer(isKnown: boolean): void {
    if (this.busy || this.finished) {
      return;
    }
    if (this.index >= this.words.length) {
      return;
    }
    this.busy = true;

    const current: ReviewWord = this.words[this.index];
    const nextIndex: number = this.index + 1;
    const isLast: boolean = nextIndex >= this.words.length;

    // 先同步更新计数与卡片状态，界面立即响应
    if (isKnown) {
      this.known = this.known + 1;
    } else {
      this.unknown = this.unknown + 1;
    }
    this.angle = 0;

    // 数据库与首选项写入放到后台执行，绝不阻塞切卡和进入结果页
    this.persist(current, isKnown);

    if (isLast) {
      this.progress = 100;
      this.finish();
      return;
    }
    this.index = nextIndex;
    this.progress = nextIndex * 100 / this.words.length;
    // 短暂防抖，避免同一次点击被重复处理；不再等待数据库
    setTimeout(() => {
      if (!this.finished) {
        this.busy = false;
      }
    }, 180);
  }

  /** 后台落库：复习次数 +1、掌握状态、今日学习量；失败只记录日志，不影响复习流程 */
  private persist(current: ReviewWord, isKnown: boolean): void {
    RdbService.increaseReview(current.id)
      .then(() => RdbService.updateMastered(current.id, isKnown ? 1 : 0))
      .then(() => PreferenceService.addTodayDone(DateUtil.today(), 1))
      .catch((err: Object) => {
        console.error(`[ReviewPage] save review failed: ${JSON.stringify(err)}`);
      });
  }

  finish(): void {
    if (this.finished) {
      return;
    }
    this.finished = true;
    this.busy = true;
    this.stopTimer();
    const total: number = this.words.length;
    // 双重保险：认识 + 待巩固 不超过总词数，掌握率不超过 100%
    const known: number = Math.min(this.known, total);
    const unknown: number = Math.max(0, Math.min(this.unknown, total - known));
    this.progress = 100;
    // 通过 Emitter 通知主窗口（另一个 UIAbility）复习完成
    EmitterBus.publish(EmitterBus.EVENT_REVIEW_FINISHED, `${known},${unknown}`);
    router.replaceUrl({
      url: 'pages/ReviewResultPage',
      params: {
        known: known,
        unknown: unknown,
        total: total,
        seconds: this.seconds,
        mode: this.mode
      }
    }).catch((err: BusinessError) => {
      // 万一跳转失败，恢复按钮可用并提示，避免停在最后一题无法继续
      this.finished = false;
      this.busy = false;
      console.error(`[ReviewPage] replaceUrl failed: ${JSON.stringify(err)}`);
      this.getUIContext().getPromptAction().showToast({ message: '进入结果页失败，请再点一次', duration: 1800 });
    });
  }

  closeAbility(): void {
    this.returnToMain();
  }

  /** 是否已经发起返回主窗口，防止连点重复拉起主窗口 */
  private closing: boolean = false;

  /** 回到主窗口（EntryAbility）：先拉起主窗口，等其真正回到前台后再关闭复习窗口，避免闪退到桌面 */
  private returnToMain(): void {
    if (this.closing) {
      return;
    }
    this.closing = true;
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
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

  @Builder
  header() {
    Row() {
      Text('✕')
        .fontSize(17)
        .fontColor(AppColor.TEXT)
        .width(34)
        .onClick(() => {
          this.closeAbility();
        })
      Column() {
        Text(this.mode === 'wordbook' ? '生词本复习' : '单词复习')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColor.TEXT)
        Text(`来源：${this.from} · 独立 UIAbility（ReviewAbility）`)
          .fontSize(9)
          .fontColor(AppColor.SUB)
          .margin({ top: 2 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Center)

      Text(DateUtil.clockText(this.seconds))
        .fontSize(13)
        .fontColor(AppColor.PRIMARY)
        .width(48)
        .textAlign(TextAlign.End)
    }
    .width('100%')
    .height(48)
    .padding({ left: 10, right: AppSize.PAGE_PADDING })
    .backgroundColor(AppColor.CARD)
  }

  /** 卡片正面：直接读取 this.words[this.index]，确保切卡时 @State index 变化能驱动 UI 刷新 */
  @Builder
  cardFront() {
    Column() {
      Text('英文')
        .fontSize(10)
        .fontColor('#A9B2C1')
      Text(this.words[this.index].word)
        .fontSize(34)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColor.TEXT)
        .margin({ top: 12 })
      Text(this.words[this.index].phonetic)
        .fontSize(13)
        .fontColor(AppColor.SUB)
        .margin({ top: 8 })
      Text('点击卡片查看释义')
        .fontSize(11)
        .fontColor('#B0B7C3')
        .margin({ top: 30 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  /** 卡片反面：同样直接读取当前下标词条，避免 @Builder 值参数不刷新导致一直显示第一个单词 */
  @Builder
  cardBack() {
    Column() {
      Text('释义')
        .fontSize(10)
        .fontColor('#A9B2C1')
      Text(this.words[this.index].word)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColor.TEXT)
        .margin({ top: 8 })
      Text(this.words[this.index].trans)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.PRIMARY)
        .textAlign(TextAlign.Center)
        .margin({ top: 12, left: 20, right: 20 })
      Text(`已复习 ${this.words[this.index].reviewCount} 次`)
        .fontSize(11)
        .fontColor('#A9B2C1')
        .margin({ top: 20 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .rotate({ y: 1, angle: 180 })
  }

  build() {
    Column() {
      this.header()

      if (this.loading) {
        LoadingView({ text: '正在准备复习卡片…' })
      } else if (this.words.length === 0) {
        Column() {
          EmptyState({
            icon: '📒',
            title: '生词本为空',
            desc: '先去主应用查词并收藏，再回来复习',
            actionText: '关闭复习窗口',
            onAction: () => {
              this.closeAbility();
            }
          })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Column() {
          Row() {
            Text(`进度 ${this.index + 1} / ${this.words.length}`)
              .fontSize(12)
              .fontColor(AppColor.SUB)
              .layoutWeight(1)
            Text(`认识 ${this.known} · 待巩固 ${this.unknown}`)
              .fontSize(11)
              .fontColor(AppColor.SUB)
          }
          .width('100%')

          Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(6)
            .color(AppColor.PRIMARY)
            .backgroundColor('#E8EEFA')
            .margin({ top: 8 })

          Stack() {
            if (this.angle < 90) {
              this.cardFront()
            } else {
              this.cardBack()
            }
          }
          .width('100%')
          .height(280)
          .backgroundColor(AppColor.CARD)
          .borderRadius(20)
          .shadow({ radius: 20, color: '#14000000', offsetY: 6 })
          .rotate({ y: 1, angle: this.angle })
          .margin({ top: 20 })
          .onClick(() => {
            this.flip();
          })

          Row({ space: 12 }) {
            Button('不认识')
              .fontSize(15)
              .height(46)
              .layoutWeight(1)
              .backgroundColor('#FEF3F2')
              .fontColor(AppColor.DANGER)
              .onClick(() => {
                this.answer(false);
              })
            Button('认识')
              .fontSize(15)
              .height(46)
              .layoutWeight(1)
              .backgroundColor(AppColor.PRIMARY)
              .fontColor(Color.White)
              .onClick(() => {
                this.answer(true);
              })
          }
          .width('100%')
          .margin({ top: 24 })

          Text('选择后会自动记录掌握状态，并计入今日学习目标')
            .fontSize(10)
            .fontColor('#B0B7C3')
            .margin({ top: 14 })
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 16 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
