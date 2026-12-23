import { router } from '@kit.ArkUI';
import { appVersionName, LEGAL_CONFIG } from '../common/AppLegal';

@Entry
@Component
struct AboutPage {
  @State version: string = '1.0.0';

  aboutToAppear(): void {
    appVersionName().then((v: string) => {
      this.version = v;
    });
  }

  private openLegal(kind: string): void {
    router.pushUrl({ url: 'pages/LegalPage', params: { kind: kind } });
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Text('‹').fontSize(26).fontColor('#287451').onClick(() => router.back())
        Text('关于').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#16251F')
      }.width('100%').height(52).padding({ left: 18, right: 18 })
       .alignItems(VerticalAlign.Center)

      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 8 }) {
            Image($r('app.media.startIcon'))
              .width(72).height(72).borderRadius(18)
              .shadow({ radius: 14, color: '#261E6B45', offsetY: 5 })

            Text(LEGAL_CONFIG.appName).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#16251F')
            Text(`版本 ${this.version}`).fontSize(12).fontColor('#7C8C83')
          }.width('100%').alignItems(HorizontalAlign.Center).padding({ top: 28, bottom: 8 })

          Column({ space: 0 }) {
            Row() {
              Text('开发者').fontSize(14).fontColor('#4E5E55')
              Blank()
              Text(LEGAL_CONFIG.developerName).fontSize(12).fontColor('#7C8C83')
            }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
             .border({ width: { bottom: 1 }, color: '#E4EBE6' })

            Row() {
              Text('联系方式').fontSize(14).fontColor('#4E5E55')
              Blank()
              Text(LEGAL_CONFIG.contactEmail).fontSize(12).fontColor('#7C8C83')
            }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
          }.width('100%').backgroundColor('#FFFFFF').borderRadius(16)

          Column({ space: 0 }) {
            Row() {
              Text('隐私政策').fontSize(14).fontColor('#1D2B24')
              Blank()
              Text('查看 ›').fontSize(12).fontColor('#287451')
            }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
             .border({ width: { bottom: 1 }, color: '#E4EBE6' })
             .onClick(() => this.openLegal('privacy'))

            Row() {
              Text('用户协议').fontSize(14).fontColor('#1D2B24')
              Blank()
              Text('查看 ›').fontSize(12).fontColor('#287451')
            }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
             .onClick(() => this.openLegal('agreement'))
          }.width('100%').backgroundColor('#FFFFFF').borderRadius(16)

          Column({ space: 6 }) {
            Text('数据仅保存在本机 · 不申请网络权限 · 无需登录')
              .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
            Text('本应用不提供诊断、处方、剂量或用药建议')
              .fontSize(11).fontColor('#93A098').width('100%').textAlign(TextAlign.Center)
          }.width('100%').padding({ top: 8, bottom: 24 })
        }.width('100%').padding({ left: 18, right: 18, top: 10 })
      }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor('#F1F5F1')
  }
}
