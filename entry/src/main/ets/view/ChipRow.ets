@Component
export struct ChipRow {
  @Prop title: string = '';
  @Prop options: string[] = [];
  @Prop current: string = '';
  onPick: (value: string) => void = (value: string) => {};

  build() {
    Column({ space: 8 }) {
      Text(this.title).fontSize(13).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.options, (option: string) => {
            Text(option).fontSize(13)
              .fontColor(this.current === option ? '#FFFFFF' : '#52635A')
              .backgroundColor(this.current === option ? '#287451' : '#F1F5F1')
              .padding({ left: 14, right: 14, top: 8, bottom: 8 }).borderRadius(18)
              .onClick(() => this.onPick(option))
          }, (option: string) => option)
        }
      }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
    }.width('100%')
  }
}
