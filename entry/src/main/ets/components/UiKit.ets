import { Theme } from '../common/Theme';

@Component
export struct Tag {
  @Prop text: string = '';
  @Prop bg: string = Theme.NAVY_SOFT;
  @Prop fg: string = Theme.NAVY;
  @Prop fontSize: number = 10;

  build() {
    Text(this.text)
      .fontSize(this.fontSize)
      .fontColor(this.fg)
      .fontWeight(FontWeight.Medium)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .backgroundColor(this.bg)
      .borderRadius(6)
      .maxLines(1)
  }
}

@Component
export struct EmptyHint {
  @Prop glyph: string = '□';
  @Prop title: string = '';
  @Prop detail: string = '';

  build() {
    Column() {
      Text(this.glyph)
        .fontSize(32)
        .fontColor(Theme.MUTED)
      Text(this.title)
        .fontSize(14)
        .fontColor(Theme.SUB)
        .fontWeight(FontWeight.Medium)
        .margin({ top: 12 })
      Text(this.detail)
        .fontSize(11)
        .fontColor(Theme.MUTED)
        .lineHeight(19)
        .textAlign(TextAlign.Center)
        .margin({ top: 6 })
    }
    .width('100%')
    .padding({ top: 44, bottom: 44, left: 24, right: 24 })
  }
}
