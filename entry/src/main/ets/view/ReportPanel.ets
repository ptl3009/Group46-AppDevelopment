import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MedicineRepository, MonthReport, ReportDay, StockWatch } from '../data/MedicineRepository';
import { AppDate } from '../common/AppUtils';
import { ShareBlock, StatCell } from './Widgets';

function blankReport(): MonthReport {
  const empty: MonthReport = { month: AppDate.currentMonth(), registered: 0, expiring: 0, takenTotal: 0,
    activeDays: 0, fullDays: 0, missedDays: 0, days: [], memberShares: [], categoryShares: [] };
  return empty;
}

@Component
export struct ReportPanel {
  @Prop @Watch('reload') tick: number = 0;
  @State month: string = '';
  @State months: string[] = [];
  @State report: MonthReport = blankReport();
  @State stockWatch: StockWatch = { low: [], slowUse: [] };
  @State loading: boolean = true;
  @State errorText: string = '';
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private weekdays: string[] = ['日', '一', '二', '三', '四', '五', '六'];

  aboutToAppear(): void {
    this.month = AppDate.currentMonth();
    this.load(false);
  }

  // 切页/数据变化时刷新，但保留用户正在回看的历史月份。
  reload(): void {
    this.load(true);
  }

  private async load(keepMonth: boolean): Promise<void> {
    try {
      const current: string = AppDate.currentMonth();
      if (!keepMonth || this.month.length === 0 || this.month > current) {
        this.month = current;
      }
      this.months = await MedicineRepository.availableMonths(this.context);
      this.report = await MedicineRepository.monthReport(this.context, this.month);
      if (this.month === AppDate.currentMonth()) {
        this.stockWatch = await MedicineRepository.stockWatch(this.context);
      } else {
        this.stockWatch = { low: [], slowUse: [] };
      }
      this.errorText = '';
    } catch {
      this.errorText = '报告生成失败，请稍后重试';
    } finally {
      this.loading = false;
    }
  }

