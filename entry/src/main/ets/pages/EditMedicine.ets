import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { Medicine, MedicineRepository, Member } from '../data/MedicineRepository';
import { ReminderService } from '../data/ReminderService';
import { AppDate, DoseSlots, MedicineRouteParams, Presets, ReminderSyncResult, ReviewFilter } from '../common/AppUtils';

@Entry
@Component
struct EditMedicine {
  @State editingId: number = 0;
  @State name: string = '';
  @State category: string = '';
  @State expiryMonth: string = '';
  @State quantity: string = '1';
  @State notes: string = '';
  @State imageUri: string = '';
  @State memberName: string = '';
  @State doseSlots: string[] = [];
  @State members: Member[] = [];
  @State unitSize: string = '';
  @State remaining: string = '';
  @State doseSize: string = '1';
  @State status: string = '';
  private quickOffsets: number[] = [-2, -1, 0, 1, 3, 6, 12];
  @State loading: boolean = true;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  async aboutToAppear(): Promise<void> {
    const params: MedicineRouteParams = router.getParams() as MedicineRouteParams;
    this.members = await MedicineRepository.listMembers(this.context);
    if (params && params.id > 0) {
      const item: Medicine | null = await MedicineRepository.get(this.context, params.id);
      if (item) {
        this.editingId = item.id;
        this.name = item.name;
        this.category = item.category;
        this.expiryMonth = item.expiryMonth;
        this.quantity = `${item.quantity}`;
        this.notes = item.notes;
        this.imageUri = item.imageUri;
        this.memberName = item.memberName;
        this.doseSlots = AppDate.splitSlots(item.doseSlots);
        this.unitSize = item.unitSize > 0 ? `${item.unitSize}` : '';
        this.remaining = item.remaining >= 0 ? `${item.remaining}` : '';
        this.doseSize = item.doseSize > 0 ? `${item.doseSize}` : '1';
      }
    }
    this.loading = false;
  }

  private quickMonth(delta: number): void {
    this.expiryMonth = AppDate.offsetMonth(delta);
  }

  private toggleSlot(slot: string): void {
    const index: number = this.doseSlots.indexOf(slot);
    if (index >= 0) {
      this.doseSlots.splice(index, 1);
    } else {
      this.doseSlots.push(slot);
    }
    this.doseSlots = this.doseSlots.slice();
  }

  private customSlots(): string[] {
    const list: string[] = [];
    for (let i = 0; i < this.doseSlots.length; i += 1) {
      if (DoseSlots.isCustom(this.doseSlots[i])) {
        list.push(this.doseSlots[i]);
      }
    }
    return DoseSlots.sortByTime(list);
  }

  private addSlotAt(hour: number, minute: number): void {
    const key: string = DoseSlots.pad(hour) + ':' + DoseSlots.pad(minute);
    if (this.doseSlots.indexOf(key) >= 0) {
      this.status = `已存在 ${key} 的打卡时间`;
      return;
    }
    this.doseSlots.push(key);
    this.doseSlots = DoseSlots.sortByTime(this.doseSlots.slice());
    this.status = '';
  }

  private pickCustomTime(): void {
    this.getUIContext().showTimePickerDialog({
      useMilitaryTime: true,
      selected: new Date(),
      onAccept: (value: TimePickerResult) => {
        if (value.hour !== undefined && value.minute !== undefined) {
          this.addSlotAt(value.hour, value.minute);
        }
      }
    });
  }

  private chooseImage(): void {
    const picker = new photoAccessHelper.PhotoViewPicker();
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    picker.select(options).then((result: photoAccessHelper.PhotoSelectResult) => {
      if (result.photoUris.length > 0) {
        this.imageUri = result.photoUris[0];
      }
    }).catch(() => this.status = '图片选择未完成');
  }

