/**
 * 第二个 UIAbility（ReviewAbility）
 * 职责：接收主窗口通过 Want 传入的复习模式与词数，加载独立的复习窗口；
 *      复习完成后通过 Emitter 把结果回传主窗口（跨 UIAbility 通信）。
 */
import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { RdbService } from '../service/RdbService';
import { PreferenceService } from '../service/PreferenceService';

const DOMAIN: number = 0x0000;
const TAG: string = 'ReviewAbility';

export default class ReviewAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.applyWant(want);
    hilog.info(DOMAIN, TAG, 'onCreate, want applied');
  }

  /** 已存在实例被再次拉起时刷新词数等参数，避免沿用上一次的复习数量 */
  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.applyWant(want);
    hilog.info(DOMAIN, TAG, 'onNewWant, want applied');
  }

  private applyWant(want: Want): void {
    // 解析 Want 参数并写入 AppStorage，供页面读取
    let mode: string = 'wordbook';
    let count: string = '';
    let from: string = 'unknown';
    const params: Record<string, Object> | undefined = want.parameters;
    if (params !== undefined) {
      const modeValue: Object = params.mode;
      const countValue: Object = params.count;
      const fromValue: Object = params.from;
      if (modeValue !== undefined) {
        mode = modeValue as string;
      }
      if (countValue !== undefined) {
        count = countValue as string;
      }
      if (fromValue !== undefined) {
        from = fromValue as string;
      }
    }
    AppStorage.setOrCreate<string>('reviewMode', mode);
    AppStorage.setOrCreate<string>('reviewFrom', from);
    AppStorage.setOrCreate<string>('reviewCount', count);
    hilog.info(DOMAIN, TAG, 'want params: mode=%{public}s count=%{public}s', mode, count);
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.prepare().then(() => {
      windowStage.loadContent('pages/ReviewPage', (err) => {
        if (err.code) {
          hilog.error(DOMAIN, TAG, 'loadContent failed: %{public}s', JSON.stringify(err));
          return;
        }
        hilog.info(DOMAIN, TAG, 'pages/ReviewPage loaded');
      });
    });
  }

  private async prepare(): Promise<void> {
    await PreferenceService.init(this.context);
    await RdbService.init(this.context);
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'onBackground');
  }
}
