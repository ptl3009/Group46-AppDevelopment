import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { MedicineRepository, TodayMedItem } from '../data/MedicineRepository';
import { FormPushUtil } from '../common/FormPushUtil';
import { HomePanel } from '../view/HomePanel';
import { InventoryPanel } from '../view/InventoryPanel';
import { MemberPanel } from '../view/MemberPanel';
import { ReportPanel } from '../view/ReportPanel';
import { ReviewPanel } from '../view/ReviewPanel';

interface TabItem {
  key: string;
  title: string;
  icon: string;
}

const TABS: TabItem[] = [
  { key: 'home', title: '首页', icon: '⌂' },
  { key: 'inventory', title: '药品清单', icon: '▦' },
  { key: 'review', title: '效期盘点', icon: '◷' },
  { key: 'member', title: '成员管理', icon: '◍' },
  { key: 'report', title: '分析报告', icon: '◫' }
];

@Entry
@Component
struct Index {
  @State activeTab: number = 0;
  @State refreshTick: number = 0;
  private edgeReadyAt: number = 0;
  private dragStartX: number = 0;
  private edgeHintShown: boolean = false;
  private tabsController: TabsController = new TabsController();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  async aboutToAppear(): Promise<void> {
    try {
      await MedicineRepository.initialize(this.context);
      await MedicineRepository.generateReminders(this.context);
    } catch {
      promptAction.showToast({ message: '本地数据库初始化失败' });
    }
    this.refreshTick += 1;
    this.edgeReadyAt = new Date().getTime() + 700;
    this.openGuideIfNeeded();
    this.pushCardData();
  }

  private async pushCardData(): Promise<void> {
    try {
      const todayMeds: TodayMedItem[] = await MedicineRepository.getTodayMedications(this.context);
      if (todayMeds.length > 0) {
        const medNames: string[] = [];
        for (let i = 0; i < todayMeds.length; i += 1) {
          const timeStr: string = todayMeds[i].time.length > 0 ? `(${todayMeds[i].time})` : '';
          medNames.push(todayMeds[i].name + timeStr);
        }
        await FormPushUtil.pushMedication(this.context, JSON.stringify(medNames), '',
          `今日还有 ${todayMeds.length} 项待服`);
      } else {
        await FormPushUtil.pushMedication(this.context, '[]', '', '今日用药已完成');
      }
    } catch {
      // 卡片推送失败不影响主界面。
    }
  }

  private async openGuideIfNeeded(): Promise<void> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(this.context, 'app_state');
      const seen: boolean = await store.get('guide_seen', false) as boolean;
      if (!seen) {
        router.pushUrl({ url: 'pages/Guide', params: { fromStartup: true } });
      }
    } catch {
      // 偏好读取失败时不打扰主流程。
    }
  }

  onPageShow(): void {
    this.refreshTick += 1;
    this.pushCardData();
  }

  @Builder
  private tabBuilder(index: number) {
    Column({ space: 3 }) {
      Text(TABS[index].icon).fontSize(18).fontColor(this.activeTab === index ? '#287451' : '#9AA69F')
      Text(TABS[index].title).fontSize(11)
        .fontColor(this.activeTab === index ? '#287451' : '#7D8982')
        .fontWeight(this.activeTab === index ? FontWeight.Medium : FontWeight.Normal)
    }.width('100%').height(56).justifyContent(FlexAlign.Center)
  }

  build() {
    Tabs({ barPosition: BarPosition.End, index: this.activeTab, controller: this.tabsController }) {
      TabContent() {
        HomePanel({
          tick: this.refreshTick,
          onJump: (index: number) => {
            this.tabsController.changeIndex(index);
            this.activeTab = index;
          }
        })
      }.tabBar(this.tabBuilder(0))

      TabContent() {
        InventoryPanel({ tick: this.refreshTick })
      }.tabBar(this.tabBuilder(1))

      TabContent() {
        ReviewPanel({ tick: this.refreshTick })
      }.tabBar(this.tabBuilder(2))

      TabContent() {
        MemberPanel({ tick: this.refreshTick })
      }.tabBar(this.tabBuilder(3))

      TabContent() {
        ReportPanel({ tick: this.refreshTick })
      }.tabBar(this.tabBuilder(4))
    }.barMode(BarMode.Fixed)
     .scrollable(true)
     .animationDuration(220)
     .onChange((index: number) => {
      this.activeTab = index;
      this.refreshTick += 1;
    })
     .onTouch((event: TouchEvent) => {
       if (event.type === TouchType.Down) {
         this.dragStartX = event.touches[0].x;
         this.edgeHintShown = false;
         return;
       }
       if (event.type !== TouchType.Move || this.edgeHintShown) {
         return;
       }
       if (new Date().getTime() < this.edgeReadyAt) {
         return;
       }
       const shift: number = event.touches[0].x - this.dragStartX;
       const first: boolean = this.activeTab === 0;
       const last: boolean = this.activeTab === TABS.length - 1;
       if (first && shift > 70) {
         this.edgeHintShown = true;
         promptAction.showToast({ message: '已经是第一个页面啦', duration: 1200 });
       } else if (last && shift < -70) {
         this.edgeHintShown = true;
         promptAction.showToast({ message: '已经是最后一个页面啦', duration: 1200 });
       }
     })
     .backgroundColor('#F1F5F1')
     .height('100%')
     .width('100%')
  }
}
