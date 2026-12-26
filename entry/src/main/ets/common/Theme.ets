/**
 * 全局设计令牌与通用工具
 * 集中管理配色、圆角、间距与时间格式化，避免页面中出现魔法值。
 * 视觉风格：干净留白 + 柔和蓝色主色 + 大圆角卡片（贴近主流词典 App 的现代观感）。
 */

export class AppColor {
  static readonly PRIMARY: string = '#3366FF';
  static readonly PRIMARY_DEEP: string = '#1F44C9';
  static readonly PRIMARY_LIGHT: string = '#ECF2FF';
  static readonly PRIMARY_SOFT: string = '#F3F7FF';
  static readonly BG: string = '#F4F6FB';
  static readonly CARD: string = '#FFFFFF';
  static readonly TEXT: string = '#111827';
  static readonly SUB: string = '#6B7280';
  static readonly MUTED: string = '#98A2B3';
  static readonly LINE: string = '#EDF0F6';
  static readonly FIELD: string = '#F3F6FB';
  static readonly SUCCESS: string = '#12B76A';
  static readonly WARN: string = '#F79009';
  static readonly DANGER: string = '#F04438';
  static readonly PURPLE: string = '#7A5AF8';
}

export class AppSize {
  static readonly PAGE_PADDING: number = 16;
  static readonly CARD_RADIUS: number = 20;
  static readonly CARD_GAP: number = 12;
  static readonly SMALL_RADIUS: number = 12;
}

/** 时间与文本工具 */
export class DateUtil {
  static pad(value: number): string {
    return value < 10 ? `0${value}` : `${value}`;
  }

  /** yyyy-MM-dd */
  static today(): string {
    const d: Date = new Date();
    return `${d.getFullYear()}-${DateUtil.pad(d.getMonth() + 1)}-${DateUtil.pad(d.getDate())}`;
  }

  /** yyyy-MM-dd HH:mm */
  static nowDateTime(): string {
    const d: Date = new Date();
    return `${DateUtil.today()} ${DateUtil.pad(d.getHours())}:${DateUtil.pad(d.getMinutes())}`;
  }

  /** HH:mm，用于翻译历史 */
  static timeText(): string {
    const d: Date = new Date();
    return `${DateUtil.pad(d.getHours())}:${DateUtil.pad(d.getMinutes())}`;
  }

  /** HH:mm:ss，用于复习计时 */
  static clockText(totalSeconds: number): string {
    const m: number = Math.floor(totalSeconds / 60);
    const s: number = totalSeconds % 60;
    return `${DateUtil.pad(m)}:${DateUtil.pad(s)}`;
  }
}

/** 语言选项，供翻译页与设置页共用 */
export class LanguageOptions {
  static readonly LABELS: string[] = ['英语', '中文'];
  static readonly CODES: string[] = ['en', 'zh'];
}
