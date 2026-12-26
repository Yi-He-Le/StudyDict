/**
 * HTTP 网络服务
 * 对应开发要求：通过 HTTP 请求接口并展示数据，同时处理请求失败情况。
 * 接口说明：默认请求本机自建 Mock 接口（见工程根目录 mock-server/server.js），
 *          模拟器通过 http://10.0.2.2:3000 访问宿主机；请求失败时由页面降级为本地词库释义，
 *          并给出「离线释义 + 重试」提示，失败路径同样可演示。
 */
import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Word, WordFetchResult } from '../model/Models';

interface ApiEnvelope {
  code: number;
  msg: string;
  data?: Word;
}

export class HttpService {
  /** Mock 接口地址，可在「设置 - 接口地址」中修改 */
  static readonly DEFAULT_HOST: string = 'http://10.0.2.2:3000';

  static wordUrl(host: string, word: string): string {
    return `${host}/api/word?w=${encodeURIComponent(word)}`;
  }

  /** 在线查词；任何异常都收敛为 ok=false，不向界面抛异常 */
  static async fetchWord(host: string, word: string): Promise<WordFetchResult> {
    const startTime: number = Date.now();
    const request: http.HttpRequest = http.createHttp();
    try {
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        connectTimeout: 6000,
        readTimeout: 6000,
        expectDataType: http.HttpDataType.STRING
      };
      const response: http.HttpResponse =
        await request.request(HttpService.wordUrl(host, word), options);
      const cost: number = Date.now() - startTime;
      if (response.responseCode !== http.ResponseCode.OK) {
        const missing: boolean = response.responseCode === 404;
        return {
          ok: false, word: null, online: false, notFound: missing,
          message: missing
            ? '在线接口未收录该词（HTTP 404），已使用本地词库'
            : `接口异常：HTTP ${response.responseCode}，已使用本地词库`,
          cost: cost
        };
      }
      const text: string = response.result as string;
      const envelope: ApiEnvelope = JSON.parse(text) as ApiEnvelope;
      if (envelope.code !== 0 || envelope.data === undefined) {
        return {
          ok: false, word: null, online: false, notFound: true,
          message: `在线词库暂未收录（code=${envelope.code}），已使用本地词库`,
          cost: cost
        };
      }
      return {
        ok: true, word: envelope.data, online: true, notFound: false,
        message: `在线释义 · ${cost}ms`, cost: cost
      };
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      console.error(`[HttpService] fetchWord failed: ${e.code} ${e.message}`);
      return {
        ok: false, word: null, online: false, notFound: false,
        message: e.code !== undefined
          ? `网络请求失败（${e.code}），已切换本地词库`
          : '网络请求失败或数据异常，已切换本地词库',
        cost: Date.now() - startTime
      };
    } finally {
      request.destroy();
    }
  }
}
