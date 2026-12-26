/**
 * Emitter 事件总线
 * 对应开发要求：使用 Emitter 实现模块间消息通知，完成订阅、处理与取消订阅。
 * 业务场景：
 *   1) 词条详情页收藏/取消收藏后，生词本页与「我的」页自动刷新；
 *   2) 复习中心（第二个 UIAbility）完成复习后，主窗口学习进度同步更新。
 * 说明：内部按「事件 + 回调」登记订阅，取消时只移除该回调，避免误删其他页面的监听。
 */
import { emitter } from '@kit.BasicServicesKit';

interface SubEntry {
  eventId: number;
  callback: (payload: string) => void;
  handler: (data: emitter.EventData) => void;
}

export class EmitterBus {
  /** 生词本数据变化 */
  static readonly EVENT_WORD_BOOK_CHANGED: number = 2001;
  /** 复习完成（携带 "known,unknown"） */
  static readonly EVENT_REVIEW_FINISHED: number = 2002;
  /** 收藏状态变化（携带 "word|true/false"） */
  static readonly EVENT_FAVORITE_CHANGED: number = 2003;
  /** 备考目标切换（携带目标 key） */
  static readonly EVENT_GOAL_CHANGED: number = 2004;

  private static entries: SubEntry[] = [];

  static publish(eventId: number, payload: string): void {
    const event: emitter.InnerEvent = { eventId: eventId };
    const data: emitter.EventData = { data: { 'payload': payload } };
    emitter.emit(event, data);
  }

  static subscribe(eventId: number, callback: (payload: string) => void): void {
    // 同一回调重复订阅时直接忽略，避免一次事件触发多次刷新
    const exists: boolean = EmitterBus.entries.some((entry: SubEntry) => {
      return entry.eventId === eventId && entry.callback === callback;
    });
    if (exists) {
      return;
    }
    const handler: (data: emitter.EventData) => void = (data: emitter.EventData) => {
      if (data.data === undefined) {
        callback('');
        return;
      }
      const map: Record<string, string> = data.data as Record<string, string>;
      const payload: string = map.payload === undefined ? '' : map.payload;
      callback(payload);
    };
    EmitterBus.entries.push({ eventId: eventId, callback: callback, handler: handler });
    emitter.on({ eventId: eventId }, handler);
  }

  /**
   * 取消订阅：传入 callback 时只取消该回调；
   * 不传 callback 时取消该事件在本页登记的全部回调（兼容旧调用，避免误伤其他页面）。
   */
  static unsubscribe(eventId: number, callback?: (payload: string) => void): void {
    const remain: SubEntry[] = [];
    EmitterBus.entries.forEach((entry: SubEntry) => {
      const match: boolean = entry.eventId === eventId &&
        (callback === undefined || entry.callback === callback);
      if (match) {
        emitter.off(eventId, entry.handler);
      } else {
        remain.push(entry);
      }
    });
    EmitterBus.entries = remain;
  }
}
