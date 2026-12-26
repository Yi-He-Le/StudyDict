/**
 * AI 学习助手页面
 * 业务说明：模仿有道词典 AI 助手，接入 DeepSeek 大模型，支持多轮英语学习问答；
 *          未配置 API Key 或网络异常时降级为离线演示回答。
 * 覆盖能力：条件渲染（在线/离线横幅、发送中、错误气泡）、循环渲染对话气泡、
 *          输入校验、List 滚动到底部、Preferences 读取配置。
 */
import { router } from '@kit.ArkUI';
import { AppColor, AppSize } from '../common/Theme';
import { DeepSeekService, AiMessage, AiResult } from '../service/DeepSeekService';
import { PreferenceService, SettingsKeys } from '../service/PreferenceService';
import { ExamGoal, ExamGoals } from '../model/ExamGoal';

interface ChatBubble {
  id: number;
  role: string;        // user / assistant
  content: string;
  meta: string;
  isError: boolean;
  demo: boolean;
  retryable: boolean;
  retryPrompt: string;
}

interface AiChatParam {
  prompt?: string;
}

@Entry
@Component
struct AiAssistantPage {
  @State bubbles: ChatBubble[] = [];
  @State input: string = '';
  @State sending: boolean = false;
  @State waitingText: string = 'DeepSeek 正在思考…';
  @State hasKey: boolean = false;
  @State modelName: string = DeepSeekService.MODEL_CHAT;
  @State goalTag: string = '四级';
  @State dailyGoal: number = 15;

  private history: AiMessage[] = [];
  private nextId: number = 1;
  private scroller: Scroller = new Scroller();
  /** 会话序号：清空会话后递增，使清空前发出的在途请求结果被丢弃 */
  private chatSeq: number = 0;
  private autoTimer: number = -1;
  private destroyed: boolean = false;

  aboutToAppear(): void {
    this.refreshConfig();
    this.bubbles = [this.welcomeBubble()];
    // 支持从首页 AI 功能块带初始问题进入，自动发送并展示回答
    const params: AiChatParam = router.getParams() as AiChatParam;
    if (params !== undefined && params !== null && params.prompt !== undefined) {
      const first: string = params.prompt.trim();
      if (first.length > 0) {
        this.autoTimer = setTimeout(() => {
          this.autoTimer = -1;
          if (!this.destroyed) {
            this.sendText(first);
          }
        }, 350);
      }
    }
  }

  aboutToDisappear(): void {
    this.destroyed = true;
    if (this.autoTimer !== -1) {
      clearTimeout(this.autoTimer);
      this.autoTimer = -1;
    }
  }

  onPageShow(): void {
    const before: boolean = this.hasKey;
    this.refreshConfig();
    if (this.hasKey && !before) {
      const notice: ChatBubble = {
        id: this.nextId++,
        role: 'assistant',
        content: '已检测到 DeepSeek API Key 配置成功，接下来由 DeepSeek 大模型为你实时解答。',
        meta: `DeepSeek · ${this.modelName}`,
        isError: false,
        demo: false,
        retryable: false,
        retryPrompt: ''
      };
      this.bubbles.push(notice);
      this.scrollToBottom();
    }
  }

  refreshConfig(): void {
    this.hasKey = DeepSeekService.hasKey();
    this.modelName = DeepSeekService.currentModel();
    const goal: ExamGoal = ExamGoals.find(PreferenceService.getExamGoal());
    this.goalTag = goal.name;
    this.dailyGoal = PreferenceService.getNumber(SettingsKeys.DAILY_GOAL, goal.dailyGoal);
  }

  welcomeBubble(): ChatBubble {
    const content: string = `你好，我是「轻词典」AI 学习助手。当前备考目标：${this.goalTag}（每日建议 ${this.dailyGoal} 词）。\n` +
      (this.hasKey
        ? `已接入 DeepSeek（${this.modelName}），可以问我单词辨析、造句、语法、翻译或备考规划。`
        : '当前为离线演示模式（未配置 DeepSeek API Key）：可以输入单词、中文句子或备考计划，也能体验基础讲解。');
    return {
      id: this.nextId++,
      role: 'assistant',
      content: content,
      meta: this.hasKey ? `DeepSeek · ${this.modelName}` : '离线演示模式 · 可在设置中配置 API Key',
      isError: false,
      demo: !this.hasKey,
      retryable: false,
      retryPrompt: ''
    };
  }

