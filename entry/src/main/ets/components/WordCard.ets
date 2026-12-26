/**
 * 词条卡片（自定义组件，复用位置：
 *   1) 首页搜索结果列表；
 *   2) 复习结果页的「本轮单词回顾」列表。
 */
import { AppColor, AppSize } from '../common/Theme';
import { LevelDots, TagChip } from './CommonWidgets';
import { Word } from '../model/Models';

const EMPTY_WORD: Word = {
  id: 0, word: '', phoneticUK: '', phoneticUS: '', pos: '', trans: '',
  enDef: '', example: '', exampleCn: '', tags: [], level: 1
};

@Component
export struct WordCard {
  @Prop word: Word = EMPTY_WORD;
  showExample: boolean = false;
  onTap: () => void = () => {
  };

  build() {
    Column() {
      Row() {
        Column() {
          Row() {
            Text(this.word.word)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColor.TEXT)
            Text(this.word.pos)
              .fontSize(11)
              .fontColor(AppColor.PURPLE)
              .margin({ left: 6 })
          }
          .alignItems(VerticalAlign.Center)

          Text(`${this.word.phoneticUK}  ${this.word.phoneticUS}`)
            .fontSize(11)
            .fontColor(AppColor.SUB)
            .margin({ top: 3 })

          Text(this.word.trans)
            .fontSize(13)
            .fontColor(AppColor.TEXT)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 5 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column() {
          LevelDots({ level: this.word.level })
          Text('›')
            .fontSize(18)
            .fontColor('#C7CEDB')
            .margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.End)
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.showExample && this.word.example.length > 0) {
        Column() {
          Text(this.word.example)
            .fontSize(12)
            .fontColor(AppColor.SUB)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.word.exampleCn)
            .fontSize(12)
            .fontColor('#9AA3B2')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
        .margin({ top: 8 })
        .backgroundColor('#F7F9FD')
        .borderRadius(10)
      }

      if (this.word.tags.length > 0) {
        Row({ space: 6 }) {
          ForEach(this.word.tags, (tag: string) => {
            TagChip({ text: tag })
          }, (tag: string) => tag)
        }
        .margin({ top: 8 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(14)
    .backgroundColor(AppColor.CARD)
    .borderRadius(AppSize.CARD_RADIUS)
    .onClick(() => {
      this.onTap();
    })
  }
}
