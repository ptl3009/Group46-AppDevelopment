import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { Medicine, MedicineRepository } from '../data/MedicineRepository';
import { ReminderService } from '../data/ReminderService';
import { AppDate, CategoryIcons, DoseSlots, MedicineRouteParams, ReviewDisplay, ReviewFilter } from '../common/AppUtils';
import { InfoRow } from '../view/Widgets';

function blankMedicine(): Medicine {
  const blank: Medicine = {
    id: 0, name: '', category: '', expiryMonth: '', quantity: 0, notes: '',
    imageUri: '', memberName: '', reviewStatus: ReviewFilter.PENDING, doseSlots: '', registeredMonth: '',
    unitSize: 0, remaining: -1, doseSize: 1, slotsSince: ''
  };
  return blank;
}

@Entry
@Component
struct MedicineDetail {
  @State item: Medicine = blankMedicine();
  @State found: boolean = false;
  @State loading: boolean = true;
  private targetId: number = 0;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  onPageShow(): void {
    this.load();
  }

  aboutToAppear(): void {
    const params: MedicineRouteParams = router.getParams() as MedicineRouteParams;
    if (params && params.id > 0) {
      this.targetId = params.id;
    }
  }

  private async load(): Promise<void> {
    if (this.targetId <= 0) {
      this.found = false;
      this.loading = false;
      return;
    }
    try {
      const record: Medicine | null = await MedicineRepository.get(this.context, this.targetId);
      if (record) {
        this.item = record;
        this.found = true;
      } else {
        this.found = false;
      }
    } catch {
      this.found = false;
    } finally {
      this.loading = false;
    }
  }

  private openEdit(): void {
    if (!this.found) {
      return;
    }
    const params: MedicineRouteParams = new MedicineRouteParams();
    params.id = this.item.id;
    router.pushUrl({ url: 'pages/EditMedicine', params: params });
  }

  private toggleReview(): void {
    if (!this.found) {
      return;
    }
    const next: string = this.item.reviewStatus === ReviewFilter.CHECKED ? ReviewFilter.PENDING : ReviewFilter.CHECKED;
    MedicineRepository.setReviewStatus(this.context, this.item.id, next).then(() => {
      this.load();
      promptAction.showToast({ message: next === ReviewFilter.CHECKED ? '已标记为已检查' : '已改回待核查' });
    }).catch(() => promptAction.showToast({ message: '操作失败，请重试' }));
  }

