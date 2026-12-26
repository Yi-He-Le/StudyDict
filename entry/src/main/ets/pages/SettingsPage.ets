/**
 * 设置页
 * 覆盖能力：首选项读写（重启后恢复）、开关 / 单选 / 滑动条 / 输入框 + 校验、
 *          RDB 清空、文件导出与读回、启动第二个 UIAbility、确认弹窗。
 */
import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { AppColor, AppSize, DateUtil } from '../common/Theme';
import { SectionHeader, TagChip } from '../components/CommonWidgets';
import { PreferenceService, SettingsKeys } from '../service/PreferenceService';
import { RdbService } from '../service/RdbService';
import { FileResult, FileService } from '../service/FileService';
import { HttpService } from '../service/HttpService';
import { EmitterBus } from '../service/EmitterBus';
import { WantUtil } from '../service/WantUtil';
import { WordBookItem } from '../model/Models';
import { ExamGoal, ExamGoals } from '../model/ExamGoal';
import { AiResult, DeepSeekService } from '../service/DeepSeekService';

@Entry
@Component
struct SettingsPage {
  @State autoSpeak: boolean = true;
  @State autoAddBook: boolean = false;
  @State dailyGoal: number = 10;
  @State dictSource: string = 'offline';
  @State apiHost: string = HttpService.DEFAULT_HOST;
  @State hostError: string = '';
  @State fileName: string = '';
  @State fileContent: string = '';
  @State showFile: boolean = false;
  @State savedTip: string = '';
  @State goalKey: string = ExamGoals.DEFAULT_KEY;
  @State aiKey: string = '';
  @State aiModel: string = DeepSeekService.MODEL_CHAT;
  @State aiKeyError: string = '';
  @State aiTesting: boolean = false;
  @State aiTestTip: string = '';
  @State aiTestOk: boolean = false;
  @State aiTipColor: string = '';

  aboutToAppear(): void {
    this.autoSpeak = PreferenceService.getBoolean(SettingsKeys.AUTO_SPEAK, true);
    this.autoAddBook = PreferenceService.getBoolean(SettingsKeys.AUTO_ADD_BOOK, false);
    this.dailyGoal = PreferenceService.getNumber(SettingsKeys.DAILY_GOAL, 10);
    this.dictSource = PreferenceService.getString(SettingsKeys.DICT_SOURCE, 'offline');
    this.apiHost = PreferenceService.getString(SettingsKeys.API_HOST, HttpService.DEFAULT_HOST);
    this.goalKey = PreferenceService.getExamGoal();
    this.aiKey = PreferenceService.getString(SettingsKeys.DEEPSEEK_KEY, '');
    this.aiModel = DeepSeekService.currentModel();
  }

  validateAiKey(value: string): string {
    const text: string = value.trim();
    if (text.length === 0) {
      return '请输入 DeepSeek API Key';
    }
    if (!text.startsWith('sk-')) {
      return 'DeepSeek API Key 通常以 sk- 开头，请检查是否复制完整';
    }
    if (text.length < 20) {
      return 'API Key 长度不正确，请检查是否复制完整';
    }
    return '';
  }

  async saveAiKey(silent: boolean): Promise<boolean> {
    const error: string = this.validateAiKey(this.aiKey);
    this.aiKeyError = error;
    if (error.length > 0) {
      if (!silent) {
        this.toast(error);
      }
      this.aiTipColor = AppColor.DANGER;
      this.aiTestTip = `❌ ${error}`;
      this.aiTestOk = false;
      return false;
    }
    const key: string = this.aiKey.trim();
    this.aiKey = key;
    await PreferenceService.putValue(SettingsKeys.DEEPSEEK_KEY, key);
    if (!silent) {
      this.aiTipColor = AppColor.SUCCESS;
      this.aiTestOk = true;
      this.aiTestTip = `✅ 已保存：${DeepSeekService.maskKey(key)}（${DeepSeekService.currentModel()}）`;
      this.toast('DeepSeek API Key 已保存');
    }
    return true;
  }

