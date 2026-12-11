import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { Medicine, MedicineQuery, MedicineRepository } from '../data/MedicineRepository';
import { AppDate, ExpiryFilter, MedicineRouteParams, MemberFilter, ReviewFilter } from '../common/AppUtils';
import { MedicineCard } from './MedicineCard';
import { ChipRow } from './ChipRow';

@Component
struct TaskGroup {
  @Prop title: string = '';
  @Prop color: string = '#EA580C';
  @Prop hint: string = '';
  @Prop list: Medicine[] = [];
  @Prop stamp: number = 0;
  onOpen: (id: number) => void = (id: number) => {};
  onMark: (list: Medicine[], title: string) => void = (list: Medicine[], title: string) => {};

  build() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Text('●').fontSize(9).fontColor(this.color)
        Text(this.title).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
        Text(`${this.list.length} 项`).fontSize(12).fontColor(this.color).fontWeight(FontWeight.Medium)
        Blank()
        Text('整组标记已检查').fontSize(11).fontColor('#287451').backgroundColor('#EAF4ED')
          .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(10)
          .onClick(() => this.onMark(this.list, this.title))
      }.width('100%')

      Text(this.hint).fontSize(11).fontColor('#93A098').width('100%')

      ForEach(this.list, (item: Medicine) => {
        MedicineCard({
          item: item,
          showNotes: false,
          onOpen: (id: number) => this.onOpen(id)
        })
      }, (item: Medicine) => `task_${item.id}_${item.name}_${item.reviewStatus}` +
        `_${item.expiryMonth}_${item.quantity}_${item.remaining}_${item.imageUri}`)
    }.width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(18)
  }
}

@Component
export struct ReviewPanel {
  @Prop @Watch('reload') tick: number = 0;
  @State items: Medicine[] = [];
  @State groupExpired: Medicine[] = [];
  @State groupThisMonth: Medicine[] = [];
  @State groupLater: Medicine[] = [];
  @State total: number = 0;
  @State checked: number = 0;
  @State pendingCount: number = 0;
  @State review: string = ReviewFilter.PENDING;
  @State expiry: string = ExpiryFilter.ALL;
  @State member: string = MemberFilter.ALL;
  @State members: string[] = [];
  @State filterExpanded: boolean = false;
  @State banner: string = '';
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private reviewOptions: string[] = [ReviewFilter.PENDING, ReviewFilter.ALL, ReviewFilter.EXPIRED, ReviewFilter.CHECKED];
  private expiryOptions: string[] = [ExpiryFilter.ALL, ExpiryFilter.EXPIRED, ExpiryFilter.THIS_MONTH];

  aboutToAppear(): void {
    this.reload();
  }

  reload(): void {
    this.load();
  }

  private taskMode(): boolean {
    return this.review === ReviewFilter.PENDING;
  }

  private progressPercent(): number {
    return this.total === 0 ? 100 : Math.round(this.checked * 100 / this.total);
  }

  private matchScope(item: Medicine, current: string): boolean {
    if (this.expiry === ExpiryFilter.EXPIRED && item.expiryMonth >= current) {
      return false;
    }
    if (this.expiry === ExpiryFilter.THIS_MONTH && item.expiryMonth !== current) {
      return false;
    }
    if (this.member === MemberFilter.COMMON && item.memberName.length > 0) {
      return false;
    }
    if (this.member !== MemberFilter.ALL && this.member !== MemberFilter.COMMON
      && item.memberName !== this.member) {
      return false;
    }
    return true;
  }

  private async load(): Promise<void> {
    try {
      const all: Medicine[] = await MedicineRepository.list(this.context, new MedicineQuery());
      const current: string = AppDate.currentMonth();
      const pending: Medicine[] = [];
      for (let i = 0; i < all.length; i += 1) {
        if (all[i].reviewStatus === ReviewFilter.PENDING) {
          pending.push(all[i]);
        }
      }
      this.total = all.length;
      this.checked = all.length - pending.length;
      const scoped: Medicine[] = pending.filter((item: Medicine) => this.matchScope(item, current));
      this.groupExpired = scoped.filter((item: Medicine) => item.expiryMonth < current);
      this.groupThisMonth = scoped.filter((item: Medicine) => item.expiryMonth === current);
      this.groupLater = scoped.filter((item: Medicine) => item.expiryMonth > current);
      this.pendingCount = scoped.length;
      if (!this.taskMode()) {
        const query: MedicineQuery = new MedicineQuery();
        query.review = this.review;
        query.expiry = this.expiry;
        query.member = this.member;
        this.items = await MedicineRepository.list(this.context, query);
      }
      const memberList = await MedicineRepository.listMembers(this.context);
      const names: string[] = [MemberFilter.ALL, MemberFilter.COMMON];
      for (let i = 0; i < memberList.length; i += 1) {
        names.push(memberList[i].name);
      }
      this.members = names;
      this.banner = this.total === 0 ? '药箱还没有记录，先到药品清单登记'
        : `共 ${this.total} 项 · 已核查 ${this.checked} 项`;
    } catch {
      this.banner = '盘点数据读取失败，请重新打开应用';
    }
  }