  private confirmRemove(): void {
    if (!this.found) {
      return;
    }
    const target: Medicine = this.item;
    AlertDialog.show({
      title: '删除药品记录？',
      message: `「${target.name}」将从本机药箱中移除，该操作不可撤销。`,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除', fontColor: '#B44A43', action: () => {
          MedicineRepository.remove(this.context, target.id).then(() =>
            ReminderService.rebuildAll(this.context)).then(() => {
            promptAction.showToast({ message: '记录已删除' });
            router.back();
          }).catch(() => promptAction.showToast({ message: '删除失败，请重试' }));
        }
      }
    });
  }

  private stockRunway(): string {
    if (this.item.unitSize <= 0 || this.item.remaining < 0) {
      return '';
    }
    const dose: number = this.item.doseSize > 0 ? this.item.doseSize : 1;
    const total: number = this.item.remaining + (this.item.quantity > 0 ? this.item.quantity - 1 : 0) * this.item.unitSize;
    const slots: string[] = AppDate.splitSlots(this.item.doseSlots);
    if (slots.length === 0) {
      return `本盒剩 ${this.item.remaining} 片，共约 ${total} 片 · 未设服用时段，无法估算可用天数`;
    }
    const days: number = Math.round(total / (slots.length * dose));
    return `本盒剩 ${this.item.remaining} 片 · 含未拆共约 ${total} 片，按每次 ${dose} 片估算约可用 ${days} 天`;
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Row({ space: 10 }) {
          Text('‹').fontSize(26).fontColor('#287451').onClick(() => router.back())
          Text('药品详情').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#16251F')
        }.width('100%')

        if (this.loading) {
          Text('正在读取记录…').fontSize(14).fontColor('#718078').width('100%').textAlign(TextAlign.Center)
            .padding({ top: 40, bottom: 40 })
        } else if (!this.found) {
          Column({ space: 10 }) {
            Text('!').fontSize(28).fontColor('#B44A43')
            Text('这条记录已不存在').fontSize(15).fontColor('#1D2B24')
            Text('可能刚被删除，请返回列表查看').fontSize(12).fontColor('#9AA69F')
          }.width('100%').padding({ top: 40, bottom: 40 }).backgroundColor('#FFFFFF').borderRadius(18)
        } else {
          Column({ space: 12 }) {
            Row({ space: 12 }) {
              if (this.item.imageUri.length > 0) {
                Image(this.item.imageUri).width(72).height(72).borderRadius(14).objectFit(ImageFit.Cover)
                  .syncLoad(true)
              } else {
                Image(CategoryIcons.of(this.item.category)).width(72).height(72).borderRadius(14)
                  .objectFit(ImageFit.Cover).backgroundColor('#EEF4F0').syncLoad(true)
              }
              Column({ space: 5 }) {
                Text(this.item.name).fontSize(19).fontWeight(FontWeight.Bold).fontColor('#16251F')
                  .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(`${this.item.category.length > 0 ? this.item.category : '未分类'} · ${this.item.memberName.length > 0 ? this.item.memberName : '通用药'}`)
                  .fontSize(13).fontColor('#718078')
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            }.width('100%')

            Row({ space: 10 }) {
              Text(AppDate.statusOf(this.item.expiryMonth)).fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(AppDate.statusColor(AppDate.statusOf(this.item.expiryMonth)))
                .backgroundColor(AppDate.statusBackground(AppDate.statusOf(this.item.expiryMonth)))
                .padding({ left: 14, right: 14, top: 8, bottom: 8 }).borderRadius(12)
              Text(AppDate.statusDetail(this.item.expiryMonth)).fontSize(12).fontColor('#718078')
              Blank()
            }.width('100%')
          }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

          Column({ space: 0 }) {
            Text('登记信息').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24').width('100%')
              .padding({ top: 4, bottom: 6 })
            InfoRow({ label: '有效期月份', value: this.item.expiryMonth })
            Divider().color('#EEF2EF')
            InfoRow({ label: '数量', value: `${this.item.quantity}` })
            if (this.item.unitSize > 0) {
              Divider().color('#EEF2EF')
              InfoRow({ label: '每盒规格', value: `${this.item.unitSize} 片/袋` })
              Divider().color('#EEF2EF')
              InfoRow({ label: '每次用量', value: `${this.item.doseSize > 0 ? this.item.doseSize : 1} 片/次` })
              Divider().color('#EEF2EF')
              InfoRow({ label: '本盒剩余',
                value: this.item.remaining >= 0 ?
                  `${this.item.remaining} 片${this.item.quantity > 1 ? ` · 另有 ${this.item.quantity - 1} 盒未拆` : ' · 无未拆盒'}`
                  : '未跟踪',
                valueColor: this.item.remaining >= 0 ? '#1D2B24' : '#9AA69F' })
              Divider().color('#EEF2EF')
            } else {
              Divider().color('#EEF2EF')
            }
            InfoRow({ label: '成员归属', value: this.item.memberName.length > 0 ? this.item.memberName : '通用药（全家共用）' })
            Divider().color('#EEF2EF')
            InfoRow({ label: '盘点状态', value: ReviewDisplay.of(this.item.expiryMonth, this.item.reviewStatus),
              valueColor: ReviewDisplay.color(ReviewDisplay.of(this.item.expiryMonth, this.item.reviewStatus)) })
            Divider().color('#EEF2EF')
            InfoRow({ label: '服用时段',
              value: this.item.doseSlots.length > 0 ?
                DoseSlots.summary(DoseSlots.sortByTime(AppDate.splitSlots(this.item.doseSlots))) : '未设置' })
            Divider().color('#EEF2EF')
            InfoRow({ label: '备注', value: this.item.notes.length > 0 ? this.item.notes : '无' })
          }.padding({ left: 16, right: 16, top: 12, bottom: 12 }).width('100%')
            .backgroundColor('#FFFFFF').borderRadius(18)

          if (this.stockRunway().length > 0) {
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                Text('📦').fontSize(13)
                Text('库存观察').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
              }.width('100%')
              Text(this.stockRunway()).fontSize(13).fontColor('#52635A').lineHeight(21).width('100%')
              Text('估算基于每次用量自动扣减：本盒吃完自动开下一盒、数量减一；不构成补药、停药或剂量建议，请以实物核对为准。')
                .fontSize(11).fontColor('#93A098').width('100%').lineHeight(17)
            }.padding(16).width('100%').backgroundColor('#F7FAF8').borderRadius(18)
             .borderWidth(1).borderColor('#E6ECE8')
          }

          Column({ space: 10 }) {
            Button(this.item.reviewStatus === ReviewFilter.CHECKED ? '改回待核查' : '标记为已检查')
              .width('100%').height(46).backgroundColor('#16A34A').borderRadius(13).fontSize(14)
              .fontWeight(FontWeight.Medium).onClick(() => this.toggleReview())
            Row({ space: 10 }) {
              Button('编辑记录').height(44).layoutWeight(1).backgroundColor('#EAF4ED').fontColor('#287451')
                .fontSize(14).borderRadius(13).onClick(() => this.openEdit())
              Button('删除记录').height(44).layoutWeight(1).backgroundColor('#FBE9E7').fontColor('#B44A43')
                .fontSize(14).borderRadius(13).onClick(() => this.confirmRemove())
            }.width('100%')
            Text('盘点状态只记录是否核查过，不判断药品能否继续使用。')
              .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
          }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
        }

        Text('数据保存在本机应用私有数据库 · 删除记录后立即从本机移除').fontSize(11).fontColor('#93A098')
          .width('100%').textAlign(TextAlign.Center)
      }.padding({ left: 20, right: 20, top: 22, bottom: 26 }).width('100%')
    }.scrollBar(BarState.Off).backgroundColor('#F1F5F1').height('100%').width('100%')
  }
}
