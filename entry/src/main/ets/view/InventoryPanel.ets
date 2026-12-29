import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { Medicine, MedicineQuery, MedicineRepository, MedicineStats, StockWatch } from '../data/MedicineRepository';
import { CategoryFilter, ExpiryFilter, MemberFilter, MedicineRouteParams } from '../common/AppUtils';
import { MedicineCard } from './MedicineCard';
import { ChipRow } from './ChipRow';
import { StatCell } from './Widgets';

@Component
export struct InventoryPanel {
  @Prop @Watch('reload') tick: number = 0;
  @State medicines: Medicine[] = [];
  @State stats: MedicineStats = { total: 0, expired: 0, thisMonth: 0, pendingReview: 0 };
  @State keyword: string = '';
  @State expiry: string = ExpiryFilter.ALL;
  @State member: string = MemberFilter.ALL;
  @State category: string = CategoryFilter.ALL;
  @State members: string[] = [];
  @State categories: string[] = [];
  @State status: string = '正在读取本地药箱…';
  @State loading: boolean = true;
  @State filterExpanded: boolean = false;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private expiryOptions: string[] = [ExpiryFilter.ALL, ExpiryFilter.THIS_MONTH, ExpiryFilter.EXPIRED, ExpiryFilter.VALID];

  private activeCount(): number {
    let count: number = 0;
    if (this.keyword.trim().length > 0) {
      count += 1;
    }
    if (this.expiry !== ExpiryFilter.ALL) {
      count += 1;
    }
    if (this.member !== MemberFilter.ALL) {
      count += 1;
    }
    if (this.category !== CategoryFilter.ALL) {
      count += 1;
    }
    return count;
  }

  private filterSummary(): string {
    const parts: string[] = [];
    if (this.expiry !== ExpiryFilter.ALL) {
      parts.push(`效期：${this.expiry}`);
    }
    if (this.member !== MemberFilter.ALL) {
      parts.push(`成员：${this.member}`);
    }
    if (this.category !== CategoryFilter.ALL) {
      parts.push(`分类：${this.category}`);
    }
    return parts.join(' · ');
  }

  private resetFilters(): void {
    this.keyword = '';
    this.expiry = ExpiryFilter.ALL;
    this.member = MemberFilter.ALL;
    this.category = CategoryFilter.ALL;
    this.load();
  }

  aboutToAppear(): void {
    this.reload();
  }

  private stockLow: string[] = [];
  private stockSlow: string[] = [];

  private stockTagOf(item: Medicine): string {
    const key: string = `${item.id}`;
    if (this.stockSlow.indexOf(key) >= 0) {
      return '到期前难用完';
    }
    return this.stockLow.indexOf(key) >= 0 ? '快用完' : '';
  }

  reload(): void {
    this.load();
  }

  private async load(): Promise<void> {
    try {
      const query: MedicineQuery = new MedicineQuery();
      query.keyword = this.keyword;
      query.expiry = this.expiry;
      query.member = this.member;
      query.category = this.category;
      this.medicines = await MedicineRepository.list(this.context, query);
      const watch: StockWatch = await MedicineRepository.stockWatch(this.context);
      this.stockLow = watch.low;
      this.stockSlow = watch.slowUse;
      this.stats = await MedicineRepository.stats(this.context);
      const memberList = await MedicineRepository.listMembers(this.context);
      const names: string[] = [MemberFilter.ALL, MemberFilter.COMMON];
      for (let i = 0; i < memberList.length; i += 1) {
        names.push(memberList[i].name);
      }
      this.members = names;
      const cats: string[] = [CategoryFilter.ALL, CategoryFilter.NONE];
      const raw: string[] = await MedicineRepository.categories(this.context);
      for (let i = 0; i < raw.length; i += 1) {
        if (raw[i].length > 0 && cats.indexOf(raw[i]) < 0) {
          cats.push(raw[i]);
        }
      }
      this.categories = cats;
      this.status = `共 ${this.stats.total} 种药品 · 按效期由近到远`;
    } catch {
      this.status = '本地药品库暂不可用，请重新打开应用';
    } finally {
      this.loading = false;
    }
  }

  private openAdd(): void {
    const params: MedicineRouteParams = new MedicineRouteParams();
    params.id = 0;
    router.pushUrl({ url: 'pages/EditMedicine', params: params });
  }

  private openDetail(id: number): void {
    const params: MedicineRouteParams = new MedicineRouteParams();
    params.id = id;
    router.pushUrl({ url: 'pages/MedicineDetail', params: params });
  }