  private async save(): Promise<void> {
    const trimmed: string = this.name.trim();
    if (trimmed.length === 0) {
      this.status = '请填写药品名称';
      return;
    }
    if (!AppDate.isValidMonth(this.expiryMonth)) {
      this.status = '有效期请按 YYYY-MM 填写，例如 2027-03';
      return;
    }
    const amount: number = Number.parseInt(this.quantity, 10);
    if (!Number.isFinite(amount) || amount < 0) {
      this.status = '数量请填写大于或等于 0 的整数';
      return;
    }
    let unit: number = 0;
    if (this.unitSize.trim().length > 0) {
      unit = Number.parseInt(this.unitSize, 10);
      if (!Number.isFinite(unit) || unit <= 0) {
        this.status = '每盒规格请填写大于 0 的整数，或留空';
        return;
      }
    }
    let dose: number = 1;
    if (this.doseSize.trim().length > 0) {
      dose = Number.parseInt(this.doseSize, 10);
      if (!Number.isFinite(dose) || dose <= 0) {
        this.status = '每次用量请填写大于 0 的整数';
        return;
      }
    }
    let left: number = -1;
    if (this.remaining.trim().length > 0) {
      left = Number.parseInt(this.remaining, 10);
      if (!Number.isFinite(left) || left < 0) {
        this.status = '当前剩余请填写大于或等于 0 的整数，或留空';
        return;
      }
      if (unit > 0 && left > unit) {
        this.status = '当前剩余指正在用的这盒，不应超过每盒规格';
        return;
      }
    }
    const duplicated: number = await MedicineRepository.countByName(this.context, trimmed, this.editingId);
    if (duplicated > 0) {
      AlertDialog.show({
        title: '已有同名药品',
        message: `药箱中已存在「${trimmed}」，仍要新增一条记录吗？`,
        primaryButton: { value: '返回修改', action: () => {} },
        secondaryButton: {
          value: '继续保存', fontColor: '#287451', action: () => {
            this.doSave(trimmed, amount, unit, left, dose);
          }
        }
      });
      return;
    }
    this.doSave(trimmed, amount, unit, left, dose);
  }

  private async doSave(trimmed: string, amount: number, unit: number, left: number, dose: number): Promise<void> {
    try {
      const item: Medicine = {
        id: this.editingId, name: trimmed, category: this.category.trim(), expiryMonth: this.expiryMonth,
        quantity: amount, notes: this.notes, imageUri: this.imageUri, memberName: this.memberName,
        reviewStatus: ReviewFilter.PENDING, doseSlots: this.doseSlots.join(','), registeredMonth: '',
        unitSize: unit, remaining: left, doseSize: dose,
        // 时段生效时间由 MedicineRepository.save 依据数据库旧值重新计算，此处传空占位即可
        slotsSince: ''
      };
      await MedicineRepository.save(this.context, item);
      const sync: ReminderSyncResult = await ReminderService.syncMedicine(this.context);
      if (this.doseSlots.length > 0) {
        if (sync.published === 0 && sync.errorText.length > 0) {
          promptAction.showToast({ message: `提醒同步失败：${sync.errorText}`, duration: 3500 });
        } else if (sync.failed > 0) {
          promptAction.showToast({ message: `已同步 ${sync.published} 个，失败 ${sync.failed} 个：${sync.errorText}`, duration: 3500 });
        } else if (sync.skipped > 0) {
          promptAction.showToast({ message: `已同步 ${sync.published} 个；${sync.skipped} 个跳过（已过期或超出数量）`, duration: 3200 });
        } else {
          promptAction.showToast({ message: `已同步到系统日历 · ${DoseSlots.summary(this.doseSlots)}`, duration: 2500 });
        }
      }
      router.back();
    } catch {
      this.status = '保存失败，请检查输入后重试';
    }
  }

  @Builder
  private section(title: string) {
    Text(title).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24').width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Row({ space: 10 }) {
          Text('‹').fontSize(26).fontColor('#287451').onClick(() => router.back())
          Column({ space: 3 }) {
            Text(this.editingId > 0 ? '编辑药品' : '登记药品').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#16251F')
            Text(this.editingId > 0 ? '修改后保存，成员归属同步更新' : '填写名称与效期即可入库').fontSize(12).fontColor('#718078')
          }.alignItems(HorizontalAlign.Start)
        }.width('100%')

