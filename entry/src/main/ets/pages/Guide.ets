import { preferences } from '@kit.ArkData';
import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';

interface GuideStep {
  icon: string;
  title: string;
  body: string;
  points: string[];
}

const STEPS: GuideStep[] = [
  {
    icon: '✚',
    title: '第一步 · 登记药品',
    body: '把家里的药逐盒录入，形成一份本机台账。填写名称、分类、有效期月份即可入库，可选填数量、备注与图片。',
    points: ['有效期按月份记录，格式 YYYY-MM', '可用「本月／+3 月」快捷选择，自动判断是否临期',
      '图片由系统选择器选取，应用不读取整个相册']
  },
  {
    icon: '◍',
    title: '第二步 · 标记成员归属',
    body: '登记时为药品选择一位家庭成员，或直接留空设为通用药。归属按当时的名称快照保存，之后改名或删标签都不影响历史记录。',
    points: ['成员管理页可新增、删除标签', '删除标签不会清空已登记的药品归属', '通用药表示全家共用，无需指定成员']
  },
  {
    icon: '◷',
    title: '第三步 · 查看效期状态',
    body: '清单页顶部统计已过期、本月到期与待核查数量，支持关键词、效期、成员、分类四个条件叠加筛选，用来日常找药。',
    points: ['已过期：有效期月份早于当前月份', '本月到期：有效期月份等于当前月份', '状态按月份判断，不细分到具体日期']
  },
  {
    icon: '✓',
    title: '第四步 · 完成逐项盘点',
    body: '效期盘点页默认就是待核查任务台：待核查记录按已过期、本月到期、其他自动分组，从上往下核对实物，整组标记已检查即可。全部处理完会显示核查完毕。',
    points: ['每组可整组标记，确认前会显示影响条数', '展开筛选可切到全部／已过期／已检查视图回看记录',
      '盘点状态只记录你是否核查过，不判断药品能否继续使用']
  },
  {
    icon: '◌',
    title: '第五步 · 用药打卡与提醒',
    body: '在登记或编辑药品时勾选每日服用时段，到点手机会发通知提醒；首页出现今日用药清单，点一下即可记录是否服用。打开应用时还会按本机数据生成消息，集中在消息中心查看。',
    points: ['到点通知需要允许应用发送通知，首次会弹窗请求', '未打卡与漏打卡会生成站内提醒',
      '打卡只记录是否服用过，不判断是否需要补服或剂量']
  }
];

@Entry
@Component
struct Guide {
  @State index: number = 0;
  @State returning: boolean = false;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  async aboutToAppear(): Promise<void> {
    const params = router.getParams() as Record<string, boolean>;
    this.returning = params && params.fromHome === true;
  }

  private async markSeen(): Promise<void> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(this.context, 'app_state');
      await store.put('guide_seen', true);
      await store.flush();
    } catch {
      // 标记失败不影响使用。
    }
  }

  private next(): void {
    if (this.index < STEPS.length - 1) {
      this.index += 1;
      return;
    }
    this.finish();
  }

  private async finish(): Promise<void> {
    await this.markSeen();
    router.back();
  }

  @Builder
  private bullet(text: string) {
    Row({ space: 8 }) {
      Text('·').fontSize(13).fontColor('#287451').fontWeight(FontWeight.Bold)
      Text(text).fontSize(13).fontColor('#52635A').layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Top).padding({ top: 4, bottom: 4 })
  }

  build() {
    Column({ space: 18 }) {
      Row({ space: 10 }) {
        Text(this.returning ? '使用引导' : '开始使用前').fontSize(13).fontColor('#718078')
        Blank()
        Text(`${this.index + 1} / ${STEPS.length}`).fontSize(13).fontColor('#287451').fontWeight(FontWeight.Medium)
        if (!this.returning) {
          Text('跳过').fontSize(13).fontColor('#718078').onClick(() => this.finish())
        }
      }.width('100%')

      Row({ space: 6 }) {
        ForEach(STEPS, (step: GuideStep, i: number) => {
          Column().height(4).layoutWeight(1).borderRadius(2)
            .backgroundColor(i <= this.index ? '#287451' : '#DDE6E0')
        }, (step: GuideStep, i: number) => `${step.title}_${i}`)
      }.width('100%')

      Column({ space: 16 }) {
        Column() {
          Text(STEPS[this.index].icon).fontSize(30).fontColor('#287451')
        }.width(68).height(68).borderRadius(24).backgroundColor('#EAF4ED').justifyContent(FlexAlign.Center)

        Column({ space: 8 }) {
          Text(STEPS[this.index].title).fontSize(21).fontWeight(FontWeight.Bold).fontColor('#16251F')
            .width('100%')
          Text(STEPS[this.index].body).fontSize(14).fontColor('#5C6B62').lineHeight(23).width('100%')
        }.alignItems(HorizontalAlign.Start).width('100%')

        Column({ space: 2 }) {
          ForEach(STEPS[this.index].points, (point: string) => {
            this.bullet(point)
          }, (point: string) => point)
        }.width('100%').padding(14).backgroundColor('#F6F9F7').borderRadius(14)
      }.padding(20).width('100%').backgroundColor('#FFFFFF').borderRadius(20)

      Blank()

      Column({ space: 10 }) {
        Button(this.index === STEPS.length - 1 ? '开始使用' : '下一步')
          .width('100%').height(48).backgroundColor('#287451').borderRadius(14).fontSize(15)
          .fontWeight(FontWeight.Medium).onClick(() => this.next())
        if (this.index > 0) {
          Text('返回上一步').fontSize(13).fontColor('#718078').onClick(() => this.index -= 1)
        }
      }.width('100%')

      Text('全部数据保存在本机应用私有数据库 · 不提供诊断、处方、剂量或用药建议')
        .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
    }.padding({ left: 20, right: 20, top: 24, bottom: 24 }).width('100%').height('100%')
     .backgroundColor('#F1F5F1')
  }
}
