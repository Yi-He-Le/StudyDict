/**
 * 关系型数据库（RDB）服务
 * 对应开发要求：使用关系型数据库保存业务数据，实现新增、查询、修改、删除（4 项均已实现）。
 * 数据表：
 *   word_book      —— 生词本（收藏的单词与掌握状态）
 *   search_history —— 查询历史
 */
import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { SearchHistoryItem, WordBookItem } from '../model/Models';

const TABLE_WORD_BOOK: string = 'word_book';
const TABLE_HISTORY: string = 'search_history';

const SQL_CREATE_BOOK: string = 'CREATE TABLE IF NOT EXISTS word_book (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
  'word_id INTEGER NOT NULL, ' +
  'word TEXT NOT NULL UNIQUE, ' +
  'trans TEXT NOT NULL, ' +
  'phonetic TEXT, ' +
  'added_at TEXT NOT NULL, ' +
  'mastered INTEGER NOT NULL DEFAULT 0, ' +
  'review_count INTEGER NOT NULL DEFAULT 0)';

const SQL_CREATE_HISTORY: string = 'CREATE TABLE IF NOT EXISTS search_history (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
  'keyword TEXT NOT NULL, ' +
  'time TEXT NOT NULL, ' +
  'hit INTEGER NOT NULL DEFAULT 0)';

export class RdbService {
  private static store: relationalStore.RdbStore | null = null;

