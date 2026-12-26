/**
 * 文件服务
 * 对应开发要求：实现文件保存、读取等与业务相关的文件管理功能。
 * 业务场景：把生词本导出为 CSV 文件（可用 Excel 打开，便于打印背诵），并支持读回预览与删除。
 */
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { WordBookItem } from '../model/Models';

export interface FileResult {
  ok: boolean;
  path: string;
  content: string;
  bytes: number;
  message: string;
}

export class FileService {
  private static readonly FILE_NAME: string = 'my_wordbook.csv';

  static exportPath(context: common.UIAbilityContext): string {
    return `${context.filesDir}/${FileService.FILE_NAME}`;
  }

  /** 保存生词本到应用沙箱 */
  static exportWordBook(context: common.UIAbilityContext, list: WordBookItem[]): FileResult {
    const path: string = FileService.exportPath(context);
    const lines: string[] = ['单词,音标,释义,掌握状态,复习次数,收藏时间'];
    list.forEach((item: WordBookItem) => {
      const state: string = item.mastered === 1 ? '已掌握' : '待复习';
      lines.push(`${item.word},${item.phonetic},${item.trans},${state},${item.reviewCount},${item.addedAt}`);
    });
    const content: string = lines.join('\n');
    let file: fs.File | null = null;
    try {
      file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      const bytes: number = fs.writeSync(file.fd, content);
      fs.closeSync(file);
      return { ok: true, path: path, content: content, bytes: bytes, message: '导出成功' };
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[FileService] export failed: ${e.message}`);
      if (file !== null) {
        try {
          fs.closeSync(file);
        } catch (closeErr) {
          console.error('[FileService] close file failed');
        }
      }
      return { ok: false, path: path, content: '', bytes: 0, message: `导出失败：${e.message}` };
    }
  }

  /** 读回文件内容，验证文件确实落盘 */
  static readExport(context: common.UIAbilityContext): FileResult {
    const path: string = FileService.exportPath(context);
    try {
      if (!fs.accessSync(path)) {
        return { ok: false, path: path, content: '', bytes: 0, message: '文件不存在，请先导出' };
      }
      const content: string = fs.readTextSync(path);
      const stat: fs.Stat = fs.statSync(path);
      return { ok: true, path: path, content: content, bytes: stat.size, message: '读取成功' };
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      return { ok: false, path: path, content: '', bytes: 0, message: `读取失败：${e.message}` };
    }
  }

  static removeExport(context: common.UIAbilityContext): boolean {
    const path: string = FileService.exportPath(context);
    try {
      if (fs.accessSync(path)) {
        fs.unlinkSync(path);
        return true;
      }
      return false;
    } catch (err) {
      return false;
    }
  }
}
