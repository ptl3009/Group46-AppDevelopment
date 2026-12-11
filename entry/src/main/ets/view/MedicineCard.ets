import { Medicine } from '../data/MedicineRepository';
import { AppDate, CategoryIcons, ReviewDisplay } from '../common/AppUtils';

@Component
export struct MedicineCard {
  @Require @Prop item: Medicine;
  @Prop showNotes: boolean = true;
  @Prop stockTag: string = '';
  onOpen: (id: number) => void = (id: number) => {};

  private displayStatus(): string {
    return ReviewDisplay.of(this.item.expiryMonth, this.item.reviewStatus);
  }

  private metaText(): string {
    const cat: string = this.item.category.length > 0 ? this.item.category : '未分类';
    const mem: string = this.item.memberName.length > 0 ? this.item.memberName : '通用药';
    const left: string = this.item.unitSize > 0 && this.item.remaining >= 0 ? ` · 本盒剩 ${this.item.remaining} 片` : '';
    return `${cat} · ${mem} · 数量 ${this.item.quantity}${left}`;
  }

  build() {
    Column() {
      Column({ space: 10 }) {
        Row({ space: 12 }) {
          if (this.item.imageUri.length > 0) {
            Image(this.item.imageUri).width(46).height(46).borderRadius(10).objectFit(ImageFit.Cover)
              .syncLoad(true)
          } else {
            Image(CategoryIcons.of(this.item.category)).width(46).height(46).borderRadius(10)
              .objectFit(ImageFit.Cover).backgroundColor('#EEF4F0').syncLoad(true)
          }

          Column({ space: 5 }) {
            Row({ space: 8 }) {
              Text(this.item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
              if (this.stockTag.length > 0) {
                Text(this.stockTag).fontSize(10)
                  .fontColor(this.stockTag === '快用完' ? '#B44A43' : '#A5670B')
                  .backgroundColor(this.stockTag === '快用完' ? '#FBE9E7' : '#FBF1DE')
                  .padding({ left: 7, right: 7, top: 3, bottom: 3 }).borderRadius(6)
              }
              Row({ space: 3 }) {
                Text(ReviewDisplay.icon(this.displayStatus())).fontSize(8).fontColor('#FFFFFF')
                Text(this.displayStatus()).fontSize(10).fontColor('#FFFFFF')
              }.backgroundColor(ReviewDisplay.color(this.displayStatus()))
               .padding({ left: 7, right: 7, top: 2, bottom: 2 }).borderRadius(6)
            }.width('100%')

            Text(this.metaText()).fontSize(12).fontColor('#718078').width('100%').maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)

          Column({ space: 4 }) {
            Text(this.item.expiryMonth).fontSize(12).fontWeight(FontWeight.Medium)
              .fontColor(AppDate.statusColor(AppDate.statusOf(this.item.expiryMonth)))
              .backgroundColor(AppDate.statusBackground(AppDate.statusOf(this.item.expiryMonth)))
              .padding({ left: 10, right: 10, top: 5, bottom: 5 }).borderRadius(14)
            Text(AppDate.statusDetail(this.item.expiryMonth)).fontSize(10).fontColor('#93A098')
              .textAlign(TextAlign.Center)
            Text('详情 ›').fontSize(10).fontColor('#93A098').textAlign(TextAlign.Center)
          }.alignItems(HorizontalAlign.End)
        }.width('100%')

        if (this.showNotes && this.item.notes.length > 0) {
          Text(this.item.notes).fontSize(12).fontColor('#7D8982').width('100%').maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.width('100%').padding({ left: 14, right: 14, top: 14, bottom: 14 })
       .border({ width: { left: 5 }, color: ReviewDisplay.color(this.displayStatus()) })
    }.width('100%').backgroundColor('#FFFFFF').borderRadius(16).clip(true)
    .onClick(() => this.onOpen(this.item.id))
  }
}
