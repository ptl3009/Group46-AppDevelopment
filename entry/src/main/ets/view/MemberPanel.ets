import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { MemberStat, MedicineRepository } from '../data/MedicineRepository';
import { AppDate, MemberIcons } from '../common/AppUtils';
import { StatCell } from './Widgets';

@Component
export struct MemberPanel {
  @Prop @Watch('reload') tick: number = 0;
  @State stats: MemberStat[] = [];
  @State status: string = '正在读取成员标签…';
  @State inputName: string = '';
  @State inputNote: string = '';
  @State inputAvatar: string = '1';
  @State formOpen: boolean = false;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.reload();
  }

  reload(): void {
    this.load();
  }

  private async load(): Promise<void> {
    try {
      this.stats = await MedicineRepository.memberStats(this.context);
      let count: number = 0;
      for (let i = 0; i < this.stats.length; i += 1) {
        if (this.stats[i].id > 0) {
          count += 1;
        }
      }
      this.status = `${count} 个成员标签 · 通用药为未指定归属的药品`;
    } catch {
      this.status = '成员数据读取失败，请重新打开应用';
    }
  }

  private initial(name: string): string {
    return name.length > 0 ? name.substring(0, 1) : '药';
  }

  private colorFor(index: number): string {
    const palette: string[] = ['#287451', '#3F7CA6', '#A5670B', '#7A5AA8', '#B44A43', '#2F8F7C'];
    return palette[index % palette.length];
  }

  private addMember(): void {
    const name: string = this.inputName.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请填写成员称呼' });
      return;
    }
    if (name.length > 8) {
      promptAction.showToast({ message: '成员称呼请控制在 8 个字以内' });
      return;
    }
    MedicineRepository.addMember(this.context, name, this.inputNote, this.inputAvatar).then((ok: boolean) => {
      if (!ok) {
        promptAction.showToast({ message: '该成员标签已存在' });
        return;
      }
      this.inputName = '';
      this.inputNote = '';
      this.inputAvatar = '1';
      this.load();
      promptAction.showToast({ message: `已添加「${name}」` });
    }).catch(() => promptAction.showToast({ message: '添加失败，请重试' }));
  }

  private confirmRemove(stat: MemberStat): void {
    AlertDialog.show({
      title: `删除「${stat.name}」？`,
      message: '仅删除成员标签。已登记药品保留原归属名称，不会被删除或清空。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除标签', fontColor: '#B44A43', action: () => {
          MedicineRepository.removeMember(this.context, stat.id).then(() => {
            this.load();
            promptAction.showToast({ message: '标签已删除，药品归属保留' });
          }).catch(() => promptAction.showToast({ message: '删除失败，请重试' }));
        }
      }
    });
  }

  build() {
    Column({ space: 14 }) {
      Column({ space: 6 }) {
        Text('成员管理').fontSize(24).fontWeight(FontWeight.Bold).fontColor('#16251F')
        Text(this.status).fontSize(13).fontColor('#718078')
      }.alignItems(HorizontalAlign.Start).width('100%')

      Row({ space: 8 }) {
        Text('新增成员标签').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
        Blank()
        Text(this.formOpen ? '收起' : '展开').fontSize(12).fontColor('#287451')
          .backgroundColor('#EAF4ED').padding({ left: 12, right: 12, top: 6, bottom: 6 }).borderRadius(10)
      }.width('100%')
       .onClick(() => this.formOpen = !this.formOpen)

      if (this.formOpen) {
        Column({ space: 10 }) {
          TextInput({ text: this.inputName, placeholder: '称呼，例如：妈妈' })
            .fontColor('#1D2B24').placeholderColor('#93A098')
            .onChange((value: string) => this.inputName = value)
            .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 12, right: 12 })
          TextInput({ text: this.inputNote, placeholder: '备注，可选，例如：慢病用药' })
            .fontColor('#1D2B24').placeholderColor('#93A098')
            .onChange((value: string) => this.inputNote = value)
            .height(44).backgroundColor('#F6F8FA').borderRadius(12).padding({ left: 12, right: 12 })
          Text('选个头像').fontSize(13).fontColor('#64748B').fontWeight(FontWeight.Medium).width('100%')
          Row({ space: 12 }) {
            ForEach(MemberIcons.LIST, (icon: Resource, i: number) => {
              Column() {
                Image(icon).width(40).height(40).borderRadius(20).objectFit(ImageFit.Cover).syncLoad(true)
              }.width(52).height(52).borderRadius(26).justifyContent(FlexAlign.Center)
               .backgroundColor('#F6F8FA')
               .borderWidth(this.inputAvatar === (i + 1) + '' ? 2 : 0)
               .borderColor('#287451')
               .onClick(() => this.inputAvatar = `${i + 1}`)
            }, (icon: Resource, i: number) => 'pick_' + i + '_' + this.inputAvatar)
          }.width('100%')
          Button('添加成员').width('100%').height(44).backgroundColor('#287451').borderRadius(12)
            .fontSize(14).fontWeight(FontWeight.Medium).onClick(() => this.addMember())
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
      }

      List({ space: 10 }) {
        ForEach(this.stats, (stat: MemberStat, index: number) => {
          ListItem() {
            Column({ space: 12 }) {
              Row({ space: 12 }) {
                if (stat.id > 0) {
                  Image(MemberIcons.of(stat.avatar)).width(40).height(40).borderRadius(20)
                    .objectFit(ImageFit.Cover).backgroundColor('#EEF4F0').syncLoad(true)
                } else {
                  Column() {
                    Text(this.initial(stat.name)).fontSize(17).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                  }.width(40).height(40).borderRadius(20).backgroundColor(this.colorFor(index))
                    .justifyContent(FlexAlign.Center)
                }

                Column({ space: 3 }) {
                  Text(stat.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(stat.note.length > 0 ? stat.note : (stat.id > 0 ? '家庭成员' : '全家共用的常备药品'))
                    .fontSize(12).fontColor('#718078').maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)

                if (stat.id > 0) {
                  Text('删除').fontSize(12).fontColor('#B44A43').backgroundColor('#FBE9E7')
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(10)
                    .onClick(() => this.confirmRemove(stat))
                }
              }.width('100%')

              Row() {
                StatCell({ value: `${stat.total}`, label: '归属药品', color: '#1D2B24', big: false })
                StatCell({ value: `${stat.expired}`, label: '已过期', color: '#B44A43', big: false })
                StatCell({ value: `${stat.pending}`, label: '待核查', color: '#EA580C', big: false })
                StatCell({ value: AppDate.currentMonth(), label: '当前月份', color: '#718078', big: false })
              }.width('100%').padding({ left: 12, right: 12, top: 12, bottom: 12 })
                .backgroundColor('#F6F9F7').borderRadius(12)
            }.width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(16)
          }
        }, (stat: MemberStat) => `${stat.id}_${stat.name}_${stat.note}_${stat.avatar}_${stat.total}` +
          `_${stat.expired}_${stat.pending}`)
      }.width('100%').layoutWeight(1).scrollBar(BarState.Off)

      Text('成员归属以登记时的名称快照保存，调整标签不影响历史记录。')
        .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
    }.padding({ left: 18, right: 18, top: 18, bottom: 14 }).width('100%')
  }
}
