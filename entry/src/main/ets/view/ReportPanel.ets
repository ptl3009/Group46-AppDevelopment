import { common } from '@kit.AbilityKit';
import { MedicineRepository, MonthReport, ReportDay } from '../data/MedicineRepository';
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
  @State report: MonthReport = blankReport();
  @State loading: boolean = true;
  @State errorText: string = '';
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private weekdays: string[] = ['日', '一', '二', '三', '四', '五', '六'];

  aboutToAppear(): void {
    this.month = AppDate.currentMonth();
    this.load();
  }

  reload(): void {
    this.load();
  }

  private async load(): Promise<void> {
    try {
      this.report = await MedicineRepository.monthReport(this.context, this.month);
      this.errorText = '';
    } catch {
      this.errorText = '报告生成失败，请稍后重试';
    } finally {
      this.loading = false;
    }
  }

  private pickMonth(target: string): void {
    if (target === this.month) {
      return;
    }
    this.month = target;
    this.load();
  }

  private lastMonth(): string {
    return AppDate.offsetMonth(-1);
  }

  private monthNumber(value: string): string {
    return `${Number.parseInt(value.split('-')[1], 10)} 月`;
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
      return '#EEF2EF';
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
    return d.planned === 0 ? '#9AA69F' : '#FFFFFF';
  }

  @Builder
  private legendDot(color: string, label: string) {
    Row({ space: 4 }) {
      Text('●').fontSize(9).fontColor(color)
      Text(label).fontSize(10).fontColor('#718078')
    }.margin({ right: 12 })
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Column({ space: 4 }) {
          Text('分析报告').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#16251F')
          Text('台账与打卡的月度统计 · 数据全部来自本机').fontSize(12).fontColor('#718078')
        }.alignItems(HorizontalAlign.Start).width('100%')

        Row({ space: 8 }) {
          Text(this.monthNumber(AppDate.currentMonth()))
            .fontSize(13).fontColor(this.month === AppDate.currentMonth() ? '#FFFFFF' : '#52635A')
            .backgroundColor(this.month === AppDate.currentMonth() ? '#287451' : '#F1F5F1')
            .padding({ left: 16, right: 16, top: 8, bottom: 8 }).borderRadius(18)
            .onClick(() => this.pickMonth(AppDate.currentMonth()))
          Text(this.monthNumber(this.lastMonth()))
            .fontSize(13).fontColor(this.month === this.lastMonth() ? '#FFFFFF' : '#52635A')
            .backgroundColor(this.month === this.lastMonth() ? '#287451' : '#F1F5F1')
            .padding({ left: 16, right: 16, top: 8, bottom: 8 }).borderRadius(18)
            .onClick(() => this.pickMonth(this.lastMonth()))
        }.width('100%')

        if (this.loading) {
          Text('正在生成报告…').fontSize(14).fontColor('#718078').width('100%')
            .textAlign(TextAlign.Center).padding({ top: 40, bottom: 40 })
        } else if (this.errorText.length > 0) {
          Text(this.errorText).fontSize(14).fontColor('#B44A43').width('100%')
            .textAlign(TextAlign.Center).padding({ top: 40, bottom: 40 })
        } else {
          Column({ space: 10 }) {
            Row({ space: 6 }) {
              StatCell({ value: `${this.report.registered}`, label: '当期登记', color: '#1D2B24' })
              Divider().vertical(true).height(34).color('#E6ECE8')
              StatCell({ value: `${this.report.expiring}`, label: '当期到期', color: '#A5670B' })
              Divider().vertical(true).height(34).color('#E6ECE8')
              StatCell({ value: `${this.report.takenTotal}`, label: '打卡次数', color: '#16A34A' })
              Divider().vertical(true).height(34).color('#E6ECE8')
              StatCell({ value: `${this.report.activeDays}`, label: '有打卡天数', color: '#287451' })
            }.width('100%')
            Row({ space: 6 }) {
              StatCell({ value: `${this.report.fullDays}`, label: '全勤天数', color: '#1D2B24' })
              Divider().vertical(true).height(34).color('#E6ECE8')
              StatCell({ value: `${this.report.missedDays}`, label: '有漏卡天数', color: '#EA580C' })
              Divider().vertical(true).height(34).color('#E6ECE8')
              StatCell({ value: `${this.report.days.length}`, label: '本月天数', color: '#718078' })
              Divider().vertical(true).height(34).color('#E6ECE8')
              StatCell({ value: this.monthNumber(this.report.month), label: '查看月份', color: '#718078' })
            }.width('100%')
            Text('口径说明：登记与到期按台账记录统计，打卡仅记录当日服药时段是否勾选过。')
              .fontSize(10).fontColor('#93A098').width('100%')
          }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

          Column({ space: 12 }) {
            Text('打卡日历').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24').width('100%')

            Row({ space: 12 }) {
              this.legendDot('#16A34A', '全部记录')
              this.legendDot('#F59E0B', '部分记录')
              this.legendDot('#B44A43', '有记录未完成')
              this.legendDot('#EEF2EF', '无计划')
            }.width('100%')

            Row({ space: 6 }) {
              ForEach(this.weekdays, (label: string) => {
                Text(label).fontSize(11).fontColor('#93A098').layoutWeight(1).textAlign(TextAlign.Center)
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
          }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

          ShareBlock({ title: '成员持有分布', shares: this.report.memberShares })
          ShareBlock({ title: '分类持有分布', shares: this.report.categoryShares })

          Column({ space: 6 }) {
            Text('报告只呈现登记与打卡事实，不构成用药、剂量或健康评价。')
              .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
            Text('数据保存在本机应用私有数据库')
              .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
          }.width('100%').padding({ bottom: 6 })
        }
      }.padding({ left: 18, right: 18, top: 20, bottom: 24 }).width('100%')
    }.scrollBar(BarState.Off).backgroundColor('#F1F5F1').height('100%').width('100%')
  }
}
