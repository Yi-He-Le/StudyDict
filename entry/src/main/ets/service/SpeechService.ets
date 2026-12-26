/**
 * 语音朗读服务（系统 CoreSpeechKit TTS）
 * 业务说明：为词条详情提供英语单词朗读，配合「设置 → 自动发音」开关使用。
 * 降级策略：模拟器或设备未安装语音引擎时，createEngine 会失败；此时静默降级，
 *          手动点击朗读按钮则提示「当前设备暂不支持语音朗读」，不影响查词主流程。
 */
import { textToSpeech } from '@kit.CoreSpeechKit';
import { BusinessError } from '@kit.BasicServicesKit';

export class SpeechService {
  private static engine: textToSpeech.TextToSpeechEngine | null = null;
  private static unavailable: boolean = false;
  private static seq: number = 0;
  private static listener: textToSpeech.SpeakListener = {
    onStart: (requestId: string, response: textToSpeech.StartResponse) => {
      console.info(`[SpeechService] start ${requestId}`);
    },
    onComplete: (requestId: string, response: textToSpeech.CompleteResponse) => {
      console.info(`[SpeechService] complete ${requestId}`);
    },
    onStop: (requestId: string, response: textToSpeech.StopResponse) => {
      console.info(`[SpeechService] stop ${requestId}`);
    },
    onError: (requestId: string, errorCode: number, errorMessage: string) => {
      console.error(`[SpeechService] speak error ${requestId}: ${errorCode} ${errorMessage}`);
    }
  };

  private static async ensureEngine(): Promise<textToSpeech.TextToSpeechEngine | null> {
    if (SpeechService.unavailable) {
      return null;
    }
    if (SpeechService.engine !== null) {
      return SpeechService.engine;
    }
    try {
      const params: textToSpeech.CreateEngineParams = {
        language: 'en-US',
        person: 0,
        online: 1
      };
      const engine: textToSpeech.TextToSpeechEngine = await textToSpeech.createEngine(params);
      engine.setListener(SpeechService.listener);
      SpeechService.engine = engine;
      return engine;
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[SpeechService] createEngine failed: ${e.code} ${e.message}`);
      SpeechService.unavailable = true;
      return null;
    }
  }

  /** 朗读单词；返回是否成功提交到语音引擎 */
  static async speak(word: string): Promise<boolean> {
    const text: string = word.trim();
    if (text.length === 0) {
      return false;
    }
    try {
      const engine: textToSpeech.TextToSpeechEngine | null = await SpeechService.ensureEngine();
      if (engine === null) {
        return false;
      }
      if (engine.isBusy()) {
        engine.stop();
      }
      SpeechService.seq = SpeechService.seq + 1;
      const requestId: string = `dict_${Date.now()}_${SpeechService.seq}`;
      engine.speak(text, { requestId: requestId });
      return true;
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[SpeechService] speak failed: ${e.code} ${e.message}`);
      return false;
    }
  }

  /** 停止朗读（页面退出时调用） */
  static stop(): void {
    if (SpeechService.engine === null) {
      return;
    }
    try {
      SpeechService.engine.stop();
    } catch (err) {
      console.info('[SpeechService] stop ignored');
    }
  }

  /** 释放语音引擎（页面退出时调用） */
  static shutdown(): void {
    if (SpeechService.engine === null) {
      return;
    }
    try {
      SpeechService.engine.stop();
      SpeechService.engine.shutdown();
    } catch (err) {
      console.info('[SpeechService] shutdown ignored');
    }
    SpeechService.engine = null;
  }
}