  quickPrompts(): string[] {
    return [
      '讲解 abandon',
      'affect 和 effect 怎么区分？',
      `帮我制定${this.goalTag}备考计划`,
      '每天进步一点点',
      '用 phenomenon 造一个六级例句'
    ];
  }

  toast(message: string): void {
    this.getUIContext().getPromptAction().showToast({ message: message, duration: 1600 });
  }

  scrollToBottom(): void {
    setTimeout(() => {
      if (this.destroyed) {
        return;
      }
      const count: number = this.bubbles.length + (this.sending ? 1 : 0);
      if (count > 0) {
        this.scroller.scrollToIndex(count - 1, true);
      }
    }, 80);
  }

  async sendText(raw: string): Promise<void> {
    const text: string = raw.trim();
    if (text.length === 0) {
      this.toast('请输入你的问题');
      return;
    }
    if (text.length > 300) {
      this.toast('问题请控制在 300 字以内');
      return;
    }
    if (this.sending) {
      return;
    }
    const seq: number = this.chatSeq;
    const userBubble: ChatBubble = {
      id: this.nextId++, role: 'user', content: text, meta: '',
      isError: false, demo: false, retryable: false, retryPrompt: ''
    };
    this.bubbles.push(userBubble);
    this.input = '';
    this.sending = true;
    this.waitingText = this.hasKey
      ? (this.modelName === DeepSeekService.MODEL_REASONER ? 'DeepSeek Reasoner 深度思考中…' : 'DeepSeek 正在思考…')
      : '离线演示回答生成中…';
    this.scrollToBottom();

    const result: AiResult = await DeepSeekService.assistantReply(
      this.history, text, this.goalTag, this.dailyGoal);

    // 页面已退出或会话已被清空：丢弃这次在途回答，避免旧答案插入新会话
    if (this.destroyed || seq !== this.chatSeq) {
      return;
    }

    if (result.ok) {
      this.history.push({ role: 'user', content: text });
      this.history.push({ role: 'assistant', content: result.content });
      this.bubbles.push({
        id: this.nextId++, role: 'assistant', content: result.content,
        meta: result.message, isError: false, demo: result.demo,
        retryable: result.retryable, retryPrompt: text
      });
    } else {
      this.bubbles.push({
        id: this.nextId++, role: 'assistant', content: result.message,
        meta: '发送失败', isError: true, demo: false,
        retryable: true, retryPrompt: text
      });
    }
    this.sending = false;
    this.scrollToBottom();
  }

