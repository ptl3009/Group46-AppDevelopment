import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { isPrivacyAccepted, LEGAL_CONFIG, setPrivacyAccepted } from '../common/AppLegal';

const SPLASH_IMAGES: Resource[] = [
  $r('app.media.bg_1'),
  $r('app.media.bg_2'),
  $r('app.media.bg_3'),
  $r('app.media.bg_4'),
  $r('app.media.bg_5')
];

@Entry
@Component
struct Splash {
  @State pick: number = 0;
  @State shown: boolean = false;
  @State needPrivacy: boolean = false;
  private timer: number = -1;
  private navigating: boolean = false;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.navigating = false;
    this.pick = Math.floor(Math.random() * SPLASH_IMAGES.length);
    setTimeout(() => {
      this.shown = true;
    }, 40);
    isPrivacyAccepted(this.context).then((accepted: boolean) => {
      if (accepted) {
        this.startTimer();
      } else {
        this.needPrivacy = true;
      }
    });
  }

  aboutToDisappear(): void {
    this.clearTimer();
  }

  private clearTimer(): void {
    if (this.timer >= 0) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  private startTimer(): void {
    this.clearTimer();
    this.timer = setTimeout(() => {
      this.gotoMain();
    }, 1500);
  }

  private gotoMain(): void {
    if (this.navigating) {
      return;
    }
    this.navigating = true;
    this.clearTimer();
    router.replaceUrl({ url: 'pages/Index' });
  }

  private async agree(): Promise<void> {
    await setPrivacyAccepted(this.context, true);
    this.needPrivacy = false;
    this.gotoMain();
  }

  private disagree(): void {
    promptAction.showToast({ message: '需同意隐私政策后才能使用', duration: 1800 });
    setTimeout(() => {
      this.context.terminateSelf();
    }, 900);
  }

  private openLegal(kind: string): void {
    router.pushUrl({ url: 'pages/LegalPage', params: { kind: kind } });
  }

  @Builder
  private privacyOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor('#99111F18')
        .backdropBlur(6)
        .onClick(() => {})

      Column({ space: 0 }) {
        Row()
          .width(40).height(4).borderRadius(2)
          .backgroundColor('#DCE8E0')
          .margin({ top: 10, bottom: 18 })

        Row({ space: 12 }) {
          Image($r('app.media.startIcon'))
            .width(38).height(38).borderRadius(10)
            .shadow({ radius: 8, color: '#1A1E6B45', offsetY: 2 })

          Column({ space: 3 }) {
            Text('欢迎使用' + LEGAL_CONFIG.appName)
              .fontSize(19).fontWeight(FontWeight.Bold).fontColor('#16251F')
            Text('开始之前，请先了解隐私说明')
              .fontSize(11).fontColor('#85958C')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        }.width('100%').margin({ bottom: 16 })

        Text('我们重视你的隐私。本应用是单机离线工具，不需要登录，不申请联网权限，不上传你的药品或成员信息。药品与打卡记录仅保存在本机，卸载即清除。为提供到点提醒，会使用日历权限写入用药日程。')
          .fontSize(13).fontColor('#4E5E55').lineHeight(21).width('100%')

        Row({ space: 8 }) {
          Text('仅本机保存').fontSize(11).fontColor('#287451')
          Text('·').fontSize(11).fontColor('#A9BEB1')
          Text('无需登录').fontSize(11).fontColor('#287451')
          Text('·').fontSize(11).fontColor('#A9BEB1')
          Text('不联网').fontSize(11).fontColor('#287451')
        }.width('100%').justifyContent(FlexAlign.Center)
         .padding({ top: 9, bottom: 9 })
         .margin({ top: 14 })
         .backgroundColor('#F1F7F3').borderRadius(10)

        Row({ space: 18 }) {
          Text('阅读《隐私政策》').fontSize(13).fontColor('#287451')
            .decoration({ type: TextDecorationType.Underline })
            .onClick(() => this.openLegal('privacy'))
          Text('阅读《用户协议》').fontSize(13).fontColor('#287451')
            .decoration({ type: TextDecorationType.Underline })
            .onClick(() => this.openLegal('agreement'))
        }.width('100%').margin({ top: 14, bottom: 20 })

        Row({ space: 12 }) {
          Row() {
            Text('不同意').fontSize(15).fontColor('#61726A')
          }.height(46).layoutWeight(1).justifyContent(FlexAlign.Center)
           .backgroundColor('#FFFFFF').borderRadius(14)
           .borderWidth(1).borderColor('#DCE6DF')
           .onClick(() => this.disagree())

          Row() {
            Text('同意并继续').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
          }.height(46).layoutWeight(1).justifyContent(FlexAlign.Center)
           .borderRadius(14)
           .linearGradient({ angle: 90, colors: [['#1E6B45', 0], ['#3E9C68', 1]] })
           .onClick(() => this.agree())
        }.width('100%')
      }.width('100%')
       .padding({ left: 22, right: 22, top: 4, bottom: 22 })
       .backgroundColor('#FFFFFF').borderRadius(20)
       .margin({ left: 24, right: 24 })
       .shadow({ radius: 24, color: '#1A16251F', offsetY: 8 })
    }.width('100%').height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image(SPLASH_IMAGES[this.pick])
        .width('100%').height('100%').objectFit(ImageFit.Contain).syncLoad(true)

      Column({ space: 6 }) {
        Text('超能药管家').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#1E6B45')
        Text('本机台账 · 效期盘点 · 用药提醒').fontSize(12).fontColor('#7C8C83')
      }.alignItems(HorizontalAlign.Center).padding({ bottom: 52 })

      if (this.needPrivacy) {
        this.privacyOverlay()
      }
    }.width('100%').height('100%').backgroundColor('#F9F5F0')
     .onClick(() => {
       if (!this.needPrivacy) {
         this.gotoMain();
       }
     })
     .opacity(this.shown ? 1 : 0)
     .animation({ duration: 420, curve: Curve.EaseOut })
  }
}
