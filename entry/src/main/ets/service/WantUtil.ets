/**
 * Want 构造工具
 * 说明：ArkTS 要求对象字面量必须有明确类型，此处集中构造跨 UIAbility 的 Want，
 *      避免在多个页面重复书写 parameters，也便于统一维护能力名。
 */
import { Want } from '@kit.AbilityKit';

export class WantUtil {
  static readonly BUNDLE_NAME: string = 'com.hejiale.dictapp';
  static readonly REVIEW_ABILITY: string = 'ReviewAbility';

  /** 构造「打开复习中心」的 Want，携带复习模式、词数与来源 */
  static reviewWant(count: number, from: string): Want {
    const params: Record<string, Object> = {
      'mode': 'wordbook',
      'count': `${count}`,
      'from': from
    };
    const want: Want = {
      bundleName: WantUtil.BUNDLE_NAME,
      abilityName: WantUtil.REVIEW_ABILITY,
      parameters: params
    };
    return want;
  }
}
