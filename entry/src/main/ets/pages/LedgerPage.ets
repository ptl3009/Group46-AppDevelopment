import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { LedgerItem, MonthLedger, MedicineRepository } from '../data/MedicineRepository';
import { AppDate, ReviewFilter } from '../common/AppUtils';

function blankLedger(): MonthLedger {
  const empty: MonthLedger = {
    month: AppDate.currentMonth(), onHand: 0, checked: 0, added: 0, removed: 0,
    expiring: 0, stagnant: 0, changes: [], onHandItems: []
  };
  return empty;
}

@Entry
@Component
struct LedgerPage {
  @State month: string = AppDate.currentMonth();
  @State months: string[] = [];
  @State ledger: MonthLedger = blankLedger();
  @State loading: boolean = true;
  @State errorText: string = '';
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.load(true);
  }

  private async load(keepMonth: boolean): Promise<void> {
    this.loading = true;
    try {
      const current: string = AppDate.currentMonth();
      if (!keepMonth || this.month.length === 0 || this.month > current) {
        this.month = current;
      }
      this.months = await MedicineRepository.availableMonths(this.context);
      this.ledger = await MedicineRepository.monthLedger(this.context, this.month);
      this.errorText = '';
    } catch {
      this.errorText = '回放数据读取失败，请稍后重试';
    } finally {
      this.loading = false;
    }
  }

  private viewableMonths(): string[] {
    const current: string = AppDate.currentMonth();
    const list: string[] = [current];
    for (let i = this.months.length - 1; i >= 0; i -= 1) {
      if (this.months[i] !== current) {
        list.push(this.months[i]);
      }
    }
    return list;
  }

  private monthIndex(): number {
    return this.viewableMonths().indexOf(this.month);
  }

  private canPrev(): boolean {
    return this.monthIndex() < this.viewableMonths().length - 1;
  }

  private canNext(): boolean {
    return this.monthIndex() > 0;
  }

  // step=1 翻向更早的月份，step=-1 翻向更新的月份。
  private shift(step: number): void {
    const list: string[] = this.viewableMonths();
    const target: number = this.monthIndex() + step;
    if (target < 0 || target >= list.length) {
      return;
    }
    this.month = list[target];
    this.load(true);
  }

  private monthLabel(value: string): string {
    const parts: string[] = value.split('-');
    return `${parts[0]} 年 ${Number.parseInt(parts[1], 10)} 月`;
  }

  private eventColor(tag: string): string {
    if (tag === '本月新增') {
      return '#287451';
    }
    if (tag === '本月清出') {
      return '#B44A43';
    }
    if (tag === '本月到期') {
      return '#A5670B';
    }
    return '#EA580C';
  }

  private eventBg(tag: string): string {
    if (tag === '本月新增') {
      return '#EAF4ED';
    }
    if (tag === '本月清出') {
      return '#FBE9E7';
    }
    if (tag === '本月到期') {
      return '#FBF1DE';
    }
    return '#FFEDD5';
  }

  private addedPercent(): number {
    const total: number = this.ledger.added + this.ledger.removed;
    if (total === 0) {
      return 0;
    }
    return Math.round(this.ledger.added * 100 / total);
  }

  private removedPercent(): number {
    const total: number = this.ledger.added + this.ledger.removed;
    if (total === 0) {
      return 0;
    }
    return 100 - this.addedPercent();
  }

  @Builder
  private eventTag(tag: string) {
    Text(tag).fontSize(10).fontColor(this.eventColor(tag))
      .backgroundColor(this.eventBg(tag))
      .padding({ left: 7, right: 7, top: 2, bottom: 2 }).borderRadius(6)
  }

  @Builder
  private monthNav() {
    Row() {
      Text('‹').fontSize(20).fontColor(this.canPrev() ? '#287451' : '#C6D0C9')
        .width(40).height(40).textAlign(TextAlign.Center).borderRadius(12)
        .backgroundColor('#FFFFFF')
        .onClick(() => {
          if (this.canPrev()) {
            this.shift(1);
          }
        })

      Column({ space: 2 }) {
        Text(this.monthLabel(this.month)).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#16251F')
        Text(this.month === AppDate.currentMonth() ? '本月 · 实时还原' : '历史月份 · 只读回放')
          .fontSize(11).fontColor(this.month === AppDate.currentMonth() ? '#287451' : '#8A9A90')
      }.layoutWeight(1).alignItems(HorizontalAlign.Center)

      Text('›').fontSize(20).fontColor(this.canNext() ? '#287451' : '#C6D0C9')
        .width(40).height(40).textAlign(TextAlign.Center).borderRadius(12)
        .backgroundColor('#FFFFFF')
        .onClick(() => {
          if (this.canNext()) {
            this.shift(-1);
          }
        })
    }.width('100%').padding({ top: 10, bottom: 10 })
     .backgroundColor('#F1F5F1').borderRadius(16)
  }

  @Builder
  private heroCard() {
    Column({ space: 14 }) {
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text(`${this.ledger.onHand}`).fontSize(34).fontWeight(FontWeight.Bold).fontColor('#16251F')
          Text(`${this.monthLabel(this.month)}末在册`).fontSize(12).fontColor('#52635A')
        }.alignItems(HorizontalAlign.Start)

        Blank()

        Column({ space: 4 }) {
          Text(`已核查 ${this.ledger.checked} / ${this.ledger.onHand}`)
            .fontSize(12).fontColor('#287451').fontWeight(FontWeight.Medium)
          Text(this.month === AppDate.currentMonth() ? '实时统计 · 跟随手机时间' : '数据已定格 · 按归档日还原')
            .fontSize(10).fontColor('#8A9A90')
        }.alignItems(HorizontalAlign.End)
      }.width('100%')

      Column({ space: 8 }) {
        Row() {
          Text('本月进出账').fontSize(12).fontWeight(FontWeight.Medium).fontColor('#52635A')
          Blank()
          Text(`新增 ${this.ledger.added} · 清出 ${this.ledger.removed}`)
            .fontSize(11).fontColor('#718078')
        }.width('100%')

        Stack({ alignContent: Alignment.Start }) {
          Row().width('100%').height(10).backgroundColor('#E6ECE8').borderRadius(5)
          if (this.ledger.added + this.ledger.removed > 0) {
            Row() {
              Row().width(`${this.addedPercent()}%`).height(10).backgroundColor('#287451')
              Row().width(`${this.removedPercent()}%`).height(10).backgroundColor('#B44A43')
            }.width('100%').height(10).borderRadius(5).clip(true)
          }
        }.width('100%')
      }.width('100%').padding({ top: 10, bottom: 10, left: 12, right: 12 })
       .backgroundColor('#F7FAF8').borderRadius(12)

      Row({ space: 6 }) {
        Column({ space: 3 }) {
          Text(`${this.ledger.expiring}`).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#A5670B')
          Text('本月到期').fontSize(10).fontColor('#8A9A90')
        }.layoutWeight(1).alignItems(HorizontalAlign.Center)
        Divider().vertical(true).height(30).color('#E6ECE8')
        Column({ space: 3 }) {
          Text(`${this.ledger.stagnant}`).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#EA580C')
          Text('近三月未打卡').fontSize(10).fontColor('#8A9A90')
        }.layoutWeight(1).alignItems(HorizontalAlign.Center)
        Divider().vertical(true).height(30).color('#E6ECE8')
        Column({ space: 3 }) {
          Text(`${this.ledger.changes.length}`).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1D2B24')
          Text('有变动药品').fontSize(10).fontColor('#8A9A90')
        }.layoutWeight(1).alignItems(HorizontalAlign.Center)
      }.width('100%')
    }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
  }

  @Builder
  private ledgerRow(item: LedgerItem, showEvents: boolean) {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text(item.name).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        Text(item.expiryMonth).fontSize(11).fontColor('#718078')
      }.width('100%')

      Row({ space: 6 }) {
        Text(`${item.memberName.length > 0 ? item.memberName : '通用药'} · ${item.category.length > 0 ? item.category : '未分类'} · ${item.quantity} 盒`)
          .fontSize(11).fontColor('#8A9A90').layoutWeight(1).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(item.reviewStatus === ReviewFilter.CHECKED ? '已检查' : '待核查')
          .fontSize(10).fontColor(item.reviewStatus === ReviewFilter.CHECKED ? '#16A34A' : '#EA580C')
      }.width('100%')

      if (showEvents && item.events.length > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(item.events, (tag: string) => {
            this.eventTag(tag)
          }, (tag: string) => tag)
        }.width('100%')
      }
    }.width('100%').padding({ top: 10, bottom: 10, left: 12, right: 12 })
     .backgroundColor('#F9FBF9').borderRadius(12)
  }

  @Builder
  private changesCard() {
    Column({ space: 10 }) {
      Column({ space: 3 }) {
        Text(`${this.sw()}变动`).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
        Text('新登记、清出、到期与连续三个月未打卡的记录').fontSize(11).fontColor('#718078')
      }.alignItems(HorizontalAlign.Start).width('100%')

      if (this.ledger.changes.length === 0) {
        Text(`${this.sw()}台账没有进出变动`).fontSize(12).fontColor('#9AA69F')
          .width('100%').textAlign(TextAlign.Center).padding({ top: 14, bottom: 14 })
      } else {
        ForEach(this.ledger.changes, (item: LedgerItem) => {
          this.ledgerRow(item, true)
        }, (item: LedgerItem) => `ch_${item.id}_${item.events.join('_')}_${item.quantity}_${item.reviewStatus}`)
      }
    }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
  }

  @Builder
  private onHandCard() {
    Column({ space: 10 }) {
      Row() {
        Text(`${this.sw()}末在册清单`).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
        Blank()
        Text(`${this.ledger.onHand} 种`).fontSize(12).fontColor('#718078')
      }.width('100%')
      Text('按效期由近到远排列，含后来被归档、但该月仍在册的药品').fontSize(11).fontColor('#718078')
        .width('100%')

      if (this.ledger.onHandItems.length === 0) {
        Column({ space: 6 }) {
          Text('✳').fontSize(22).fontColor('#8DB5A0')
          Text('这个月药箱里还没有记录').fontSize(13).fontColor('#718078')
          Text('试着翻到登记过药品的月份看看').fontSize(11).fontColor('#9AA69F')
        }.width('100%').padding({ top: 18, bottom: 18 })
      } else {
        ForEach(this.ledger.onHandItems, (item: LedgerItem) => {
          this.ledgerRow(item, false)
        }, (item: LedgerItem) => `oh_${item.id}_${item.expiryMonth}_${item.quantity}_${item.reviewStatus}`)
      }
    }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
  }

  private sw(): string {
    if (this.month === AppDate.currentMonth()) {
      return '本月';
    }
    return `${Number.parseInt(this.month.split('-')[1], 10)} 月`;
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        Text('‹').fontSize(22).fontColor('#287451').width(32).textAlign(TextAlign.Center)
          .onClick(() => router.back())
        Column({ space: 3 }) {
          Text('药箱月度回放').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#16251F')
          Text('按登记日与归档日还原 · 只陈述台账事实').fontSize(11).fontColor('#718078')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.width('100%').padding({ bottom: 12 })

      Scroll() {
        Column({ space: 14 }) {
          this.monthNav()

          if (this.loading) {
            Text('正在还原这个月的药箱…').fontSize(14).fontColor('#718078').width('100%')
              .textAlign(TextAlign.Center).padding({ top: 40, bottom: 40 })
          } else if (this.errorText.length > 0) {
            Text(this.errorText).fontSize(14).fontColor('#B44A43').width('100%')
              .textAlign(TextAlign.Center).padding({ top: 40, bottom: 40 })
          } else {
            this.heroCard()
            this.changesCard()
            this.onHandCard()

            Column({ space: 5 }) {
              Text('月末在册按登记月与归档日还原，已删除的药品仍会出现在它当时所在的月份。')
                .fontSize(10).fontColor('#93A098').width('100%').textAlign(TextAlign.Center).lineHeight(16)
              Text('「近三月未打卡」指该月及前两个月均无打卡记录，仅提示台账动态，不判断实物能否使用。')
                .fontSize(10).fontColor('#93A098').width('100%').textAlign(TextAlign.Center).lineHeight(16)
              Text('数据仅保存在本机 · 不提供诊断、处方、剂量或用药建议')
                .fontSize(10).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
            }.width('100%').padding({ bottom: 8 })
          }
        }.padding({ left: 18, right: 18, top: 8, bottom: 24 }).width('100%')
      }.scrollBar(BarState.Off).layoutWeight(1).width('100%')
    }.width('100%').height('100%')
     .padding({ left: 18, right: 18, top: 20 })
     .backgroundColor('#F1F5F1')
  }
}
