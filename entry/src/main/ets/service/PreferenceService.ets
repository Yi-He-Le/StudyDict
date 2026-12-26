/**
 * 首选项（Preferences）服务
 * 对应开发要求：使用首选项保存用户设置，应用重启后能够恢复。
 * 保存内容：自动发音、查词自动加入生词本、每日目标词数、词典数据源、Mock 接口地址、今日学习进度。
 */
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';

export class SettingsKeys {
  static readonly AUTO_SPEAK: string = 'autoSpeak';
  static readonly AUTO_ADD_BOOK: string = 'autoAddBook';
  static readonly DAILY_GOAL: string = 'dailyGoal';
  static readonly DICT_SOURCE: string = 'dictSource';
  static readonly API_HOST: string = 'apiHost';
  static readonly DAILY_DONE: string = 'dailyDone';
  static readonly DAILY_DATE: string = 'dailyDate';
  static readonly EXAM_GOAL: string = 'examGoal';
  static readonly DEEPSEEK_KEY: string = 'deepseekKey';
  static readonly DEEPSEEK_MODEL: string = 'deepseekModel';
}

export class PreferenceService {
  private static readonly STORE_NAME: string = 'dict_settings';
  private static store: preferences.Preferences | null = null;
  /** 今日学习量写入队列：快速连续作答时串行累加，避免并发读旧值造成次数丢失 */
  private static todayQueue: Promise<number> = Promise.resolve(0);

  static async init(context: common.UIAbilityContext): Promise<void> {
    if (PreferenceService.store !== null) {
      return;
    }
    try {
      PreferenceService.store = await preferences.getPreferences(context, PreferenceService.STORE_NAME);
      console.info('[PreferenceService] ready');
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[PreferenceService] init failed: ${e.message}`);
    }
  }

  static isReady(): boolean {
    return PreferenceService.store !== null;
  }

  static getString(key: string, defValue: string): string {
    if (PreferenceService.store === null) {
      return defValue;
    }
    try {
      return PreferenceService.store.getSync(key, defValue) as string;
    } catch (err) {
      return defValue;
    }
  }

  static getBoolean(key: string, defValue: boolean): boolean {
    if (PreferenceService.store === null) {
      return defValue;
    }
    try {
      return PreferenceService.store.getSync(key, defValue) as boolean;
    } catch (err) {
      return defValue;
    }
  }

  static getNumber(key: string, defValue: number): number {
    if (PreferenceService.store === null) {
      return defValue;
    }
    try {
      return PreferenceService.store.getSync(key, defValue) as number;
    } catch (err) {
      return defValue;
    }
  }

  static async putValue(key: string, value: preferences.ValueType): Promise<boolean> {
    if (PreferenceService.store === null) {
      return false;
    }
    try {
      await PreferenceService.store.put(key, value);
      await PreferenceService.store.flush();
      return true;
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[PreferenceService] put ${key} failed: ${e.message}`);
      return false;
    }
  }

  /** 当前备考目标（四级 / 六级 / 考研 / 雅思 / 托福 / 通用） */
  static getExamGoal(): string {
    return PreferenceService.getString(SettingsKeys.EXAM_GOAL, 'cet4');
  }

  /** 今日学习进度：跨天自动重置 */
  static getTodayDone(today: string): number {
    const savedDate: string = PreferenceService.getString(SettingsKeys.DAILY_DATE, '');
    if (savedDate !== today) {
      return 0;
    }
    return PreferenceService.getNumber(SettingsKeys.DAILY_DONE, 0);
  }

  static addTodayDone(today: string, delta: number): Promise<number> {
    const task: () => Promise<number> = (): Promise<number> => {
      return PreferenceService.applyTodayDone(today, delta);
    };
    const next: Promise<number> = PreferenceService.todayQueue.then(task, task);
    PreferenceService.todayQueue = next;
    return next;
  }

  private static async applyTodayDone(today: string, delta: number): Promise<number> {
    const current: number = PreferenceService.getTodayDone(today);
    const next: number = current + delta;
    await PreferenceService.putValue(SettingsKeys.DAILY_DATE, today);
    await PreferenceService.putValue(SettingsKeys.DAILY_DONE, next);
    return next;
  }
}
