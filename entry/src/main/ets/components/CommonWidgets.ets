/**
 * 通用 UI 组件集合
 * 对应开发要求：封装并复用自定义组件（EmptyState / StatCard / TagChip / LevelDots / LoadingView
 * 在首页、生词本、复习结果、翻译等多个业务位置被实际复用）。
 */
import { AppColor, AppSize } from '../common/Theme';
import { StatItem } from '../model/Models';

/** 区块标题：左侧标题 + 右侧操作文字 */
@Component
export struct SectionHeader {
  title: string = '';
  subtitle: string = '';
  actionText: string = '';
  onAction: () => void = () => {
  };

  build() {
    Row() {
      Column() {
        Text(this.title)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColor.TEXT)
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.actionText.length > 0) {
        Text(this.actionText)
          .fontSize(13)
          .fontColor(AppColor.PRIMARY)
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .padding({ left: AppSize.PAGE_PADDING, right: AppSize.PAGE_PADDING, top: 14, bottom: 8 })
  }
}

/** 空数据 / 空结果占位（首页搜索无结果、生词本为空、历史为空 多处复用） */
@Component
export struct EmptyState {
  icon: string = '📭';
  title: string = '暂无数据';
  desc: string = '';
  actionText: string = '';
  onAction: () => void = () => {
  };

  build() {
    Column() {
      Text(this.icon)
        .fontSize(38)
        .margin({ bottom: 10 })
      Text(this.title)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColor.TEXT)
      if (this.desc.length > 0) {
        Text(this.desc)
          .fontSize(12)
          .fontColor(AppColor.SUB)
          .textAlign(TextAlign.Center)
          .margin({ top: 6, left: 24, right: 24 })
      }
      if (this.actionText.length > 0) {
        Button(this.actionText)
          .fontSize(13)
          .height(34)
          .backgroundColor(AppColor.PRIMARY_LIGHT)
          .fontColor(AppColor.PRIMARY)
          .margin({ top: 14 })
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .padding({ top: 36, bottom: 36 })
    .alignItems(HorizontalAlign.Center)
  }
}

/** 加载中占位（查词、联想、复习生成数据时使用） */
@Component
export struct LoadingView {
  text: string = '加载中…';

  build() {
    Column() {
      LoadingProgress()
        .width(36)
        .height(36)
        .color(AppColor.PRIMARY)
      Text(this.text)
        .fontSize(12)
        .fontColor(AppColor.SUB)
        .margin({ top: 10 })
    }
    .width('100%')
    .padding({ top: 40, bottom: 40 })
    .alignItems(HorizontalAlign.Center)
  }
}

/** 统计卡片（「我的」页与生词本页复用） */
@Component
export struct StatCard {
  @Prop item: StatItem = { label: '', value: '0', unit: '' };
  @Prop accent: string = AppColor.PRIMARY;

  build() {
    Column() {
      Row() {
        Text(this.item.value)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.accent)
        if (this.item.unit.length > 0) {
          Text(this.item.unit)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ left: 2, bottom: 3 })
        }
      }
      .alignItems(VerticalAlign.Bottom)

      Text(this.item.label)
        .fontSize(11)
        .fontColor(AppColor.SUB)
        .margin({ top: 4 })
    }
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .layoutWeight(1)
    .height(66)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
  }
}

/** 标签胶囊（词条标签、公告标签复用） */
@Component
export struct TagChip {
  text: string = '';
  textColor: string = AppColor.PRIMARY;
  bgColor: string = AppColor.PRIMARY_LIGHT;

  build() {
    Text(this.text)
      .fontSize(10)
      .fontColor(this.textColor)
      .backgroundColor(this.bgColor)
      .borderRadius(6)
      .padding({ left: 7, right: 7, top: 3, bottom: 3 })
  }
}

/** 错误提示条：展示失败原因并提供重试入口（HTTP 请求失败时使用） */
@Component
export struct ErrorBanner {
  message: string = '';
  onRetry: () => void = () => {
  };

  build() {
    Row() {
      Text('⚠️')
        .fontSize(14)
        .margin({ right: 6 })
      Text(this.message)
        .fontSize(12)
        .fontColor('#B42318')
        .layoutWeight(1)
      Text('重试')
        .fontSize(12)
        .fontColor(AppColor.PRIMARY)
        .fontWeight(FontWeight.Medium)
        .onClick(() => {
          this.onRetry();
        })
    }
    .width('100%')
    .padding(10)
    .backgroundColor('#FEF3F2')
    .borderRadius(10)
    .border({ width: 1, color: '#FECDCA' })
  }
}

/** 难度指示点：level 1~3，用于词条卡片与生词卡片 */
@Component
export struct LevelDots {
  level: number = 1;
  color: string = AppColor.WARN;

  build() {
    Row({ space: 3 }) {
      ForEach([1, 2, 3], (item: number) => {
        Circle()
          .width(5)
          .height(5)
          .fill(item <= this.level ? this.color : AppColor.LINE)
      })
    }
  }
}
