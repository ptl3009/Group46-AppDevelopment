import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { DosePlan, HomeSummary, Medicine, MedicineQuery, MedicineRepository } from '../data/MedicineRepository';
import { ReminderService } from '../data/ReminderService';
import { AppDate, DoseSlots, ExpiryFilter, GuideRouteParams, MedicineRouteParams, ReviewFilter } from '../common/AppUtils';
import { FormPushUtil } from '../common/FormPushUtil';

@Component
export struct HomePanel {
  @Prop @Watch('reload') tick: number = 0;
  onJump: (index: number) => void = (index: number) => {};
  @State summary: HomeSummary = { total: 0, expired: 0, thisMonth: 0, pendingReview: 0,
    todayPlan: 0, todayTaken: 0, unread: 0, memberCount: 0 };
  @State plans: DosePlan[] = [];
  @State expiredItems: Medicine[] = [];
  @State day: string = '';
  @State hint: string = '';
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.reload();
  }

  reload(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.day = AppDate.currentDay();
    try {
      this.plans = await MedicineRepository.dayPlan(this.context, this.day);
      const expiredQuery: MedicineQuery = new MedicineQuery();
      expiredQuery.expiry = ExpiryFilter.EXPIRED;
      this.expiredItems = await MedicineRepository.list(this.context, expiredQuery);
      this.summary = await MedicineRepository.homeSummary(this.context);
      this.hint = `已记录 ${this.summary.todayTaken} / ${this.summary.todayPlan}`;
    } catch {
      this.hint = '数据读取失败，请重新打开应用';
    }
  }

  private sortedPlans(): DosePlan[] {
    // 与桌面卡片共用同一排序入口，保证首页与卡片顺序始终一致。
    return MedicineRepository.sortPlansByTime(this.plans);
  }

  private openMessages(): void {
    router.pushUrl({ url: 'pages/Messages' });
  }

  private openGuide(): void {
    const params: GuideRouteParams = new GuideRouteParams();
    params.fromHome = true;
    router.pushUrl({ url: 'pages/Guide', params: params });
  }

  private openRegister(): void {
    const params: MedicineRouteParams = new MedicineRouteParams();
    params.id = 0;
    router.pushUrl({ url: 'pages/EditMedicine', params: params });
  }

  private openDetail(id: number): void {
    const params: MedicineRouteParams = new MedicineRouteParams();
    params.id = id;
    router.pushUrl({ url: 'pages/MedicineDetail', params: params });
  }

  private toggle(plan: DosePlan): void {
    MedicineRepository.setDoseTaken(this.context, plan.medicineId, this.day, plan.slot, !plan.taken)
      .then(() => this.load())
      .then(() => FormPushUtil.pushToday(this.context))
      .catch(() => promptAction.showToast({ message: '打卡失败，请重试' }));
  }

  private confirmCheckedDelete(item: Medicine): void {
    AlertDialog.show({
      title: '确认已检查并删除？',
      message: `「${item.name}」（${item.expiryMonth} 到期）将标记为已检查，并从本机药箱删除记录。删除后不可恢复。`,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '已检查并删除', fontColor: '#B44A43', action: () => {
          const targetId: number = item.id;
          MedicineRepository.setReviewStatus(this.context, targetId, ReviewFilter.CHECKED)
            .then(() => MedicineRepository.remove(this.context, targetId))
            .then(() => ReminderService.rebuildAll(this.context))
            .then(() => FormPushUtil.pushToday(this.context))
            .then(() => {
              this.load();
              promptAction.showToast({ message: `已删除「${item.name}」` });
            })
            .catch(() => promptAction.showToast({ message: '删除失败，请重试' }));
        }
      }
    });
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Row({ space: 10 }) {
          Column({ space: 5 }) {
            Text(AppDate.greeting()).fontSize(24).fontWeight(FontWeight.Bold).fontColor('#16251F')
            Text(`${AppDate.todayLabel()} · 超能药管家`).fontSize(13).fontColor('#718078')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)

          Stack({ alignContent: Alignment.TopEnd }) {
            Text('◌').fontSize(22).fontColor('#287451')
            if (this.summary.unread > 0) {
              Text(this.summary.unread > 9 ? '9+' : `${this.summary.unread}`)
                .fontSize(9).fontColor('#FFFFFF').backgroundColor('#B44A43')
                .width(16).height(16).borderRadius(8).textAlign(TextAlign.Center)
            }
          }.width(44).height(44).backgroundColor('#EAF4ED').borderRadius(14)
          .onClick(() => this.openMessages())
        }.width('100%')

        Column({ space: 12 }) {
          Row({ space: 8 }) {
            Column({ space: 3 }) {
              Text('消息中心').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
              Text(this.summary.unread > 0 ? `${this.summary.unread} 条未读提醒` : '暂无未读提醒')
                .fontSize(12).fontColor('#718078')
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text('查看 ›').fontSize(12).fontColor('#287451')
          }.width('100%').onClick(() => this.openMessages())

          Flex({ wrap: FlexWrap.Wrap }) {
            Text(this.summary.expired > 0 ? `${this.summary.expired} 种已过期 ›` : '无过期药品')
              .fontSize(12).fontColor(this.summary.expired > 0 ? '#B44A43' : '#287451')
              .backgroundColor(this.summary.expired > 0 ? '#FBE9E7' : '#EAF4ED')
              .margin({ right: 8, bottom: 8 })
              .padding({ left: 12, right: 12, top: 7, bottom: 7 }).borderRadius(10)
              .onClick(() => this.onJump(1))
            Text(this.summary.thisMonth > 0 ? `${this.summary.thisMonth} 种本月到期 ›` : '本月无到期')
              .fontSize(12).fontColor(this.summary.thisMonth > 0 ? '#A5670B' : '#718078')
              .backgroundColor(this.summary.thisMonth > 0 ? '#FBF1DE' : '#F2F5F2')
              .margin({ right: 8, bottom: 8 })
              .padding({ left: 12, right: 12, top: 7, bottom: 7 }).borderRadius(10)
              .onClick(() => this.onJump(1))
            Text(this.summary.pendingReview > 0 ? `${this.summary.pendingReview} 种待核查 ›` : '盘点已完成 ✓')
              .fontSize(12).fontColor(this.summary.pendingReview > 0 ? '#EA580C' : '#16A34A')
              .backgroundColor(this.summary.pendingReview > 0 ? '#FFEDD5' : '#E7F8EE')
              .margin({ right: 8, bottom: 8 })
              .padding({ left: 12, right: 12, top: 7, bottom: 7 }).borderRadius(10)
              .onClick(() => this.onJump(2))
            Text('药箱月度回放 ›').fontSize(12).fontColor('#287451')
              .backgroundColor('#EAF4ED')
              .padding({ left: 12, right: 12, top: 7, bottom: 7 }).borderRadius(10)
              .onClick(() => router.pushUrl({ url: 'pages/LedgerPage' }))
          }.width('100%')
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        Column({ space: 4 }) {
          Row({ space: 8 }) {
            Text('今日用药').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
            Blank()
            Text(this.hint).fontSize(12).fontColor('#718078')
          }.width('100%').padding({ bottom: 8 })

          if (this.plans.length === 0) {
            Column({ space: 8 }) {
              Text('◷').fontSize(26).fontColor('#8DB5A0')
              Text('还没有设置每日服用时段').fontSize(14).fontColor('#718078')
              Text('在登记或编辑药品时勾选时段，这里会出现打卡清单')
                .fontSize(12).fontColor('#9AA69F').textAlign(TextAlign.Center)
            }.width('100%').padding({ top: 18, bottom: 18 })
          } else {
            ForEach(this.sortedPlans(), (plan: DosePlan) => {
              Row({ space: 12 }) {
                Column() {
                  Text(plan.taken ? '✓' : '').fontSize(14).fontColor('#FFFFFF')
                }.width(24).height(24).borderRadius(12)
                 .backgroundColor(plan.taken ? '#16A34A' : '#FFFFFF')
                 .borderWidth(plan.taken ? 0 : 1.5).borderColor('#C6D4CB')
                 .justifyContent(FlexAlign.Center)

                Column({ space: 3 }) {
                  Text(plan.name).fontSize(15).fontWeight(FontWeight.Medium)
                    .fontColor(plan.taken ? '#93A098' : '#1D2B24').maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .decoration({ type: plan.taken ? TextDecorationType.LineThrough : TextDecorationType.None })
                  Text(`${DoseSlots.display(plan.slot)} · ${plan.memberName.length > 0 ? plan.memberName : '通用药'}`)
                    .fontSize(12).fontColor('#718078')
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)

                Text(plan.taken ? '已记录' : '未记录').fontSize(11)
                  .fontColor(plan.taken ? '#16A34A' : '#A5670B')
              }.width('100%').padding({ top: 10, bottom: 10 })
               .onClick(() => this.toggle(plan))
            }, (plan: DosePlan) => `${plan.medicineId}_${plan.slot}_${plan.taken}_${this.day}`)
          }

          Text('打卡只记录你是否服用过，不判断是否需要补服或剂量。')
            .fontSize(11).fontColor('#93A098').width('100%').padding({ top: 8 })
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        Column({ space: 4 }) {
          Row({ space: 8 }) {
            Text('已过期').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#B44A43')
            Blank()
            Text(this.expiredItems.length > 0 ? `${this.expiredItems.length} 种待处理` : '全部处理完毕')
              .fontSize(12).fontColor('#718078')
          }.width('100%').padding({ bottom: 8 })

          if (this.expiredItems.length === 0) {
            Column({ space: 8 }) {
              Text('✓').fontSize(26).fontColor('#8DB5A0')
              Text('没有已过期的药品').fontSize(14).fontColor('#718078')
              Text('过期药品会自动出现在这里，处理后从清单消失').fontSize(12).fontColor('#9AA69F')
            }.width('100%').padding({ top: 18, bottom: 18 })
          } else {
            ForEach(this.expiredItems, (item: Medicine) => {
              Row({ space: 12 }) {
                Column() {
                  Text('!').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                }.width(24).height(24).borderRadius(12).backgroundColor('#B44A43')
                 .justifyContent(FlexAlign.Center)

                Column({ space: 3 }) {
                  Text(item.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`${item.expiryMonth} 到期 · ${AppDate.statusDetail(item.expiryMonth)} · ${item.memberName.length > 0 ? item.memberName : '通用药'}`)
                    .fontSize(12).fontColor('#718078')
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)

                Text('已检查并删除').fontSize(11).fontColor('#B44A43').backgroundColor('#FBE9E7')
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(10)
                  .onClick(() => this.confirmCheckedDelete(item))
              }.width('100%').padding({ top: 10, bottom: 10 })
               .onClick(() => this.openDetail(item.id))
            }, (item: Medicine) => `expired_${item.id}_${item.expiryMonth}_${item.reviewStatus}_${item.name}`)
          }

          Text('处理仅删除本机台账记录，实物处置请按当地药品回收渠道进行。')
            .fontSize(11).fontColor('#93A098').width('100%').padding({ top: 8 })
        }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

        Row({ space: 10 }) {
          Column({ space: 4 }) {
            Text('＋ 登记药品').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
            Text('录入名称与效期').fontSize(11).fontColor('#718078')
          }.layoutWeight(1).padding(14).backgroundColor('#FFFFFF').borderRadius(14)
            .alignItems(HorizontalAlign.Start).onClick(() => this.openRegister())

          Column({ space: 4 }) {
            Text('使用引导').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#1D2B24')
            Text('重看登记与盘点流程').fontSize(11).fontColor('#718078')
          }.layoutWeight(1).padding(14).backgroundColor('#FFFFFF').borderRadius(14)
            .alignItems(HorizontalAlign.Start).onClick(() => this.openGuide())
        }.width('100%')

        Text('数据仅保存在本机 · 本应用不提供诊断、处方、剂量或用药建议').fontSize(11)
          .fontColor('#93A098').width('100%').textAlign(TextAlign.Center).padding({ top: 4 })
        Text('关于与隐私政策 ›').fontSize(11).fontColor('#287451')
          .width('100%').textAlign(TextAlign.Center).padding({ top: 2, bottom: 6 })
          .onClick(() => router.pushUrl({ url: 'pages/AboutPage' }))
      }.padding({ left: 18, right: 18, top: 20, bottom: 20 }).width('100%')
    }.scrollBar(BarState.Off).backgroundColor('#F1F5F1').height('100%').width('100%')
  }
}
