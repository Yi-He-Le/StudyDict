/**
 * 网络释义页（Web 组件）
 * 覆盖能力：使用 Web 组件加载本地 HTML 学习资料；支持地址栏输入自定义网址（含格式校验）；
 *          页面加载中状态、加载失败状态与重试；通过 runJavaScript 把当前单词注入网页。
 */
import { webview } from '@kit.ArkWeb';
import { router } from '@kit.ArkUI';
import { AppColor, AppSize } from '../common/Theme';
import { WordParam } from '../model/Models';

@Entry
@Component
struct WebDictPage {
  @State word: string = '';
  @State address: string = '本地资源 · 词根词缀学习页';
  @State inputUrl: string = '';
  @State loading: boolean = true;
  @State webError: string = '';
  @State injected: string = '';

  private controller: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    const params: WordParam = router.getParams() as WordParam;
    if (params !== undefined && params !== null && params.word !== undefined) {
      this.word = params.word;
    }
  }

  toast(message: string): void {
    this.getUIContext().getPromptAction().showToast({ message: message, duration: 1600 });
  }

  /** 地址校验：必须是 http/https 完整地址 */
  loadAddress(): void {
    const text: string = this.inputUrl.trim();
    if (text.length === 0) {
      this.toast('请输入网址');
      return;
    }
    if (!/^https?:\/\/[^\s]+$/.test(text)) {
      this.toast('网址需以 http:// 或 https:// 开头');
      return;
    }
    this.webError = '';
    this.loading = true;
    try {
      this.controller.loadUrl(text);
      this.address = text;
      this.injected = '';
    } catch (err) {
      this.loading = false;
      this.webError = '网址加载失败，请检查网络或地址是否正确';
    }
  }

  @Builder
  header() {
    Row() {
      Text('‹')
        .fontSize(26)
        .fontColor(AppColor.TEXT)
        .width(34)
        .onClick(() => {
          router.back();
        })
      Text('网络释义')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Text('↻')
        .fontSize(17)
        .fontColor(AppColor.PRIMARY)
        .width(34)
        .textAlign(TextAlign.End)
        .onClick(() => {
          this.webError = '';
          this.controller.refresh();
        })
    }
    .width('100%')
    .height(48)
    .padding({ left: 10, right: AppSize.PAGE_PADDING })
    .backgroundColor(AppColor.CARD)
  }

  @Builder
  addressBar() {
    Column() {
      Row() {
        Text(this.address)
          .fontSize(10)
          .fontColor(AppColor.SUB)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.word.length > 0) {
          Text(`当前词条：${this.word}`)
            .fontSize(10)
            .fontColor(AppColor.PRIMARY)
        }
      }
      .width('100%')

      Row() {
        TextInput({ text: this.inputUrl, placeholder: '输入 https:// 开头的网址加载网页' })
          .layoutWeight(1)
          .height(36)
          .fontSize(12)
          .backgroundColor('#F2F5FA')
          .borderRadius(8)
          .onChange((value: string) => {
            this.inputUrl = value;
          })
        Button('打开')
          .fontSize(12)
          .height(36)
          .width(58)
          .margin({ left: 6 })
          .backgroundColor(AppColor.PRIMARY)
          .fontColor(Color.White)
          .onClick(() => {
            this.loadAddress();
          })
      }
      .width('100%')
      .margin({ top: 6 })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
    .backgroundColor(AppColor.CARD)
  }

  build() {
    Column() {
      this.header()
      this.addressBar()

      Stack() {
        Web({ src: $rawfile('dict_web.html'), controller: this.controller })
          .width('100%')
          .height('100%')
          .domStorageAccess(true)
          .onPageBegin(() => {
            this.loading = true;
            this.webError = '';
          })
          .onPageEnd(() => {
            this.loading = false;
            // 把当前查询的单词注入网页，由网页脚本渲染词条卡片
            if (this.word.length > 0 && this.injected !== this.word) {
              // 使用 JSON.stringify 转义，避免特殊字符破坏注入脚本
              const script: string = `renderWord(${JSON.stringify(this.word)})`;
              this.controller.runJavaScript(script).then(() => {
                this.injected = this.word;
              }).catch(() => {
                console.info('[WebDictPage] inject script failed');
              });
            }
          })
          .onErrorReceive(() => {
            this.loading = false;
            this.webError = '网页加载失败，请检查网络连接后重试';
          })

        if (this.loading) {
          Column() {
            LoadingProgress()
              .width(34)
              .height(34)
              .color(AppColor.PRIMARY)
            Text('网页加载中…')
              .fontSize(11)
              .fontColor(AppColor.SUB)
              .margin({ top: 8 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F4F7FB')
        }

        if (this.webError.length > 0) {
          Column() {
            Text('🌐')
              .fontSize(34)
            Text(this.webError)
              .fontSize(13)
              .fontColor(AppColor.TEXT)
              .textAlign(TextAlign.Center)
              .margin({ top: 10, left: 30, right: 30 })
            Button('重新加载')
              .fontSize(13)
              .height(36)
              .backgroundColor(AppColor.PRIMARY)
              .fontColor(Color.White)
              .margin({ top: 14 })
              .onClick(() => {
                this.webError = '';
                this.loading = true;
                this.controller.refresh();
              })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F4F7FB')
        }
      }
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
