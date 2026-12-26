/**
 * 主 UIAbility（EntryAbility）
 * 职责：应用启动时初始化首选项与数据库，写入首次启动的示例生词，然后加载首页。
 */
import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { RdbService } from '../service/RdbService';
import { PreferenceService } from '../service/PreferenceService';
import { MockData } from '../model/MockData';
import { WordBookItem } from '../model/Models';

const DOMAIN: number = 0x0000;
const TAG: string = 'EntryAbility';

export default class EntryAbility extends UIAbility {
  private mainWindowStage: window.WindowStage | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'onCreate');
  }

  /** 从复习结果页「返回词典」重新唤起主窗口时，关闭二级页面并回到首页 Tab */
  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    const params: Record<string, Object> | undefined = want.parameters;
    let from: string = '';
    if (params !== undefined && params.from !== undefined) {
      from = params.from as string;
    }
    if (from === 'review') {
      AppStorage.setOrCreate<number>('reviewReturnAt', Date.now());
      if (this.mainWindowStage !== null) {
        try {
          this.mainWindowStage.getMainWindowSync().getUIContext().getRouter().clear();
        } catch (err) {
          hilog.error(DOMAIN, TAG, 'clear router failed: %{public}s', JSON.stringify(err));
        }
      }
      hilog.info(DOMAIN, TAG, 'return from review, back to home');
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.mainWindowStage = windowStage;
    this.prepare().then(() => {
      windowStage.loadContent('pages/Index', (err) => {
        if (err.code) {
          hilog.error(DOMAIN, TAG, 'loadContent failed: %{public}s', JSON.stringify(err));
          return;
        }
        hilog.info(DOMAIN, TAG, 'pages/Index loaded');
      });
    });
  }

  /** 初始化首选项与数据库，并在首次启动时写入示例生词，保证生词本有数据可演示 */
  private async prepare(): Promise<void> {
    await PreferenceService.init(this.context);
    await RdbService.init(this.context);
    const count: number = await RdbService.countWords();
    if (count === 0) {
      const demo: WordBookItem[] = MockData.demoWordBook();
      for (const item of demo) {
        await RdbService.addWord(item);
      }
      hilog.info(DOMAIN, TAG, 'demo wordbook inserted: %{public}d', demo.length);
    }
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
