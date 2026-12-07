import { Medicine } from '../data/MedicineRepository';
import { AppDate, ReviewDisplay } from '../common/AppUtils';

@Component
export struct MedicineCard {
  @Require @Prop item: Medicine;
  @Prop showNotes: boolean = true;
  onOpen: (id: number) => void = (id: number) => {};

  private displayStatus(): string {
    return ReviewDisplay.of(this.item.expiryMonth, this.item.reviewStatus);
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        if (this.item.imageUri.length > 0) {
          Image(this.item.imageUri).width(46).height(46).borderRadius(10).objectFit(ImageFit.Cover)
        } else {
          Column() {
            Text('药').fontSize(16).fontColor('#8FB5A1')
          }.width(46).height(46).borderRadius(10).backgroundColor('#EEF4F0').justifyContent(FlexAlign.Center)
        }

        Column({ space: 4 }) {
          Row({ space: 8 }) {
            Text(this.item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Row({ space: 3 }) {
              Text(ReviewDisplay.icon(this.displayStatus())).fontSize(8).fontColor('#FFFFFF')
              Text(this.displayStatus()).fontSize(10).fontColor('#FFFFFF')
            }.backgroundColor(ReviewDisplay.color(this.displayStatus()))
             .padding({ left: 7, right: 7, top: 2, bottom: 2 }).borderRadius(6)
          }

          Row({ space: 6 }) {
            Text(this.item.category.length > 0 ? this.item.category : '未分类').fontSize(12).fontColor('#718078')
            Text('·').fontSize(12).fontColor('#C3CEC7')
            Text(this.item.memberName.length > 0 ? this.item.memberName : '通用药').fontSize(12).fontColor('#718078')
            Text('·').fontSize(12).fontColor('#C3CEC7')
            Text(`数量 ${this.item.quantity}`).fontSize(12).fontColor('#718078')
          }.width('100%')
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
    }.width('100%').padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .backgroundColor('#FFFFFF').borderRadius(16)
    .border({ width: { left: 5 }, color: ReviewDisplay.color(this.displayStatus()),
      radius: { topLeft: 16, bottomLeft: 16 } })
    .onClick(() => this.onOpen(this.item.id))
  }
}