  async testAi(): Promise<void> {
    const ok: boolean = await this.saveAiKey(true);
    if (!ok) {
      return;
    }
    this.aiTesting = true;
    this.aiTestOk = false;
    this.aiTipColor = AppColor.SUB;
    this.aiTestTip = '正在连接 DeepSeek 接口…';
    const result: AiResult = await DeepSeekService.testConnection();
    this.aiTesting = false;
    this.aiTestOk = result.ok;
    this.aiTipColor = result.ok ? AppColor.SUCCESS : AppColor.DANGER;
    this.aiTestTip = result.ok ? `✅ ${result.message}` : `❌ ${result.message}`;
  }

  clearAiKey(): void {
    this.aiKey = '';
    this.aiKeyError = '';
    PreferenceService.putValue(SettingsKeys.DEEPSEEK_KEY, '');
    this.aiTestOk = false;
    this.aiTipColor = AppColor.WARN;
    this.aiTestTip = '已清除 API Key，AI 功能将使用离线演示模式';
    this.toast('已清除 DeepSeek API Key');
  }

  selectAiModel(model: string): void {
    this.aiModel = model;
    PreferenceService.putValue(SettingsKeys.DEEPSEEK_MODEL, model);
    this.toast(`已切换模型：${model}`);
  }

  goal(): ExamGoal {
    return ExamGoals.find(this.goalKey);
  }

  async applyGoal(goal: ExamGoal): Promise<void> {
    this.goalKey = goal.key;
    this.dailyGoal = goal.dailyGoal;
    await PreferenceService.putValue(SettingsKeys.EXAM_GOAL, goal.key);
    await PreferenceService.putValue(SettingsKeys.DAILY_GOAL, goal.dailyGoal);
    EmitterBus.publish(EmitterBus.EVENT_GOAL_CHANGED, goal.key);
    this.toast(`已切换为「${goal.name}」，每日目标同步为 ${goal.dailyGoal} 词`);
  }

  toast(message: string): void {
    this.getUIContext().getPromptAction().showToast({ message: message, duration: 1600 });
  }

  validateHost(value: string): string {
    const text: string = value.trim();
    if (text.length === 0) {
      return '接口地址不能为空';
    }
    if (!/^https?:\/\/[^\s]+$/.test(text)) {
      return '请填写以 http:// 或 https:// 开头的完整地址';
    }
    if (text.endsWith('/')) {
      return '地址末尾不要带 /';
    }
    return '';
  }

  async saveHost(): Promise<void> {
    const error: string = this.validateHost(this.apiHost);
    this.hostError = error;
    if (error.length > 0) {
      this.toast(error);
      return;
    }
    await PreferenceService.putValue(SettingsKeys.API_HOST, this.apiHost.trim());
    this.savedTip = `已保存：${this.apiHost.trim()}`;
    this.toast('接口地址已保存');
  }