  clearChat(): void {
    // 作废在途请求，清空后旧回答不会再插入新会话
    this.chatSeq = this.chatSeq + 1;
    this.history = [];
    this.bubbles = [this.welcomeBubble()];
    this.sending = false;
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
      Column() {
        Text('AI 学习助手')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColor.TEXT)
        Text(this.hasKey
          ? `DeepSeek · ${this.modelName} · ${this.goalTag}备考`
          : `离线演示模式 · ${this.goalTag}备考`)
          .fontSize(10)
          .fontColor(AppColor.SUB)
          .margin({ top: 1 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('清空')
        .fontSize(12)
        .fontColor(AppColor.SUB)
        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
        .backgroundColor('#F0F2F7')
        .borderRadius(12)
        .onClick(() => {
          this.clearChat();
        })
      Text('⚙')
        .fontSize(15)
        .width(32)
        .height(32)
        .textAlign(TextAlign.Center)
        .backgroundColor(AppColor.CARD)
        .borderRadius(16)
        .margin({ left: 8 })
        .onClick(() => {
          router.pushUrl({ url: 'pages/SettingsPage' });
        })
    }
    .width('100%')
    .height(52)
    .padding({ left: 10, right: AppSize.PAGE_PADDING })
    .backgroundColor(AppColor.CARD)
  }

  @Builder
  offlineBanner() {
    Row() {
      Text('✨')
        .fontSize(12)
      Text('未配置 DeepSeek API Key，当前展示离线演示回答')
        .fontSize(11)
        .fontColor('#B54708')
        .layoutWeight(1)
        .margin({ left: 6 })
      Text('去设置 ›')
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor('#B54708')
        .onClick(() => {
          router.pushUrl({ url: 'pages/SettingsPage' });
        })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
    .backgroundColor('#FFF5E8')
  }

  @Builder
  assistantBubble(item: ChatBubble) {
    Row() {
      Text('AI')
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .width(30)
        .height(30)
        .textAlign(TextAlign.Center)
        .borderRadius(15)
        .linearGradient({
          angle: 135,
          colors: [['#7A5AF8', 0], ['#B39BFF', 1]]
        })
        .margin({ right: 8 })
      Column() {
        Text(item.content)
          .fontSize(14)
          .lineHeight(21)
          .fontColor(item.isError ? AppColor.DANGER : AppColor.TEXT)
          .copyOption(CopyOptions.LocalDevice)
        if (item.meta.length > 0) {
          Text(item.meta)
            .fontSize(9)
            .fontColor(item.demo ? AppColor.WARN : AppColor.MUTED)
            .margin({ top: 6 })
        }
        if (item.retryable && item.retryPrompt.length > 0 && !this.sending) {
          Text('↻ 重新生成')
            .fontSize(11)
            .fontColor(AppColor.PRIMARY)
            .margin({ top: 6 })
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor(AppColor.PRIMARY_LIGHT)
            .borderRadius(10)
            .onClick(() => {
              this.sendText(item.retryPrompt);
            })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .padding(12)
      .backgroundColor(item.isError ? '#FEF3F2' : AppColor.CARD)
      .borderRadius(14)
      .constraintSize({ maxWidth: '78%' })
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  userBubble(item: ChatBubble) {
    Row() {
      Text(item.content)
        .fontSize(14)
        .lineHeight(21)
        .fontColor(Color.White)
        .padding(12)
        .backgroundColor(AppColor.PRIMARY)
        .borderRadius(14)
        .constraintSize({ maxWidth: '78%' })
    }
    .width('100%')
    .justifyContent(FlexAlign.End)
  }

  @Builder
  thinkingBubble() {
    Row() {
      Text('AI')
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .width(30)
        .height(30)
        .textAlign(TextAlign.Center)
        .borderRadius(15)
        .linearGradient({
          angle: 135,
          colors: [['#7A5AF8', 0], ['#B39BFF', 1]]
        })
        .margin({ right: 8 })
      Row() {
        LoadingProgress()
          .width(16)
          .height(16)
          .color(AppColor.PURPLE)
        Text(this.waitingText)
          .fontSize(12)
          .fontColor(AppColor.SUB)
          .margin({ left: 8 })
      }
      .padding(12)
      .backgroundColor(AppColor.CARD)
      .borderRadius(14)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  inputBar() {
    Column() {
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.quickPrompts(), (prompt: string) => {
            Text(prompt)
              .fontSize(11)
              .fontColor(AppColor.PRIMARY)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(AppColor.PRIMARY_LIGHT)
              .borderRadius(14)
              .onClick(() => {
                this.sendText(prompt);
              })
          }, (prompt: string) => prompt)
        }
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')

      Row() {
        TextInput({ text: this.input, placeholder: '问问 AI：单词辨析、造句、翻译、备考规划…' })
          .fontSize(13)
          .height(42)
          .layoutWeight(1)
          .backgroundColor(AppColor.FIELD)
          .borderRadius(21)
          .padding({ left: 14, right: 14 })
          .onChange((value: string) => {
            this.input = value;
          })
          .onSubmit(() => {
            this.sendText(this.input);
          })
        Button(this.sending ? '发送中' : '发送')
          .fontSize(13)
          .height(40)
          .width(68)
          .margin({ left: 8 })
          .backgroundColor(this.sending || this.input.trim().length === 0 ? '#A9BEFF' : AppColor.PRIMARY)
          .fontColor(Color.White)
          .borderRadius(20)
          .enabled(!this.sending)
          .onClick(() => {
            this.sendText(this.input);
          })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 4, bottom: 10 })
    }
    .width('100%')
    .backgroundColor(AppColor.CARD)
    .border({ width: { top: 0.5 }, color: AppColor.LINE })
  }

  build() {
    Column() {
      this.header()
      if (!this.hasKey) {
        this.offlineBanner()
      }

      List({ space: 12, scroller: this.scroller }) {
        ForEach(this.bubbles, (item: ChatBubble) => {
          ListItem() {
            if (item.role === 'user') {
              this.userBubble(item)
            } else {
              this.assistantBubble(item)
            }
          }
        }, (item: ChatBubble) => `${item.id}`)

        if (this.sending) {
          ListItem() {
            this.thinkingBubble()
          }
        }
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 12, bottom: 12 })
      .scrollBar(BarState.Off)

      this.inputBar()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