  static async init(context: common.UIAbilityContext): Promise<void> {
    if (RdbService.store !== null) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: 'dict.db',
      securityLevel: relationalStore.SecurityLevel.S1
    };
    try {
      const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
      await store.executeSql(SQL_CREATE_BOOK);
      await store.executeSql(SQL_CREATE_HISTORY);
      RdbService.store = store;
      console.info('[RdbService] dict.db ready');
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[RdbService] init failed: ${e.code} ${e.message}`);
    }
  }

  static isReady(): boolean {
    return RdbService.store !== null;
  }

  /** 新增生词（word 唯一，重复收藏走覆盖策略） */
  static async addWord(item: WordBookItem): Promise<number> {
    if (RdbService.store === null) {
      return -1;
    }
    const bucket: relationalStore.ValuesBucket = {
      'word_id': item.wordId,
      'word': item.word,
      'trans': item.trans,
      'phonetic': item.phonetic,
      'added_at': item.addedAt,
      'mastered': item.mastered,
      'review_count': item.reviewCount
    };
    try {
      return await RdbService.store.insert(TABLE_WORD_BOOK, bucket,
        relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[RdbService] addWord failed: ${e.message}`);
      return -1;
    }
  }

  /** 查询生词本 */
  static async queryWordBook(): Promise<WordBookItem[]> {
    const list: WordBookItem[] = [];
    if (RdbService.store === null) {
      return list;
    }
    try {
      const resultSet: relationalStore.ResultSet =
        await RdbService.store.querySql('SELECT * FROM word_book ORDER BY id DESC');
      while (resultSet.goToNextRow()) {
        list.push({
          id: resultSet.getLong(resultSet.getColumnIndex('id')),
          wordId: resultSet.getLong(resultSet.getColumnIndex('word_id')),
          word: resultSet.getString(resultSet.getColumnIndex('word')),
          trans: resultSet.getString(resultSet.getColumnIndex('trans')),
          phonetic: resultSet.getString(resultSet.getColumnIndex('phonetic')),
          addedAt: resultSet.getString(resultSet.getColumnIndex('added_at')),
          mastered: resultSet.getLong(resultSet.getColumnIndex('mastered')),
          reviewCount: resultSet.getLong(resultSet.getColumnIndex('review_count'))
        });
      }
      resultSet.close();
    } catch (err) {
      console.error('[RdbService] queryWordBook failed');
    }
    return list;
  }

  /** 是否已收藏 */
  static async isFavorite(word: string): Promise<boolean> {
    if (RdbService.store === null) {
      return false;
    }
    try {
      const resultSet: relationalStore.ResultSet =
        await RdbService.store.querySql('SELECT id FROM word_book WHERE word = ?', [word]);
      const exists: boolean = resultSet.rowCount > 0;
      resultSet.close();
      return exists;
    } catch (err) {
      return false;
    }
  }

  /** 修改掌握状态 */
  static async updateMastered(id: number, mastered: number): Promise<number> {
    if (RdbService.store === null) {
      return -1;
    }
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_WORD_BOOK);
      predicates.equalTo('id', id);
      const bucket: relationalStore.ValuesBucket = { 'mastered': mastered };
      return await RdbService.store.update(bucket, predicates);
    } catch (err) {
      return -1;
    }
  }

  /** 复习一次：review_count 原子 +1，避免并发使用旧值覆盖 */
  static async increaseReview(id: number): Promise<number> {
    if (RdbService.store === null) {
      return -1;
    }
    try {
      await RdbService.store.executeSql('UPDATE word_book SET review_count = review_count + 1 WHERE id = ?', [id]);
      return 1;
    } catch (err) {
      return -1;
    }
  }

  /** 删除生词 */
  static async deleteWord(id: number): Promise<number> {
    if (RdbService.store === null) {
      return -1;
    }
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_WORD_BOOK);
      predicates.equalTo('id', id);
      return await RdbService.store.delete(predicates);
    } catch (err) {
      return -1;
    }
  }

  static async clearWordBook(): Promise<boolean> {
    if (RdbService.store === null) {
      return false;
    }
    try {
      await RdbService.store.executeSql('DELETE FROM word_book');
      return true;
    } catch (err) {
      return false;
    }
  }

  static async countWords(): Promise<number> {
    return RdbService.queryCount('SELECT COUNT(*) AS total FROM word_book');
  }

  static async countMastered(): Promise<number> {
    return RdbService.queryCount('SELECT COUNT(*) AS total FROM word_book WHERE mastered = 1');
  }

  static async countHistory(): Promise<number> {
    return RdbService.queryCount('SELECT COUNT(*) AS total FROM search_history');
  }

  private static async queryCount(sql: string): Promise<number> {
    if (RdbService.store === null) {
      return 0;
    }
    try {
      const resultSet: relationalStore.ResultSet = await RdbService.store.querySql(sql);
      let total: number = 0;
      if (resultSet.goToFirstRow()) {
        total = resultSet.getLong(resultSet.getColumnIndex('total'));
      }
      resultSet.close();
      return total;
    } catch (err) {
      return 0;
    }
  }

  /** 写入查询历史（同一关键词先删后插，保证列表不重复） */
  static async insertHistory(keyword: string, time: string, hit: number): Promise<number> {
    if (RdbService.store === null) {
      return -1;
    }
    try {
      await RdbService.store.executeSql('DELETE FROM search_history WHERE keyword = ?', [keyword]);
      const bucket: relationalStore.ValuesBucket = {
        'keyword': keyword,
        'time': time,
        'hit': hit
      };
      return await RdbService.store.insert(TABLE_HISTORY, bucket);
    } catch (err) {
      return -1;
    }
  }

  static async queryHistory(limit: number): Promise<SearchHistoryItem[]> {
    const list: SearchHistoryItem[] = [];
    if (RdbService.store === null) {
      return list;
    }
    try {
      const resultSet: relationalStore.ResultSet =
        await RdbService.store.querySql('SELECT * FROM search_history ORDER BY id DESC LIMIT ?', [limit]);
      while (resultSet.goToNextRow()) {
        list.push({
          id: resultSet.getLong(resultSet.getColumnIndex('id')),
          keyword: resultSet.getString(resultSet.getColumnIndex('keyword')),
          time: resultSet.getString(resultSet.getColumnIndex('time')),
          hit: resultSet.getLong(resultSet.getColumnIndex('hit'))
        });
      }
      resultSet.close();
    } catch (err) {
      console.error('[RdbService] queryHistory failed');
    }
    return list;
  }

  static async deleteHistory(id: number): Promise<number> {
    if (RdbService.store === null) {
      return -1;
    }
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_HISTORY);
      predicates.equalTo('id', id);
      return await RdbService.store.delete(predicates);
    } catch (err) {
      return -1;
    }
  }

  static async clearHistory(): Promise<boolean> {
    if (RdbService.store === null) {
      return false;
    }
    try {
      await RdbService.store.executeSql('DELETE FROM search_history');
      return true;
    } catch (err) {
      return false;
    }
  }
}
