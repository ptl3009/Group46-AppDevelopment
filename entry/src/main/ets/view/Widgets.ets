import { NameCount } from '../data/MedicineRepository';

@Component
export struct StatCell {
  @Prop value: string = '';
  @Prop label: string = '';
  @Prop color: string = '#1D2B24';
  @Prop big: boolean = true;

  build() {
    Column({ space: 4 }) {
      Text(this.value).fontSize(this.big ? 22 : 17).fontWeight(FontWeight.Bold).fontColor(this.color)
      Text(this.label).fontSize(this.big ? 11 : 10).fontColor(this.big ? '#718078' : '#8A9C92')
    }.layoutWeight(1)
     .alignItems(this.big ? HorizontalAlign.Start : HorizontalAlign.Center)
  }
}

@Component
export struct InfoRow {
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop valueColor: string = '#1D2B24';

  build() {
    Row({ space: 10 }) {
      Text(this.label).fontSize(13).fontColor('#718078')
      Blank()
      Text(this.value).fontSize(13).fontColor(this.valueColor).fontWeight(FontWeight.Medium)
        .textAlign(TextAlign.End).constraintSize({ maxWidth: '66%' })
    }.width('100%').padding({ top: 9, bottom: 9 }).alignItems(VerticalAlign.Top)
  }
}

@Component
export struct ShareBlock {
  @Prop title: string = '';
  @Prop shares: NameCount[] = [];

  private maxCount(): number {
    let max: number = 0;
    for (let i = 0; i < this.shares.length; i += 1) {
      if (this.shares[i].count > max) {
        max = this.shares[i].count;
      }
    }
    return max > 0 ? max : 1;
  }

  private barWidth(count: number): string {
    return `${Math.round(count * 100 / this.maxCount())}%`;
  }

  build() {
    Column({ space: 10 }) {
      Text(this.title).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24').width('100%')
      ForEach(this.shares, (share: NameCount) => {
        Row({ space: 8 }) {
          Text(share.name).fontSize(12).fontColor('#52635A').width(60).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Stack({ alignContent: Alignment.Start }) {
            Row().width('100%').height(9).backgroundColor('#F1F5F1').borderRadius(5)
            Row().width(this.barWidth(share.count)).height(9).backgroundColor('#287451').borderRadius(5)
          }.layoutWeight(1)
          Text(`${share.count}`).fontSize(12).fontColor('#1D2B24').fontWeight(FontWeight.Medium)
            .width(30).textAlign(TextAlign.End)
        }.width('100%')
      }, (share: NameCount, index: number) => `${share.name}_${index}_${share.count}`)
      if (this.shares.length === 0) {
        Text('暂无数据').fontSize(12).fontColor('#9AA69F').width('100%').textAlign(TextAlign.Center)
      }
    }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
  }
}
