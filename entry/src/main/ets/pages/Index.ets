import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { MedicineRepository } from '../data/MedicineRepository';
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
    this.openGuideIfNeeded();
  }

  private async openGuideIfNeeded(): Promise<void> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(this.context, 'app_state');
      const seen: boolean = await store.get('guide_seen', false) as boolean;
      if (!seen) {
        router.pushUrl({ url: 'pages/Guide' });
      }
    } catch {
      // 偏好读取失败时不打扰主流程。
    }
  }

  onPageShow(): void {
    this.refreshTick += 1;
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
     .scrollable(false)
     .animationDuration(160)
     .onChange((index: number) => {
      this.activeTab = index;
      this.refreshTick += 1;
    })
     .backgroundColor('#F1F5F1')
     .height('100%')
     .width('100%')
  }
}
