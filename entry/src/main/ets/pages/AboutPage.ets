/**
 * 关于页
 * 说明：集中呈现参考对象、核心业务范围、技术覆盖概览与来源声明，便于教师核验。
 */
import { router } from '@kit.ArkUI';
import { AppColor, AppSize } from '../common/Theme';
import { SectionHeader, TagChip } from '../components/CommonWidgets';

interface InfoRow {
  label: string;
  value: string;
}

@Component
struct InfoCard {
  title: string = '';
  rows: InfoRow[] = [];

  build() {
    Column() {
      SectionHeader({ title: this.title })
      Column() {
        ForEach(this.rows, (item: InfoRow) => {
          Row() {
            Text(item.label)
              .fontSize(12)
              .fontColor(AppColor.SUB)
              .width(92)
            Text(item.value)
              .fontSize(12)
              .fontColor(AppColor.TEXT)
              .layoutWeight(1)
          }
          .width('100%')
          .padding({ top: 7, bottom: 7 })
          .alignItems(VerticalAlign.Top)
        }, (item: InfoRow) => item.label)
      }
      .padding({ left: 14, right: 14, bottom: 10 })
    }
    .width('100%')
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
  }
}

@Entry
@Component
struct AboutPage {
  private features: string[] = [
    '查词与双语释义', '生词本管理', '文本翻译', '每日一句', '单词复习', '查询历史', '在线/离线双源'
  ];

  private techs: string[] = [
    '双 UIAbility + Want 传参', '路由参数与返回', '条件渲染', 'ForEach 循环渲染', '状态管理',
    '自定义组件复用', '交互组件与校验', '布局容器与轮播', '生命周期回调', 'Worker 多线程',
    'Emitter 事件', 'Preferences', 'RDB 增删改查', '文件读写', 'HTTP + 失败降级', 'Web 组件', '动画'
  ];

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
      Text('关于本项目')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Text('').width(34)
    }
    .width('100%')
    .height(48)
    .padding({ left: 10, right: AppSize.PAGE_PADDING })
    .backgroundColor(AppColor.CARD)
  }

  build() {
    Column() {
      this.header()

      Scroll() {
        Column({ space: 12 }) {
          Column() {
            Text('轻词典')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            Text('v1.0.0 · 鸿蒙复刻版')
              .fontSize(11)
              .fontColor('#CCFFFFFF')
              .margin({ top: 4 })
          }
          .width('100%')
          .padding({ left: 18, right: 18, top: 24, bottom: 24 })
          .alignItems(HorizontalAlign.Start)
          .borderRadius(AppSize.CARD_RADIUS)
          .linearGradient({
            angle: 135,
            colors: [[AppColor.PRIMARY, 0], ['#7A5AF8', 1]]
          })

          InfoCard({
            title: '项目信息',
            rows: [
              { label: '项目名称', value: '轻词典（StudyDict）' },
              { label: '项目类型', value: '复刻类：重构网易有道词典核心业务' },
              { label: '开发者', value: '何佳乐' },
              { label: '学号', value: '2024030202034' },
              { label: '课程', value: '《鸿蒙应用开发》期末大作业' },
              { label: '运行环境', value: 'DevEco Studio 5.0.13 + HarmonyOS SDK API 17' }
            ]
          })

          InfoCard({
            title: '参考对象与业务边界',
            rows: [
              { label: '参考 APP', value: '网易有道词典（移动端）' },
              {
                label: '重构范围',
                value: '查词与释义、生词本、文本翻译、每日一句、单词复习五个核心模块，不包含社区、课程商城等模块'
              },
              {
                label: '差异说明',
                value: '词库以内置 CET4/CET6 词条替代商业词库；翻译使用本地术语表 Mock 引擎；发音优先调用系统语音引擎，设备不支持时以音标展示'
              },
              {
                label: '局部增强',
                value: '新增 Worker 输入联想、在线/离线双源自动降级、生词本 CSV 导出等工程化能力'
              }
            ]
          })

          Column() {
            SectionHeader({ title: '已实现功能', subtitle: '' })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.features, (item: string) => {
                TagChip({ text: item })
                  .margin({ right: 6, bottom: 6 })
              }, (item: string) => item)
            }
            .width('100%')
            .padding({ left: 14, right: 14, bottom: 12 })
          }
          .width('100%')
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          Column() {
            SectionHeader({ title: '技术覆盖（17 项要求全部实现）', subtitle: '详细对应位置见《使用说明与演示脚本》' })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.techs, (item: string) => {
                TagChip({ text: item, textColor: AppColor.PURPLE, bgColor: '#F4F0FF' })
                  .margin({ right: 6, bottom: 6 })
              }, (item: string) => item)
            }
            .width('100%')
            .padding({ left: 14, right: 14, bottom: 12 })
          }
          .width('100%')
          .backgroundColor(AppColor.CARD)
          .borderRadius(AppSize.CARD_RADIUS)

          InfoCard({
            title: '来源与工具声明',
            rows: [
              { label: '第三方组件', value: '未引入任何第三方 UI 库或工具库，仅使用 HarmonyOS 系统 Kit' },
              { label: '开源代码', value: '未使用开源代码；工程基于 DevEco Studio 官方空模板创建' },
              { label: '词库与例句', value: '词条释义、音标与例句为课程学习用途自建数据，非商业词库拷贝' },
              { label: 'AI 辅助', value: '使用 AI 辅助生成部分示例数据与文档初稿，全部代码经开发者本人编译、运行与逐行核验' }
            ]
          })

          Text('本项目仅用于课程学习与技术演示')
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