  private openDetail(id: number): void {
    const params: MedicineRouteParams = new MedicineRouteParams();
    params.id = id;
    router.pushUrl({ url: 'pages/MedicineDetail', params: params });
  }

  private idsOf(list: Medicine[]): number[] {
    const ids: number[] = [];
    for (let i = 0; i < list.length; i += 1) {
      ids.push(list[i].id);
    }
    return ids;
  }

  private confirmMark(list: Medicine[], scope: string): void {
    if (list.length === 0) {
      promptAction.showToast({ message: '这一组没有待核查记录' });
      return;
    }
    AlertDialog.show({
      title: `标记${scope}的 ${list.length} 项已检查？`,
      message: '请先确认已逐盒核对实物。盘点状态只记录是否核查过，不判断药品能否继续使用。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '确认标记', fontColor: '#287451', action: () => {
          MedicineRepository.checkByIds(this.context, this.idsOf(list)).then((count: number) => {
            this.load();
            promptAction.showToast({ message: `已标记 ${count} 项为已检查` });
          }).catch(() => promptAction.showToast({ message: '操作失败，请重试' }));
        }
      }
    });
  }

  build() {
    Column({ space: 14 }) {
      Row({ space: 10 }) {
        Column({ space: 4 }) {
          Text('效期盘点').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#16251F')
          Text(this.banner).fontSize(12).fontColor('#718078')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Row({ space: 4 }) {
          Text('筛选').fontSize(13).fontColor(this.filterExpanded ? '#FFFFFF' : '#52635A')
          Text(this.filterExpanded ? '▲' : '▼').fontSize(9).fontColor(this.filterExpanded ? '#FFFFFF' : '#52635A')
        }.height(34).padding({ left: 13, right: 11 }).borderRadius(10)
         .backgroundColor(this.filterExpanded ? '#287451' : '#F1F5F1')
         .onClick(() => this.filterExpanded = !this.filterExpanded)
      }.width('100%')

      if (this.filterExpanded) {
        Column({ space: 12 }) {
          ChipRow({
            title: '盘点视图', options: this.reviewOptions, current: this.review,
            onPick: (value: string) => {
              this.review = value;
              this.load();
            }
          })
          ChipRow({
            title: '效期状态', options: this.expiryOptions, current: this.expiry,
            onPick: (value: string) => {
              this.expiry = value;
              this.load();
            }
          })
          ChipRow({
            title: '成员归属', options: this.members, current: this.member,
            onPick: (value: string) => {
              this.member = value;
              this.load();
            }
          })
          Text('任务台默认只显示待核查；切到其他视图可回看全部或已检查记录。')
            .fontSize(11).fontColor('#93A098').width('100%')
          Row({ space: 12 }) {
            Text('重置为待核查任务').fontSize(12).fontColor('#B44A43')
              .onClick(() => {
                this.review = ReviewFilter.PENDING;
                this.expiry = ExpiryFilter.ALL;
                this.member = MemberFilter.ALL;
                this.load();
              })
            Blank()
            Text('收起').fontSize(12).fontColor('#5C6B62')
              .onClick(() => this.filterExpanded = false)
          }.width('100%')
        }.padding(14).width('100%').backgroundColor('#FFFFFF').borderRadius(16)
      }

      Scroll() {
        Column({ space: 14 }) {
      if (this.taskMode()) {
        if (this.total === 0) {
          Column({ space: 10 }) {
            Text('✳').fontSize(28).fontColor('#8DB5A0')
            Text('药箱还是空的').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
            Text('先到药品清单登记，再回来做效期盘点').fontSize(12).fontColor('#9AA69F')
          }.width('100%').padding({ top: 34, bottom: 34 }).backgroundColor('#FFFFFF').borderRadius(18)
        } else {
        Column({ space: 12 }) {
          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text(`${this.pendingCount}`).fontSize(30).fontWeight(FontWeight.Bold)
                .fontColor(this.pendingCount > 0 ? '#EA580C' : '#16A34A')
              Text(this.pendingCount > 0 ? '项待核查' : '全部核查完毕').fontSize(11).fontColor('#718078')
            }.alignItems(HorizontalAlign.Start)
            Column({ space: 6 }) {
              Row() {
                Row().width(`${this.progressPercent()}%`).height(8).borderRadius(4).backgroundColor('#16A34A')
              }.width('100%').height(8).borderRadius(4).backgroundColor('#F1F5F1').clip(true)
              Text(`已核查 ${this.checked} / ${this.total} · ${this.progressPercent()}%`)
                .fontSize(11).fontColor('#718078')
            }.layoutWeight(1)
          }.width('100%')
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        if (this.pendingCount === 0) {
          Column({ space: 10 }) {
            Column() {
              Text('✓').fontSize(26).fontColor('#FFFFFF')
            }.width(56).height(56).borderRadius(28).backgroundColor('#16A34A')
             .justifyContent(FlexAlign.Center)
            Text('全部核查完毕').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
            Text(`共 ${this.total} 项均已标记${this.expiry !== ExpiryFilter.ALL || this.member !== MemberFilter.ALL ? '（按当前筛选条件）' : ''}，可展开筛选回看记录`)
              .fontSize(12).fontColor('#9AA69F').textAlign(TextAlign.Center)
          }.width('100%').padding({ top: 30, bottom: 30 }).backgroundColor('#FFFFFF').borderRadius(18)
        } else {
          if (this.groupExpired.length > 0) {
            TaskGroup({
              title: '已过期', color: '#B44A43', hint: '有效期已过，优先核对实物再决定处理方式',
              list: this.groupExpired, stamp: this.tick,
              onOpen: (id: number) => this.openDetail(id),
              onMark: (list: Medicine[], title: string) => this.confirmMark(list, title)
            })
          }
          if (this.groupThisMonth.length > 0) {
            TaskGroup({
              title: '本月到期', color: '#EA580C', hint: '本月内到期，建议先查这组',
              list: this.groupThisMonth, stamp: this.tick,
              onOpen: (id: number) => this.openDetail(id),
              onMark: (list: Medicine[], title: string) => this.confirmMark(list, title)
            })
          }
          if (this.groupLater.length > 0) {
            TaskGroup({
              title: '其他待核查', color: '#D68910', hint: '效期尚远，可顺带确认存放位置',
              list: this.groupLater, stamp: this.tick,
              onOpen: (id: number) => this.openDetail(id),
              onMark: (list: Medicine[], title: string) => this.confirmMark(list, title)
            })
          }
          Text('从上往下逐组核对，整组标记后自动消失。')
            .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
        }
        }
      } else {
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text(`当前结果 ${this.items.length} 项`).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
            Blank()
            Button('全部标记已检查').height(36).backgroundColor('#287451')
              .fontSize(13).borderRadius(10).onClick(() => this.confirmMark(this.items, '当前结果'))
          }.width('100%')

          if (this.items.length === 0) {
            Column({ space: 8 }) {
              Text('✓').fontSize(26).fontColor('#8DB5A0')
              Text('这个组合下没有记录').fontSize(14).fontColor('#718078')
              Text('换个条件，或切回待核查任务视图').fontSize(12).fontColor('#9AA69F')
            }.width('100%').padding({ top: 24, bottom: 24 })
          } else {
            Column({ space: 10 }) {
              ForEach(this.items, (item: Medicine) => {
                MedicineCard({
                  item: item,
                  showNotes: false,
                  onOpen: (id: number) => this.openDetail(id)
                })
              }, (item: Medicine) => `flat_${item.id}_${item.name}_${item.expiryMonth}` +
                `_${item.reviewStatus}_${item.quantity}_${item.remaining}_${item.imageUri}`)
            }.width('100%')
          }
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
      }
        }.width('100%')
      }.scrollBar(BarState.Off).layoutWeight(1).width('100%').align(Alignment.Top)
    }.padding({ left: 18, right: 18, top: 18, bottom: 14 }).width('100%').height('100%')
  }
}
