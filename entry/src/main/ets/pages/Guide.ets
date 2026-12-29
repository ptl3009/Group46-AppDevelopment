import { preferences } from '@kit.ArkData';
import { mediaquery, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';

interface GuideStep {
  img: Resource;
  ratio: number;
  title: string;
  kicker: string;
  body: string;
  points: string[];
  deep: string;
  accent: string;
  soft: string;
}

const COVER_RATIO: number = 864 / 486;
const DONE_RATIO: number = 301 / 259;
const WIDE_BREAKPOINT: string = '(width >= 600vp)';

const STEPS: GuideStep[] = [
  {
    img: $r('app.media.guide_step1'),
    ratio: 281 / 267,
    title: '先把药登记进来',
    kicker: '第一步',
    body: '在首页点「＋ 登记药品」，填上药名和有效期月份，这盒药就进箱了。数量、备注、照片都可以不填。',
    points: ['有效期只填月份，比如 2026-05', '不记得日期？点「本月」「+3 月」快速选',
      '照片自己挑一张，应用不翻你相册'],
    deep: '#1E6B45', accent: '#2F8F5B', soft: '#E9F5EE'
  },
  {
    img: $r('app.media.guide_step2'),
    ratio: 284 / 263,
    title: '标一下是谁的药',
    kicker: '第二步',
    body: '登记时选一位家人，比如「爸爸」；全家都能吃的就留空，自动算通用药。',
    points: ['家人标签在「成员管理」页添加或删除', '以后改名、删标签，都不会弄乱已登记的记录',
      '通用药不用指定人，谁都能用'],
    deep: '#1E5F80', accent: '#2C7BA8', soft: '#E8F2F8'
  },
  {
    img: $r('app.media.guide_step3'),
    ratio: 278 / 265,
    title: '快过期的先看一眼',
    kicker: '第三步',
    body: '打开「药品清单」，顶部直接告诉你有几盒已过期、几盒本月到期。找药时可以按名字、效期、成员、分类一起筛。',
    points: ['有效期早于本月 → 已过期', '有效期就是这个月 → 本月到期', '只看到月份，不精确到天'],
    deep: '#8A5A0B', accent: '#C08419', soft: '#FBF2E2'
  },
  {
    img: $r('app.media.guide_step4'),
    ratio: 291 / 254,
    title: '拿着实物逐盒核对',
    kicker: '第四步',
    body: '打开「效期盘点」，待核对的药已按「已过期」「本月到期」分好组。对着实物从第一盒勾到最后一盒，也能整组一起勾。',
    points: ['整组勾选前，会先告诉你影响几盒', '回看记录可切到「全部」或「已检查」',
      '「已检查」只代表核对过，不代表药还能吃'],
    deep: '#4C3E91', accent: '#6D5BB5', soft: '#EEEBF8'
  },
  {
    img: $r('app.media.guide_step5'),
    ratio: 292 / 267,
    title: '到饭点提醒你吃药',
    kicker: '第五步',
    body: '登记药时勾上每天吃的时段（比如早餐后），到点手机会弹通知。首页「今日用药」里点一下，就算记过这笔。',
    points: ['第一次保存会弹窗请求日历权限，点允许就能收到提醒', '到点没打卡，消息中心会提醒你',
      '打卡只记吃没吃，不管该吃多少'],
    deep: '#943D55', accent: '#C05B72', soft: '#FAEAEE'
  },
  {
    img: $r('app.media.guide_step6'),
    ratio: 1248 / 806,
    title: '把今日用药摆上桌面',
    kicker: '第六步',
    body: '在桌面长按「超能药管家」图标，选「服务卡片」→ 添加到桌面。不用打开应用，抬头就能看到今天还剩哪几剂没吃。',
    points: ['卡片按时段从早到晚排列，和首页「今日用药」顺序一致',
      '在卡片上点一下就能打卡或撤销，和首页记录实时同步',
      '有 2×2 / 2×4 两种尺寸，左右滑动翻看全部时段'],
    deep: '#0F6E70', accent: '#1C908C', soft: '#E6F4F3'
  }
];

@Entry
@Component
struct Guide {
  @State index: number = 0;
  @State returning: boolean = false;
  @State fromStartup: boolean = false;
  @State isWide: boolean = false;
  private controller: SwiperController = new SwiperController();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private wideListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync(WIDE_BREAKPOINT);

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, boolean>;
    this.returning = params && params.fromHome === true;
    this.fromStartup = params && params.fromStartup === true;

    this.isWide = this.wideListener.matches;
    this.wideListener.on('change', (result: mediaquery.MediaQueryResult) => {
      this.isWide = result.matches;
    });
  }

  aboutToDisappear(): void {
    this.wideListener.off('change');
  }

  private step(i: number): GuideStep {
    return STEPS[i];
  }

  private stepPos(): number {
    const pos: number = this.index - 1;
    return pos < 0 ? 0 : (pos > STEPS.length - 1 ? STEPS.length - 1 : pos);
  }

  private inSteps(): boolean {
    return this.index > 0 && this.index <= STEPS.length;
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

  private go(i: number): void {
    if (i >= 0 && i <= STEPS.length + 1) {
      this.controller.changeIndex(i);
      this.index = i;
    }
  }

  private next(): void {
    if (this.index < STEPS.length + 1) {
      this.go(this.index + 1);
    } else {
      this.finish();
    }
  }

  private async finish(): Promise<void> {
    await this.markSeen();
    if (this.fromStartup) {
      // 首次启动的引导不回退，避免路由栈里残留开屏页而反复闪屏
      router.replaceUrl({ url: 'pages/Index' });
    } else {
      router.back();
    }
  }

  @Builder
  private brandBar() {
    Row({ space: 12 }) {
      Column() {
        Text('💊').fontSize(22)
      }.width(44).height(44).borderRadius(14).justifyContent(FlexAlign.Center)
       .linearGradient({ angle: 135, colors: [['#1E6B45', 0], ['#3E9C68', 1]] })
       .shadow({ radius: 14, color: '#261E6B45', offsetY: 5 })

      Column({ space: 3 }) {
        Text('超能药管家').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#16251F')
        Text(this.returning ? '使用引导 · 随时重看' : `开始使用前 · ${STEPS.length} 步上手`).fontSize(12).fontColor('#7C8C83')
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)

      if (!this.returning) {
        Text('跳过')
          .fontSize(13).fontColor('#61726A')
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .backgroundColor('#FFFFFF').borderRadius(20).borderWidth(1).borderColor('#DCE6DF')
          .onClick(() => this.finish())
      }
    }.width('100%')
  }

  @Builder
  private progressTrack() {
    Column({ space: 12 }) {
      Row({ space: 6 }) {
        ForEach(STEPS, (item: GuideStep, i: number) => {
          Stack({ alignContent: Alignment.Start }) {
            Row().width('100%').height(5).borderRadius(3).backgroundColor('#DCE6DF')
            Row().width(i <= this.stepPos() ? '100%' : '0%').height(5).borderRadius(3)
              .linearGradient({ angle: 90, colors: [[this.step(i).deep, 0], [this.step(i).accent, 1]] })
              .animation({ duration: 320, curve: Curve.EaseOut })
          }.layoutWeight(1)
        }, (item: GuideStep, i: number) => `track_${i}`)
      }.width('100%')

      Row() {
        Text(`${this.stepPos() + 1} / ${STEPS.length}`)
          .fontSize(12).fontColor(this.step(this.stepPos()).accent).fontWeight(FontWeight.Bold).letterSpacing(1)
        Blank()
        Row({ space: 12 }) {
          ForEach(STEPS, (item: GuideStep, i: number) => {
            Column() {
              Text(`${i + 1}`).fontSize(10).fontWeight(FontWeight.Medium)
                .fontColor(i === this.stepPos() ? '#FFFFFF' : (i < this.stepPos() ? this.step(i).accent : '#9AA69F'))
            }.width(22).height(22).borderRadius(11).justifyContent(FlexAlign.Center)
             .backgroundColor(i === this.stepPos() ? this.step(i).accent : (i < this.stepPos() ? this.step(i).soft : '#FFFFFF'))
             .borderWidth(i === this.stepPos() ? 0 : 1)
             .borderColor(i === this.stepPos() ? this.step(i).accent : '#DCE6DF')
             .onClick(() => this.go(i + 1))
          }, (item: GuideStep, i: number) => `dot_${i}_${i === this.stepPos()}_${i < this.stepPos()}`)
        }
      }.width('100%')
    }.width('100%')
  }

  @Builder
  private pointRow(text: string, i: number) {
    Row({ space: 12 }) {
      Column() {
      }.width(8).height(8).borderRadius(4)
       .backgroundColor(this.step(i).accent).margin({ top: 7 })

      Text(text).fontSize(13).fontColor('#4E5E55').lineHeight(21).layoutWeight(1)
    }.width('100%').alignItems(VerticalAlign.Top).padding({ top: 5, bottom: 5 })
  }

  @Builder
  private introCard(img: Resource, ratio: number, title: string, desc: string, soft: string) {
    if (this.isWide) {
      Row() {
        Column() {
          Image(img)
            .width('100%').height('100%').objectFit(ImageFit.Contain)
        }.width('56%').height('100%').backgroundColor(soft)

        Column({ space: 14 }) {
          Text(title).fontSize(26).fontWeight(FontWeight.Bold).fontColor('#16251F').width('100%')
          Text(desc).fontSize(15).fontColor('#5C6B62').lineHeight(26).width('100%')
        }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
         .layoutWeight(1).height('100%').padding({ left: 36, right: 36 })
      }.width('100%').height('100%')
    } else {
      Column({ space: 16 }) {
        Column() {
          Image(img)
            .width('100%').height('100%').objectFit(ImageFit.Contain)
        }.width('100%').aspectRatio(ratio)
         .constraintSize({ maxHeight: 300 })
         .backgroundColor(soft)
         .borderRadius({ topLeft: 24, topRight: 24 })

        Scroll() {
          Column({ space: 8 }) {
            Text(title).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#16251F').width('100%')
            Text(desc).fontSize(14).fontColor('#5C6B62').lineHeight(24).width('100%')
          }.alignItems(HorizontalAlign.Start).width('100%')
        }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
         .padding({ left: 20, right: 20, bottom: 20 })
      }.width('100%').height('100%')
    }
  }

  @Builder
  private stepImage(i: number) {
    Stack({ alignContent: Alignment.BottomStart }) {
      Image(this.step(i).img)
        .width('100%').height('100%').objectFit(ImageFit.Contain)

      Row({ space: 8 }) {
        Text(this.step(i).kicker).fontSize(13).fontColor('#FFFFFF').fontWeight(FontWeight.Bold).letterSpacing(2)
        Blank()
        Text(`${i + 1} / ${STEPS.length}`).fontSize(12).fontColor('#FFFFFF').opacity(0.9)
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
       .linearGradient({ angle: 180, colors: [['#00000000', 0], ['#73000000', 1]] })
    }.width('100%').height('100%').backgroundColor(this.step(i).soft)
  }

  @Builder
  private stepBody(i: number) {
    Scroll() {
      Column({ space: 18 }) {
        Column({ space: 10 }) {
          Text(this.step(i).title).fontSize(this.isWide ? 24 : 22).fontWeight(FontWeight.Bold)
            .fontColor('#16251F').width('100%')
          Text(this.step(i).body).fontSize(this.isWide ? 15 : 14).fontColor('#5C6B62')
            .lineHeight(this.isWide ? 25 : 23).width('100%')
        }.alignItems(HorizontalAlign.Start).width('100%')

        Column({ space: 4 }) {
          ForEach(this.step(i).points, (point: string) => {
            this.pointRow(point, i)
          }, (point: string) => point)
        }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 16 })
         .backgroundColor(this.step(i).soft).borderRadius(18)
      }.width('100%').constraintSize({ minHeight: '100%' })
       .justifyContent(FlexAlign.Center)
       .padding({
         left: this.isWide ? 36 : 20, right: this.isWide ? 36 : 20,
         top: 20, bottom: 28
       })
    }.layoutWeight(1).width('100%').scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private stepCard(i: number) {
    if (this.isWide) {
      Row() {
        Column() {
          this.stepImage(i)
        }.width('46%').height('100%')
        this.stepBody(i)
      }.width('100%').height('100%')
    } else {
      Column() {
        Column() {
          this.stepImage(i)
        }.width('100%')
         .aspectRatio(this.step(i).ratio)
         .constraintSize({ maxHeight: 240 })
        this.stepBody(i)
      }.width('100%').height('100%')
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column({ space: 20 }) {
        this.brandBar()

        if (this.inSteps()) {
          this.progressTrack()
        }

        Swiper(this.controller) {
          Column() {
            this.introCard($r('app.media.guide_cover'), COVER_RATIO, '欢迎使用超能药管家',
              `把家里的药集中登记，谁在吃、什么时候到期、核对过没有，都记在本机上。接下来 ${STEPS.length} 步，一分钟看完就能上手。`,
              '#E9F5EE')
          }.width('100%').height('100%')
           .backgroundColor('#FFFFFF').borderRadius(24).clip(true)
           .shadow({ radius: 30, color: '#14163D2A', offsetY: 14 })

          ForEach(STEPS, (item: GuideStep, i: number) => {
            Column() {
              this.stepCard(i)
            }.width('100%').height('100%')
             .backgroundColor('#FFFFFF').borderRadius(24).clip(true)
             .shadow({ radius: 30, color: '#14163D2A', offsetY: 14 })
          }, (item: GuideStep, i: number) => `card_${i}`)

          Column() {
            this.introCard($r('app.media.guide_done'), DONE_RATIO, '就这么简单，开始用吧',
              '登记、归属、效期、盘点、打卡、桌面卡片，六件事各就各位。药箱整理好了，随时可以回来翻「使用引导」。',
              '#E6F4F3')
          }.width('100%').height('100%')
           .backgroundColor('#FFFFFF').borderRadius(24).clip(true)
           .shadow({ radius: 30, color: '#14163D2A', offsetY: 14 })
        }.loop(false).indicator(false).itemSpace(12).curve(Curve.EaseOut)
         .onAnimationStart((index: number, targetIndex: number) => {
           this.index = targetIndex;
         })
         .width('100%').layoutWeight(1)

        Row({ space: 12 }) {
          if (this.index > 0) {
            Row() {
              Text('上一步').fontSize(15).fontColor('#4E5E55')
            }.height(52).padding({ left: 24, right: 24 }).backgroundColor('#FFFFFF')
             .borderRadius(16).borderWidth(1).borderColor('#DCE6DF').justifyContent(FlexAlign.Center)
             .onClick(() => this.go(this.index - 1))
          }
          Row() {
            Text(this.index === STEPS.length + 1 ? '开始整理药箱' : (this.index === 0 ? '开始了解' : '下一步'))
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
          }.layoutWeight(1).height(52).justifyContent(FlexAlign.Center)
           .borderRadius(16)
           .linearGradient({ angle: 90,
             colors: [[this.step(this.stepPos()).deep, 0], [this.step(this.stepPos()).accent, 1]] })
           .shadow({ radius: 18, color: '#2E1E6B45', offsetY: 8 })
           .onClick(() => this.next())
        }.width('100%')

        Row({ space: 6 }) {
          Text('‹').fontSize(13).fontColor('#A3AFA7')
          Text('也可以左右滑动').fontSize(11).fontColor('#A3AFA7')
          Text('›').fontSize(13).fontColor('#A3AFA7')
        }.width('100%').justifyContent(FlexAlign.Center)

        Text('数据仅保存在本机 · 不提供诊断、处方、剂量或用药建议')
          .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center).lineHeight(17)
      }.padding({ left: 20, right: 20, top: 28, bottom: 24 }).width('100%').height('100%')
       .constraintSize({ maxWidth: 1080 })
       .linearGradient({ angle: 180, colors: [['#EDF4EF', 0], ['#F6F9F7', 0.55], ['#EAF1EC', 1]] })
    }.width('100%').height('100%')
     .linearGradient({ angle: 180, colors: [['#EDF4EF', 0], ['#F6F9F7', 0.55], ['#EAF1EC', 1]] })
  }
}