  confirmClearWords(): void {
    this.getUIContext().showAlertDialog({
      title: '清空生词本',
      message: '将删除全部生词记录（不影响查询历史），操作不可恢复。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '确认清空',
        fontColor: AppColor.DANGER,
        action: () => {
          RdbService.clearWordBook().then(() => {
            EmitterBus.publish(EmitterBus.EVENT_WORD_BOOK_CHANGED, 'clear');
            this.toast('生词本已清空');
          });
        }
      }
    });
  }

  async exportFile(): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const list: WordBookItem[] = await RdbService.queryWordBook();
    const result: FileResult = FileService.exportWordBook(context, list);
    this.toast(result.message);
    if (result.ok) {
      this.fileName = `导出成功 · ${result.bytes} 字节 · ${result.path}`;
      this.fileContent = result.content;
      this.showFile = true;
    }
  }

  readFile(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const result: FileResult = FileService.readExport(context);
    if (result.ok) {
      this.fileName = `读回成功 · ${result.bytes} 字节`;
      this.fileContent = result.content;
      this.showFile = true;
    } else {
      this.toast(result.message);
    }
  }

  async openReviewAbility(): Promise<void> {
    const count: number = await RdbService.countWords();
    if (count === 0) {
      this.toast('生词本为空，先去查词收藏吧');
      return;
    }
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const want = WantUtil.reviewWant(count, 'settings');
    context.startAbility(want).then(() => {
      this.toast('已打开复习中心（独立 UIAbility）');
    }).catch(() => {
      this.toast('复习中心启动失败');
    });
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
      Text('设置')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Text('')
        .width(34)
    }
    .width('100%')
    .height(48)
    .padding({ left: 10, right: AppSize.PAGE_PADDING })
    .backgroundColor(AppColor.CARD)
  }

  @Builder
  switchRow(title: string, desc: string, isOn: boolean, onChange: (value: boolean) => void) {
    Row() {
      Column() {
        Text(title)
          .fontSize(14)
          .fontColor(AppColor.TEXT)
        Text(desc)
          .fontSize(10)
          .fontColor(AppColor.SUB)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: isOn })
        .selectedColor(AppColor.PRIMARY)
        .width(44)
        .height(24)
        .onChange((value: boolean) => {
          onChange(value);
        })
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
  }

  build() {
    Column() {
      this.header()

      Scroll() {
        Column({ space: 12 }) {
          // 学习偏好
          Column() {
            SectionHeader({ title: '学习偏好', subtitle: '修改后立即写入首选项，重启应用仍然生效' })
            Column() {
              Column() {
                Row() {
                  Text('备考目标')
                    .fontSize(14)
                    .fontColor(AppColor.TEXT)
                    .layoutWeight(1)
                  Text(`当前：${this.goal().fullName}`)
                    .fontSize(11)
                    .fontColor(this.goal().color)
                }
                .width('100%')

                Text('切换目标后，首页每日一词取词范围、建议每日学习量与个人页身份标签同步更新')
                  .fontSize(10)
                  .fontColor(AppColor.SUB)
                  .margin({ top: 3, bottom: 10 })
                  .width('100%')

                Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
                  ForEach(ExamGoals.LIST, (goal: ExamGoal) => {
                    Column() {
                      Text(goal.icon)
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.goalKey === goal.key ? Color.White : goal.color)
                        .width(28)
                        .height(28)
                        .textAlign(TextAlign.Center)
                        .backgroundColor(this.goalKey === goal.key ? goal.color : goal.bg)
                        .borderRadius(14)
                      Text(goal.name)
                        .fontSize(13)
                        .fontWeight(this.goalKey === goal.key ? FontWeight.Medium : FontWeight.Normal)
                        .fontColor(this.goalKey === goal.key ? goal.color : AppColor.TEXT)
                        .margin({ top: 4 })
                      Text(`${ExamGoals.wordCount(goal)} 词`)
                        .fontSize(9)
                        .fontColor(AppColor.MUTED)
                        .margin({ top: 1 })
                    }
                    .width('31.5%')
                    .padding({ top: 9, bottom: 8 })
                    .margin({ bottom: 8 })
                    .backgroundColor(this.goalKey === goal.key ? goal.bg : '#F8FAFC')
                    .borderRadius(12)
                    .border({
                      width: this.goalKey === goal.key ? 1.5 : 0,
                      color: goal.color
                    })
                    .onClick(() => {
                      this.applyGoal(goal);
                    })
                  }, (goal: ExamGoal) => goal.key)
                }
                .width('100%')
              }
              .width('100%')
              .padding({ top: 10, bottom: 2 })

              Divider().color(AppColor.LINE).strokeWidth(0.5)

              this.switchRow('自动发音', '进入词条详情时自动朗读单词（需设备支持语音引擎）', this.autoSpeak, (value: boolean) => {
                this.getUIContext().animateTo({ duration: 150 }, () => {
                  this.autoSpeak = value;
                });
                PreferenceService.putValue(SettingsKeys.AUTO_SPEAK, value);
              })
              Divider().color(AppColor.LINE).strokeWidth(0.5)
              this.switchRow('查词自动加入生词本', '查看词条时自动收藏，方便后续复习', this.autoAddBook,
                (value: boolean) => {
                  this.getUIContext().animateTo({ duration: 150 }, () => {
                    this.autoAddBook = value;
                  });
                  PreferenceService.putValue(SettingsKeys.AUTO_ADD_BOOK, value);
                })
              Divider().color(AppColor.LINE).strokeWidth(0.5)

              Column() {
                Row() {
                  Text('每日学习目标')
                    .fontSize(14)
                    .fontColor(AppColor.TEXT)
                    .layoutWeight(1)
                  Text(`${this.dailyGoal} 词`)
                    .fontSize(13)
                    .fontColor(AppColor.PRIMARY)
                }
                .width('100%')

                Slider({
                  value: this.dailyGoal,
                  min: 5,
                  max: 50,
                  step: 5,
                  style: SliderStyle.OutSet
                })
                  .width('100%')
                  .margin({ top: 6 })
                  .selectedColor(AppColor.PRIMARY)
                  .onChange((value: number, mode: SliderChangeMode) => {
                    this.dailyGoal = Math.round(value);
                    // 仅在拖动结束时落盘，避免频繁写首选项
                    if (mode === SliderChangeMode.End) {
                      PreferenceService.putValue(SettingsKeys.DAILY_GOAL, Math.round(value));
                    }
                  })
              }
              .width('100%')
              .padding({ top: 10, bottom: 10 })
            }
            .padding({ left: 14, right: 14, bottom: 6 })
          }
          .width('100%')
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          // AI 能力（DeepSeek）
          Column() {
            SectionHeader({ title: 'AI 能力（DeepSeek）', subtitle: '词条 AI 深度讲解、AI 学习助手；兼容 DeepSeek 官方 Chat API' })
            Column() {
              Row() {
                Text('DeepSeek API Key')
                  .fontSize(14)
                  .fontColor(AppColor.TEXT)
                  .layoutWeight(1)
                TagChip({
                  text: DeepSeekService.hasKey() ? `已配置 · ${DeepSeekService.maskKey(DeepSeekService.apiKey())}` : '未配置 · 离线演示模式',
                  textColor: DeepSeekService.hasKey() ? AppColor.SUCCESS : AppColor.WARN,
                  bgColor: DeepSeekService.hasKey() ? '#E8F8F1' : '#FFF5E8'
                })
              }
              .width('100%')

              TextInput({ text: this.aiKey, placeholder: '粘贴 DeepSeek API Key（sk- 开头）' })
                .type(InputType.Password)
                .fontSize(13)
                .height(42)
                .backgroundColor(AppColor.FIELD)
                .borderRadius(10)
                .margin({ top: 8 })
                .border({
                  width: this.aiKeyError.length > 0 ? 1 : 0,
                  color: AppColor.DANGER
                })
                .onChange((value: string) => {
                  this.aiKey = value;
                  this.aiKeyError = '';
                })

              Text('在 platform.deepseek.com 创建 API Key。Key 仅保存在本机首选项，仅用于课程演示，请勿在公共场合泄露。')
                .fontSize(10)
                .fontColor(AppColor.SUB)
                .margin({ top: 6 })
                .width('100%')

              Row({ space: 8 }) {
                Button(this.aiTesting ? '测试中…' : '保存并测试')
                  .fontSize(12)
                  .height(36)
                  .layoutWeight(1)
                  .backgroundColor(AppColor.PRIMARY)
                  .fontColor(Color.White)
                  .enabled(!this.aiTesting)
                  .onClick(() => {
                    this.testAi();
                  })
                Button('仅保存')
                  .fontSize(12)
                  .height(36)
                  .layoutWeight(1)
                  .backgroundColor(AppColor.PRIMARY_LIGHT)
                  .fontColor(AppColor.PRIMARY)
                  .onClick(() => {
                    this.saveAiKey(false);
                  })
                Button('清除')
                  .fontSize(12)
                  .height(36)
                  .layoutWeight(1)
                  .backgroundColor('#FEF3F2')
                  .fontColor(AppColor.DANGER)
                  .onClick(() => {
                    this.clearAiKey();
                  })
              }
              .width('100%')
              .margin({ top: 10 })

              if (this.aiTestTip.length > 0) {
                Text(this.aiTestTip)
                  .fontSize(11)
                  .fontColor(this.aiTipColor.length > 0 ? this.aiTipColor : AppColor.SUB)
                  .width('100%')
                  .margin({ top: 8 })
              }

              Text('对话模型')
                .fontSize(12)
                .fontColor(AppColor.SUB)
                .width('100%')
                .margin({ top: 12 })

              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
                ForEach(DeepSeekService.MODEL_OPTIONS, (model: string) => {
                  Column() {
                    Text(model)
                      .fontSize(12)
                      .fontWeight(this.aiModel === model ? FontWeight.Medium : FontWeight.Normal)
                      .fontColor(this.aiModel === model ? AppColor.PRIMARY : AppColor.TEXT)
                    Text(model === DeepSeekService.MODEL_REASONER ? '深度推理 · 复杂问题更准，稍慢' : '快速对话 · 日常问答与讲解')
                      .fontSize(9)
                      .fontColor(AppColor.SUB)
                      .margin({ top: 2 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .width('48.5%')
                  .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                  .margin({ bottom: 6 })
                  .backgroundColor(this.aiModel === model ? AppColor.PRIMARY_LIGHT : '#F8FAFC')
                  .borderRadius(10)
                  .border({
                    width: this.aiModel === model ? 1.2 : 0,
                    color: AppColor.PRIMARY
                  })
                  .onClick(() => {
                    this.selectAiModel(model);
                  })
                }, (model: string) => model)
              }
              .width('100%')
            }
            .padding({ left: 14, right: 14, bottom: 12 })
          }
          .width('100%')
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          // 词典数据源
          Column() {
            SectionHeader({ title: '词典数据源', subtitle: '在线优先时先请求 Mock 接口，失败自动降级本地词库' })
            Column() {
              Row({ space: 8 }) {
                Radio({ value: 'offline', group: 'sourceGroup' })
                  .checked(this.dictSource === 'offline')
                  .width(16)
                  .height(16)
                  .onChange((isChecked: boolean) => {
                    if (isChecked) {
                      this.dictSource = 'offline';
                      PreferenceService.putValue(SettingsKeys.DICT_SOURCE, 'offline');
                    }
                  })
                Text('本地优先')
                  .fontSize(13)
                  .fontColor(AppColor.TEXT)
                Blank()
                Radio({ value: 'online', group: 'sourceGroup' })
                  .checked(this.dictSource === 'online')
                  .width(16)
                  .height(16)
                  .onChange((isChecked: boolean) => {
                    if (isChecked) {
                      this.dictSource = 'online';
                      PreferenceService.putValue(SettingsKeys.DICT_SOURCE, 'online');
                    }
                  })
                Text('在线释义优先')
                  .fontSize(13)
                  .fontColor(AppColor.TEXT)
              }
              .width('100%')
              .padding({ top: 6, bottom: 10 })

              Text('Mock 接口地址')
                .fontSize(11)
                .fontColor(AppColor.SUB)
                .width('100%')

              TextInput({ text: this.apiHost, placeholder: 'http://10.0.2.2:3000' })
                .width('100%')
                .height(40)
                .fontSize(12)
                .backgroundColor('#F2F5FA')
                .borderRadius(8)
                .margin({ top: 6 })
                .onChange((value: string) => {
                  this.apiHost = value;
                  this.hostError = '';
                })

              if (this.hostError.length > 0) {
                Text(this.hostError)
                  .fontSize(10)
                  .fontColor(AppColor.DANGER)
                  .width('100%')
                  .margin({ top: 4 })
              }

              if (this.savedTip.length > 0) {
                Text(`✅ ${this.savedTip}`)
                  .fontSize(10)
                  .fontColor(AppColor.SUCCESS)
                  .width('100%')
                  .margin({ top: 4 })
              }

              Row({ space: 8 }) {
                Button('保存地址')
                  .fontSize(12)
                  .height(34)
                  .layoutWeight(1)
                  .backgroundColor(AppColor.PRIMARY)
                  .fontColor(Color.White)
                  .onClick(() => {
                    this.saveHost();
                  })
                Button('恢复默认')
                  .fontSize(12)
                  .height(34)
                  .layoutWeight(1)
                  .backgroundColor('#F2F5FA')
                  .fontColor(AppColor.TEXT)
                  .onClick(() => {
                    this.apiHost = HttpService.DEFAULT_HOST;
                    this.hostError = '';
                    PreferenceService.putValue(SettingsKeys.API_HOST, HttpService.DEFAULT_HOST);
                    this.toast('已恢复默认地址');
                  })
              }
              .width('100%')
              .margin({ top: 8 })
            }
            .padding({ left: 14, right: 14, bottom: 12 })
          }
          .width('100%')
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          // 数据管理
          Column() {
            SectionHeader({ title: '数据管理', subtitle: '文件保存在应用沙箱 files 目录' })
            Column() {
              Row({ space: 8 }) {
                Button('导出生词本')
                  .fontSize(12)
                  .height(34)
                  .layoutWeight(1)
                  .backgroundColor('#F2F5FA')
                  .fontColor(AppColor.TEXT)
                  .onClick(() => {
                    this.exportFile();
                  })
                Button('读回文件')
                  .fontSize(12)
                  .height(34)
                  .layoutWeight(1)
                  .backgroundColor('#F2F5FA')
                  .fontColor(AppColor.TEXT)
                  .onClick(() => {
                    this.readFile();
                  })
              }
              .width('100%')

              Row({ space: 8 }) {
                Button('清空生词本')
                  .fontSize(12)
                  .height(34)
                  .layoutWeight(1)
                  .backgroundColor('#FEF3F2')
                  .fontColor(AppColor.DANGER)
                  .onClick(() => {
                    this.confirmClearWords();
                  })
                Button('打开复习中心')
                  .fontSize(12)
                  .height(34)
                  .layoutWeight(1)
                  .backgroundColor(AppColor.PRIMARY_LIGHT)
                  .fontColor(AppColor.PRIMARY)
                  .onClick(() => {
                    this.openReviewAbility();
                  })
              }
              .width('100%')
              .margin({ top: 8 })

              if (this.showFile) {
                Column() {
                  Text(this.fileName)
                    .fontSize(10)
                    .fontColor(AppColor.SUB)
                    .width('100%')
                  Scroll() {
                    Text(this.fileContent)
                      .fontSize(10)
                      .fontFamily('monospace')
                      .fontColor('#334155')
                      .width('100%')
                  }
                  .height(120)
                  .width('100%')
                  .margin({ top: 6 })
                  .padding(8)
                  .backgroundColor('#F7F9FD')
                  .borderRadius(8)
                }
                .width('100%')
                .margin({ top: 10 })
              }
            }
            .padding({ left: 14, right: 14, bottom: 14 })
          }
          .width('100%')
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          // 关于
          Column() {
            Row() {
              Text('关于本项目')
                .fontSize(14)
                .fontColor(AppColor.TEXT)
                .layoutWeight(1)
              Text('›')
                .fontSize(16)
                .fontColor('#C7CEDB')
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })
            .onClick(() => {
              router.pushUrl({ url: 'pages/AboutPage' });
            })

            Divider().color(AppColor.LINE).strokeWidth(0.5)

            Row() {
              Text('当前数据')
                .fontSize(11)
                .fontColor(AppColor.SUB)
                .layoutWeight(1)
              TagChip({ text: `设置更新时间 ${DateUtil.nowDateTime()}`, textColor: AppColor.SUB, bgColor: '#F5F7FB' })
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })
          }
          .width('100%')
          .padding({ left: 14, right: 14 })
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          Text('首选项文件：dict_settings · 数据库：dict.db')
            .fontSize(10)
            .fontColor('#B0B7C3')
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: 4, bottom: 24 })
        }
        .width('100%')
        .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 10 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColor.BG)
  }
}
