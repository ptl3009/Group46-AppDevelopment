import { router } from '@kit.ArkUI';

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
  private timer: number = -1;
  private navigating: boolean = false;

  aboutToAppear(): void {
    this.navigating = false;
    this.pick = Math.floor(Math.random() * SPLASH_IMAGES.length);
    setTimeout(() => {
      this.shown = true;
    }, 40);
    this.timer = setTimeout(() => {
      this.gotoMain();
    }, 1500);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  private gotoMain(): void {
    if (this.navigating) {
      return;
    }
    this.navigating = true;
    if (this.timer >= 0) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    router.replaceUrl({ url: 'pages/Index' });
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Image(SPLASH_IMAGES[this.pick])
        .width('100%').height('100%').objectFit(ImageFit.Contain).syncLoad(true)

      Column({ space: 6 }) {
        Text('家庭药箱').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#1E6B45')
        Text('本机台账 · 效期盘点 · 用药提醒').fontSize(12).fontColor('#7C8C83')
      }.alignItems(HorizontalAlign.Center).padding({ bottom: 52 })
    }.width('100%').height('100%').backgroundColor('#F9F5F0')
     .onClick(() => this.gotoMain())
     .opacity(this.shown ? 1 : 0)
     .animation({ duration: 420, curve: Curve.EaseOut })
  }
}