        Column({ space: 12 }) {
          Column({ space: 6 }) {
            Text('药品名称').fontSize(13).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
            TextInput({ text: this.name, placeholder: '例如：复方感冒灵颗粒' })
              .fontColor('#1D2B24').placeholderColor('#93A098')
              .onChange((v: string) => this.name = v)
              .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 12, right: 12 })
          }.width('100%')
          Column({ space: 8 }) {
            Text('分类').fontSize(13).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
            TextInput({ text: this.category, placeholder: '可直接填写，或从下方选择' })
              .fontColor('#1D2B24').placeholderColor('#93A098')
              .onChange((v: string) => this.category = v)
              .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 12, right: 12 })
            Scroll() {
              Row({ space: 8 }) {
                ForEach(Presets.CATEGORIES, (option: string) => {
                  Text(option).fontSize(13)
                    .fontColor(this.category === option ? '#FFFFFF' : '#52635A')
                    .backgroundColor(this.category === option ? '#287451' : '#F1F5F1')
                    .padding({ left: 13, right: 13, top: 8, bottom: 8 }).borderRadius(18)
                    .onClick(() => this.category = option)
                }, (option: string) => option)
              }
            }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
          }.width('100%')
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        Column({ space: 12 }) {
          this.section('有效期与数量')
          Column({ space: 6 }) {
            Text('有效期月份（YYYY-MM）').fontSize(13).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
            TextInput({ text: this.expiryMonth, placeholder: '例如：2027-03' })
              .fontColor('#1D2B24').placeholderColor('#93A098')
              .onChange((v: string) => this.expiryMonth = v)
              .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 12, right: 12 })
          }.width('100%')
          Scroll() {
            Row({ space: 8 }) {
              ForEach(this.quickOffsets, (delta: number) => {
                Text(delta === 0 ? '本月' : (delta > 0 ? `+${delta} 月` : `${delta} 月`))
                  .fontSize(13).fontColor(this.expiryMonth === AppDate.offsetMonth(delta) ? '#FFFFFF' : '#52635A')
                  .backgroundColor(this.expiryMonth === AppDate.offsetMonth(delta) ? '#287451' : '#F1F5F1')
                  .padding({ left: 13, right: 13, top: 8, bottom: 8 }).borderRadius(18)
                  .onClick(() => this.quickMonth(delta))
              }, (delta: number) => `${delta}`)
            }
          }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
          if (this.expiryMonth.length > 0 && AppDate.isValidMonth(this.expiryMonth)) {
            Text(`${AppDate.statusOf(this.expiryMonth)} · ${AppDate.statusDetail(this.expiryMonth)}`)
              .fontSize(12)
              .fontColor(AppDate.statusColor(AppDate.statusOf(this.expiryMonth)))
              .backgroundColor(AppDate.statusBackground(AppDate.statusOf(this.expiryMonth)))
              .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(10)
          }
          Column({ space: 6 }) {
            Text('数量').fontSize(13).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
            TextInput({ text: this.quantity, placeholder: '1' })
              .fontColor('#1D2B24').placeholderColor('#93A098')
              .type(InputType.Number)
              .onChange((v: string) => this.quantity = v)
              .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 12, right: 12 })
          }.width('100%')
          Row({ space: 10 }) {
            Column({ space: 6 }) {
              Text('每盒规格').fontSize(12).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
              TextInput({ text: this.unitSize, placeholder: '如 24' })
                .fontColor('#1D2B24').placeholderColor('#93A098')
                .type(InputType.Number)
                .onChange((v: string) => this.unitSize = v)
                .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 10, right: 10 })
            }.layoutWeight(1)
            Column({ space: 6 }) {
              Text('每次用量').fontSize(12).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
              TextInput({ text: this.doseSize, placeholder: '片/次' })
                .fontColor('#1D2B24').placeholderColor('#93A098')
                .type(InputType.Number)
                .onChange((v: string) => this.doseSize = v)
                .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 10, right: 10 })
            }.layoutWeight(1)
            Column({ space: 6 }) {
              Text('当前剩余').fontSize(12).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
              TextInput({ text: this.remaining, placeholder: '本盒' })
                .fontColor('#1D2B24').placeholderColor('#93A098')
                .type(InputType.Number)
                .onChange((v: string) => this.remaining = v)
                .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 10, right: 10 })
            }.layoutWeight(1)
          }.width('100%')
          Text('填写后可估算「快用完 / 到期前用不完」。打卡按每次用量扣减当前盒，本盒吃完自动开下一盒并让数量减一；估算仅供参考，请以实物为准。')
            .fontSize(11).fontColor('#93A098').width('100%').lineHeight(17)
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        Column({ space: 12 }) {
          this.section('成员归属')
          Scroll() {
            Row({ space: 8 }) {
              Text('通用药').fontSize(13).fontColor(this.memberName.length === 0 ? '#FFFFFF' : '#52635A')
                .backgroundColor(this.memberName.length === 0 ? '#287451' : '#F1F5F1')
                .padding({ left: 14, right: 14, top: 9, bottom: 9 }).borderRadius(18)
                .onClick(() => this.memberName = '')
              ForEach(this.members, (member: Member) => {
                Text(member.name).fontSize(13).fontColor(this.memberName === member.name ? '#FFFFFF' : '#52635A')
                  .backgroundColor(this.memberName === member.name ? '#287451' : '#F1F5F1')
                  .padding({ left: 14, right: 14, top: 9, bottom: 9 }).borderRadius(18)
                  .onClick(() => this.memberName = member.name)
              }, (member: Member) => `${member.id}`)
            }
          }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
          Text('保存时会记下当前的成员称呼，之后再修改成员标签也不会改变这条记录。')
            .fontSize(11).fontColor('#93A098').width('100%')
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        Column({ space: 12 }) {
          this.section('每日服用时段')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(DoseSlots.ALL, (slot: string) => {
              Column({ space: 1 }) {
                Text(slot).fontSize(13).fontWeight(FontWeight.Medium)
                  .fontColor(this.doseSlots.indexOf(slot) >= 0 ? '#FFFFFF' : '#1D2B24')
                Text(DoseSlots.timeOf(slot)).fontSize(9)
                  .fontColor(this.doseSlots.indexOf(slot) >= 0 ? '#F0FFFFFF' : '#6B7A71')
              }.margin({ right: 8, bottom: 8 })
               .padding({ left: 12, right: 12, top: 7, bottom: 7 }).borderRadius(16)
               .backgroundColor(this.doseSlots.indexOf(slot) >= 0 ? '#287451' : '#F1F5F1')
               .onClick(() => this.toggleSlot(slot))
            }, (slot: string) => slot)
          }.width('100%')
          Row({ space: 8 }) {
            Text('＋ 滚轮选自定义时间')
              .fontSize(13).fontColor('#287451').fontWeight(FontWeight.Medium)
              .backgroundColor('#EAF4ED').padding({ left: 16, right: 16, top: 10, bottom: 10 }).borderRadius(12)
              .onClick(() => this.pickCustomTime())
          }.width('100%')
          if (this.customSlots().length > 0) {
            Row({ space: 8 }) {
              ForEach(this.customSlots(), (slot: string) => {
                Row({ space: 6 }) {
                  Text(slot).fontSize(12).fontColor('#FFFFFF')
                  Text('×').fontSize(13).fontColor('#FFFFFF').fontWeight(FontWeight.Bold)
                    .onClick(() => this.toggleSlot(slot))
                }.padding({ left: 12, right: 10, top: 6, bottom: 6 }).borderRadius(14)
                 .backgroundColor('#3E9C68')
              }, (slot: string) => slot)
            }.width('100%')
          }
          if (this.doseSlots.length === 0) {
            Text('不选则不产生用药提醒，仅作为台账记录。预设不够用时，可用下方滚轮添加任意时间。')
              .fontSize(11).fontColor('#93A098').width('100%')
          } else {
            Text(`已选 ${this.doseSlots.length} 个时段，到点手机会通知提醒，打开应用可打卡记录。`)
              .fontSize(11).fontColor('#287451').width('100%')
            Text(DoseSlots.summary(this.doseSlots)).fontSize(11).fontColor('#718078').width('100%')
          }
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        Column({ space: 12 }) {
          this.section('图片与备注')
          Row({ space: 10 }) {
            if (this.imageUri.length > 0) {
              Image(this.imageUri).width(64).height(64).borderRadius(12).objectFit(ImageFit.Cover)
            }
            Column({ space: 4 }) {
              Text(this.imageUri.length > 0 ? '已选择药品图片' : '尚未选择图片').fontSize(13).fontColor('#52635A')
              Text('由系统选择器选取，应用不读取整个相册').fontSize(11).fontColor('#93A098')
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Button(this.imageUri.length > 0 ? '重选' : '选择图片').height(36).backgroundColor('#EAF4ED')
              .fontColor('#287451').fontSize(13).borderRadius(10).onClick(() => this.chooseImage())
          }.width('100%').padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .backgroundColor('#F6F8F6').borderRadius(12)
          Column({ space: 6 }) {
            Text('备注').fontSize(13).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
            TextInput({ text: this.notes, placeholder: '存放位置、开封日期等，可选' })
              .fontColor('#1D2B24').placeholderColor('#93A098')
              .onChange((v: string) => this.notes = v)
              .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 12, right: 12 })
          }.width('100%')
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        if (this.status.length > 0) {
          Text(this.status).fontSize(13).fontColor('#B44A43').width('100%').textAlign(TextAlign.Center)
        }

        Button(this.editingId > 0 ? '保存修改' : '添加到药箱')
          .width('100%').height(48).backgroundColor('#287451').borderRadius(14).fontSize(15)
          .fontWeight(FontWeight.Medium).onClick(() => this.save())
          .visibility(this.loading ? Visibility.None : Visibility.Visible)

        Text('本应用只管理登记信息，不提供用药、剂量或处置建议。')
          .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
      }.padding({ left: 20, right: 20, top: 22, bottom: 26 }).width('100%')
    }.scrollBar(BarState.Off).backgroundColor('#F1F5F1').height('100%').width('100%')
  }
}