  private viewableMonths(): string[] {
    const current: string = AppDate.currentMonth();
    const list: string[] = [];
    list.push(current);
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

  // step=1 表示翻向更早的月份，step=-1 表示翻向更新的月份。
  private shift(step: number): void {
    const list: string[] = this.viewableMonths();
    const target: number = this.monthIndex() + step;
    if (target < 0 || target >= list.length) {
      return;
    }
    this.month = list[target];
    this.loadMonth();
  }

  private async loadMonth(): Promise<void> {
    this.loading = true;
    try {
      this.report = await MedicineRepository.monthReport(this.context, this.month);
      if (this.month === AppDate.currentMonth()) {
        this.stockWatch = await MedicineRepository.stockWatch(this.context);
      } else {
        this.stockWatch = { low: [], slowUse: [] };
      }
      this.errorText = '';
    } catch {
      this.errorText = '报告生成失败，请稍后重试';
    } finally {
      this.loading = false;
    }
  }

  private monthLabel(value: string): string {
    const parts: string[] = value.split('-');
    return `${parts[0]} 年 ${Number.parseInt(parts[1], 10)} 月`;
  }

  private plannedTotal(): number {
    let sum: number = 0;
    for (let i = 0; i < this.report.days.length; i += 1) {
      sum += this.report.days[i].planned;
    }
    return sum;
  }

  private hasPlan(): boolean {
    return this.plannedTotal() > 0;
  }

  private rate(): number {
    const planned: number = this.plannedTotal();
    if (planned === 0) {
      return 0;
    }
    return Math.min(100, Math.round(this.report.takenTotal * 100 / planned));
  }

  private bestStreak(): number {
    let best: number = 0;
    let cur: number = 0;
    for (let i = 0; i < this.report.days.length; i += 1) {
      const d: ReportDay = this.report.days[i];
      if (d.planned === 0) {
        continue;
      }
      if (d.taken >= d.planned) {
        cur += 1;
        if (cur > best) {
          best = cur;
        }
      } else {
        cur = 0;
      }
    }
    return best;
  }

  private bestDay(): ReportDay {
    let best: ReportDay = { day: 0, planned: 0, taken: 0 };
    for (let i = 0; i < this.report.days.length; i += 1) {
      const d: ReportDay = this.report.days[i];
      if (d.taken > best.taken) {
        best = d;
      }
    }
    return best;
  }

  private missedGap(): number {
    let count: number = 0;
    for (let i = 0; i < this.report.days.length; i += 1) {
      const d: ReportDay = this.report.days[i];
      if (d.planned > 0 && d.taken === 0) {
        count += 1;
      }
    }
    return count;
  }

  private hasActivity(): boolean {
    return this.report.takenTotal > 0 || this.report.registered > 0 || this.report.expiring > 0;
  }

  private isCurrentMonth(): boolean {
    return this.report.month === AppDate.currentMonth();
  }

  private sw(): string {
    if (this.report.month === AppDate.currentMonth()) {
      return '本月';
    }
    return `${Number.parseInt(this.report.month.split('-')[1], 10)} 月`;
  }

  private insights(): string[] {
    const s: string = this.sw();
    const cur: boolean = this.isCurrentMonth();
    const list: string[] = [];
    if (this.hasPlan()) {
      const r: number = this.rate();
      if (r >= 90) {
        list.push(`🎉 ${s}打卡完成率 ${r}%，几乎满分，药箱被你照顾得明明白白！`);
      } else if (r >= 70) {
        list.push(`💪 ${s}完成率 ${r}%，状态在线，稳住这个节奏！`);
      } else if (r >= 40) {
        list.push(`👍 ${s}完成率 ${r}%，已经上了轨道，${cur ? '再多坚持几天会更好' : '下个月继续加油'}。`);
      } else {
        list.push(`🌱 ${s}完成率 ${r}%，${cur ? '万事开头难，明天先把第一个时段的卡打上' : '这一页翻过去了，从这个月重新出发'}。`);
      }
      const best: ReportDay = this.bestDay();
      if (best.day > 0) {
        list.push(`🔥 ${best.day} 日是${s}最勤的一天，一口气打了 ${best.taken} 次卡。`);
      }
      const streak: number = this.bestStreak();
      if (streak >= 7) {
        list.push(`🏅 最长连续 ${streak} 天不断档，习惯已经成型，为你点赞！`);
      } else if (streak >= 3) {
        list.push(`✨ 最长连续 ${streak} 天全勤，坚持这件事本身就了不起。`);
      }
      const gap: number = this.missedGap();
      if (gap > 0 && cur) {
        list.push(`🌿 有 ${gap} 天到点没顾上打卡，漏了别慌，去首页「今日用药」补上就好。`);
      } else if (gap > 0) {
        list.push(`🌿 ${s}有 ${gap} 天没打上卡，新的月份从头再来就好。`);
      }
    } else if (this.report.takenTotal > 0) {
      list.push(`✨ ${s}一共打了 ${this.report.takenTotal} 次卡，已经迈出第一步了！`);
      if (cur) {
        list.push('📌 给常吃的药设置每日时段，这里就能帮你算完成率、记连续天数。');
      }
    }
    if (this.report.registered > 0) {
      list.push(`📦 药箱${s}新添 ${this.report.registered} 位成员，记得把有效期也补齐～`);
    }
    if (this.report.expiring > 0 && cur) {
      list.push(`⏰ 有 ${this.report.expiring} 种药本月到期，去「效期盘点」跟实物对个账，处理完就安心啦。`);
    } else if (this.report.expiring > 0) {
      list.push(`⏰ ${s}有 ${this.report.expiring} 种药到期，现在去「效期盘点」核对一下实物吧。`);
    }
    if (cur && (this.stockWatch.low.length > 0 || this.stockWatch.slowUse.length > 0)) {
      let line: string = '📦 库存观察：';
      if (this.stockWatch.low.length > 0) {
        line = `${line}${this.stockWatch.low.length} 种预计快用完`;
      }
      if (this.stockWatch.slowUse.length > 0) {
        line = this.stockWatch.low.length > 0 ? `${line}、${this.stockWatch.slowUse.length} 种到期前可能用不完`
          : `${line}${this.stockWatch.slowUse.length} 种到期前可能用不完`;
      }
      list.push(`${line}，建议核对实物，是否需要补充请咨询医生或药师。`);
    }
    if (list.length === 0) {
      list.push(cur ? '🌟 本月还是一张白纸，从首页「＋ 登记药品」记下第一盒开始吧。'
        : `🌟 ${s}没有留下记录。`);
    }
    return list;
  }

  private rows(): ReportDay[][] {
    const parts: string[] = this.report.month.split('-');
    const first = new Date(Number.parseInt(parts[0], 10), Number.parseInt(parts[1], 10) - 1, 1).getDay();
    const cells: ReportDay[] = [];
    for (let i = 0; i < first; i += 1) {
      const blank: ReportDay = { day: 0, planned: 0, taken: 0 };
      cells.push(blank);
    }
    for (let i = 0; i < this.report.days.length; i += 1) {
      cells.push(this.report.days[i]);
    }
    while (cells.length % 7 !== 0) {
      const tail: ReportDay = { day: 0, planned: 0, taken: 0 };
      cells.push(tail);
    }
    const grid: ReportDay[][] = [];
    for (let i = 0; i < cells.length; i += 7) {
      const row: ReportDay[] = cells.slice(i, i + 7);
      grid.push(row);
    }
    return grid;
  }

  private cellBackground(d: ReportDay): string {
    if (d.planned === 0) {
      return d.taken > 0 ? '#16A34A' : '#EEF2EF';
    }
    if (d.taken >= d.planned) {
      return '#16A34A';
    }
    if (d.taken > 0) {
      return '#F59E0B';
    }
    return '#B44A43';
  }

  private cellFont(d: ReportDay): string {
    return d.planned === 0 && d.taken === 0 ? '#9AA69F' : '#FFFFFF';
  }

  @Builder
  private legendDot(color: string, label: string) {
    Row({ space: 4 }) {
      Text('●').fontSize(9).fontColor(color)
      Text(label).fontSize(10).fontColor('#718078')
    }.margin({ right: 12 })
  }

  @Builder
  private insightLine(text: string) {
    Row({ space: 8 }) {
      Text(text).fontSize(13.5).fontColor('#3E4F46').lineHeight(23).layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Top)
  }

  @Builder
  private heroCard() {
    Column({ space: 14 }) {
      Row({ space: 18 }) {
        if (this.hasPlan()) {
          Stack({ alignContent: Alignment.Center }) {
            Progress({ value: this.rate(), total: 100, type: ProgressType.Ring })
              .width(92).height(92).color('#287451').backgroundColor('#E6ECE8')
              .style({ strokeWidth: 10 })
            Column({ space: 2 }) {
              Text(`${this.rate()}%`).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#16251F')
              Text('完成率').fontSize(10).fontColor('#718078')
            }.alignItems(HorizontalAlign.Center)
          }
        } else {
          Column() {
            Text('—').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#16251F')
            Text('暂无计划').fontSize(10).fontColor('#718078')
          }.width(92).height(92).borderRadius(46).backgroundColor('#F1F5F1')
           .justifyContent(FlexAlign.Center)
        }

        Column({ space: 8 }) {
          Text(this.monthLabel(this.report.month)).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
          if (this.hasPlan()) {
            Text(`计划 ${this.plannedTotal()} 次 · 完成 ${this.report.takenTotal} 次`)
              .fontSize(13).fontColor('#52635A')
          } else {
            Text(`${this.sw()}打卡 ${this.report.takenTotal} 次`).fontSize(13).fontColor('#52635A')
          }
          Text(this.isCurrentMonth() ? '实时统计 · 跟随手机时间' : '历史记录 · 数据已定格')
            .fontSize(11).fontColor(this.isCurrentMonth() ? '#287451' : '#8A9A90')
            .backgroundColor(this.isCurrentMonth() ? '#EAF4EE' : '#F1F5F1')
            .padding({ left: 10, right: 10, top: 4, bottom: 4 }).borderRadius(12)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.width('100%')

      Row({ space: 6 }) {
        StatCell({ value: `${this.report.fullDays}`, label: '全勤天数', color: '#16A34A', big: false })
        Divider().vertical(true).height(30).color('#E6ECE8')
        StatCell({ value: `${this.bestStreak()}`, label: '最长连续', color: '#287451', big: false })
        Divider().vertical(true).height(30).color('#E6ECE8')
        StatCell({ value: `${this.missedGap()}`, label: '整天漏卡', color: '#B44A43', big: false })
        Divider().vertical(true).height(30).color('#E6ECE8')
        StatCell({ value: `${this.report.activeDays}`, label: '有打卡天数', color: '#1D2B24', big: false })
      }.width('100%').padding({ top: 12, bottom: 12 })
       .backgroundColor('#F7FAF8').borderRadius(14)

      Text('登记、到期与分布均按该月在册药品统计（含之后删除的药）；打卡仅记录是否勾选，不构成用药评价。')
        .fontSize(10).fontColor('#93A098').width('100%').lineHeight(16)
    }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
  }

  @Builder
  private insightCard() {
    Column({ space: 10 }) {
      Text(`${this.sw()}小结`).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24').width('100%')
      ForEach(this.insights(), (line: string, i: number) => {
        this.insightLine(line)
      }, (line: string, i: number) => `in_${this.report.month}_${i}_${line}`)
    }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)
  }

  @Builder
  private calendarCard() {
    Stack() {
      Column({ space: 12 }) {
        Column({ space: 3 }) {
          Text('打卡日历').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#1D2B24')
          Text('每天服药时段的勾选情况，逐日汇总').fontSize(11).fontColor('#6B7A71')
        }.alignItems(HorizontalAlign.Start).width('100%')

        Row({ space: 12 }) {
          this.legendDot('#16A34A', '全部记录')
          this.legendDot('#F59E0B', '部分记录')
          this.legendDot('#B44A43', '有记录未完成')
          this.legendDot('#EEF2EF', '无计划')
        }.width('100%')

        Row({ space: 6 }) {
          ForEach(this.weekdays, (label: string) => {
            Text(label).fontSize(11).fontColor('#71807A').layoutWeight(1).textAlign(TextAlign.Center)
          }, (label: string) => label)
        }.width('100%')

        Column({ space: 6 }) {
          ForEach(this.rows(), (row: ReportDay[], ri: number) => {
            Row({ space: 6 }) {
              ForEach(row, (d: ReportDay) => {
                if (d.day === 0) {
                  Column().layoutWeight(1).aspectRatio(1)
                } else {
                  Column() {
                    Text(`${d.day}`).fontSize(12).fontColor(this.cellFont(d)).fontWeight(FontWeight.Medium)
                  }.layoutWeight(1).aspectRatio(1).borderRadius(10)
                   .backgroundColor(this.cellBackground(d)).justifyContent(FlexAlign.Center)
                }
              }, (d: ReportDay, ci: number) => `c${ci}_${d.day}_${d.planned}_${d.taken}`)
            }.width('100%')
          }, (row: ReportDay[], ri: number) => `row_${ri}_${this.report.month}_${row.length}`)
        }.width('100%')
      }.width('100%').padding(16).backgroundColor('#D8FFFFFF')
    }.width('100%')
     .backgroundImage($r('app.media.bg_5'), ImageRepeat.NoRepeat)
     .backgroundImageSize(ImageSize.Cover)
     .backgroundImagePosition(Alignment.Center)
     .borderRadius(18).clip(true)
     .shadow({ radius: 16, color: '#10163D2A', offsetY: 6 })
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
        Text(this.month === AppDate.currentMonth() ? '本月 · 实时统计' : '历史记录 · 只读回看')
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

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Text('分析报告').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#16251F')
            Text('台账与打卡的月度统计 · 数据全部来自本机').fontSize(12).fontColor('#718078')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)

          Column({ space: 2 }) {
            Text('药箱回放 ›').fontSize(12).fontColor('#287451').fontWeight(FontWeight.Medium)
            Text('按月还原在册').fontSize(10).fontColor('#8A9A90')
          }.alignItems(HorizontalAlign.End).padding({ left: 12, right: 12, top: 8, bottom: 8 })
           .backgroundColor('#FFFFFF').borderRadius(12)
           .onClick(() => router.pushUrl({ url: 'pages/LedgerPage' }))
        }.width('100%')

        if (this.viewableMonths().length > 1) {
          this.monthNav()
        }

        if (this.loading) {
          Text('正在生成报告…').fontSize(14).fontColor('#718078').width('100%')
            .textAlign(TextAlign.Center).padding({ top: 40, bottom: 40 })
        } else if (this.errorText.length > 0) {
          Text(this.errorText).fontSize(14).fontColor('#B44A43').width('100%')
            .textAlign(TextAlign.Center).padding({ top: 40, bottom: 40 })
        } else {
          if (!this.hasActivity()) {
            Column({ space: 8 }) {
              Text(`${this.sw()}还是一张白纸 📄`).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
              Text('登记第一盒药、打出第一个卡，这里就会开始为你记账，完成率、连续天数、小结一个都不少。')
                .fontSize(12).fontColor('#718078').textAlign(TextAlign.Center).lineHeight(19)
            }.width('100%').padding({ top: 30, bottom: 30, left: 20, right: 20 })
             .backgroundColor('#FFFFFF').borderRadius(18)
          } else {
            this.heroCard()
            this.insightCard()
          }

          this.calendarCard()

          if (this.report.memberShares.length > 0) {
            ShareBlock({ title: `${this.sw()}在册 · 成员分布`, shares: this.report.memberShares })
          }
          if (this.report.categoryShares.length > 0) {
            ShareBlock({ title: `${this.sw()}在册 · 分类分布`, shares: this.report.categoryShares })
          }

          Column({ space: 6 }) {
            Text('报告只呈现登记与打卡事实，不构成用药、剂量或健康评价。')
              .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
            Text('数据仅保存在本机')
              .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
          }.width('100%').padding({ bottom: 6 })
        }
      }.padding({ left: 18, right: 18, top: 20, bottom: 24 }).width('100%')
    }.scrollBar(BarState.Off).backgroundColor('#F1F5F1').height('100%').width('100%')
  }
}