  build() {
    Column({ space: 14 }) {
      Row({ space: 10 }) {
        Column({ space: 8 }) {
          Text('超能药管家').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#16251F')
          Text('把每一盒药，都放进清单里').fontSize(13).fontColor('#718078')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Button('＋ 登记').height(38).backgroundColor('#287451').fontSize(14).borderRadius(12)
          .onClick(() => this.openAdd())
      }.width('100%')

      Row({ space: 6 }) {
        StatCell({ value: `${this.stats.total}`, label: '药品总数', color: '#1D2B24' })
        Divider().vertical(true).height(34).color('#E6ECE8')
        StatCell({ value: `${this.stats.expired}`, label: '已过期', color: '#B44A43' })
        Divider().vertical(true).height(34).color('#E6ECE8')
        StatCell({ value: `${this.stats.thisMonth}`, label: '本月到期', color: '#A5670B' })
        Divider().vertical(true).height(34).color('#E6ECE8')
        StatCell({ value: `${this.stats.pendingReview}`, label: '待核查', color: '#EA580C' })
      }.width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(18)

      Column({ space: this.filterExpanded ? 12 : 0 }) {
        Row({ space: 10 }) {
          TextInput({ text: this.keyword, placeholder: '搜索药品名称' })
            .fontColor('#1D2B24').placeholderColor('#93A098')
            .onChange((value: string) => {
              this.keyword = value;
              this.load();
            })
            .height(40).fontSize(13).backgroundColor('#F6F8FA').borderRadius(12)
            .padding({ left: 12, right: 12 }).layoutWeight(1)
          Row({ space: 4 }) {
            Text('筛选').fontSize(13).fontColor(this.filterExpanded || this.activeCount() > 0 ? '#FFFFFF' : '#52635A')
            if (this.activeCount() > 0) {
              Text(`${this.activeCount()}`).fontSize(10)
                .fontColor(this.filterExpanded ? '#287451' : '#FFFFFF')
                .backgroundColor(this.filterExpanded ? '#FFFFFF' : '#EA580C')
                .width(16).height(16).borderRadius(8).textAlign(TextAlign.Center)
            }
            Text(this.filterExpanded ? '▲' : '▼').fontSize(9)
              .fontColor(this.filterExpanded || this.activeCount() > 0 ? '#FFFFFF' : '#52635A')
          }.height(40).padding({ left: 14, right: 12 }).borderRadius(12)
           .backgroundColor(this.filterExpanded ? '#287451' : (this.activeCount() > 0 ? '#287451' : '#F1F5F1'))
           .onClick(() => this.filterExpanded = !this.filterExpanded)
        }.width('100%')

        if (this.filterExpanded) {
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
          ChipRow({
            title: '药品分类', options: this.categories, current: this.category,
            onPick: (value: string) => {
              this.category = value;
              this.load();
            }
          })
          Row({ space: 12 }) {
            Text('重置全部筛选').fontSize(12).fontColor('#B44A43')
              .onClick(() => this.resetFilters())
            Blank()
            Text('收起').fontSize(12).fontColor('#5C6B62')
              .onClick(() => this.filterExpanded = false)
          }.width('100%')
        } else if (this.activeCount() > 0) {
          Text(this.filterSummary()).fontSize(11).fontColor('#52635A').width('100%')
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .padding({ top: 8 })
        }
      }.padding(14).width('100%').backgroundColor('#FFFFFF').borderRadius(16)

      if (this.medicines.length === 0) {
        Column({ space: 8 }) {
          Text(this.loading ? '…' : '✳').fontSize(28).fontColor('#8DB5A0')
          Text(this.loading ? '正在加载' : '没有符合条件的药品').fontSize(14).fontColor('#718078')
          Text(this.loading ? '请稍候' : '换个筛选条件，或登记第一条记录').fontSize(12).fontColor('#9AA69F')
        }.width('100%').padding({ top: 30, bottom: 30 }).backgroundColor('#FFFFFF').borderRadius(18)
      } else {
        List({ space: 10 }) {
          ForEach(this.medicines, (item: Medicine) => {
            ListItem() {
              MedicineCard({
                item: item,
                showNotes: false,
                stockTag: this.stockTagOf(item),
                onOpen: (id: number) => this.openDetail(id)
              })
            }
          }, (item: Medicine) => `${item.id}_${item.name}_${item.category}_${item.expiryMonth}` +
            `_${item.quantity}_${item.remaining}_${item.reviewStatus}_${item.memberName}_${item.imageUri}`)
        }.width('100%').layoutWeight(1).scrollBar(BarState.Off)
      }

      Text(this.status).fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
      Text('数据仅保存在本机 · 本应用不提供诊断、处方或用药建议').fontSize(11).fontColor('#93A098')
        .width('100%').textAlign(TextAlign.Center)
    }.padding({ left: 18, right: 18, top: 18, bottom: 14 }).width('100%')
  }
}
