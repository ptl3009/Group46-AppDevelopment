import { router } from '@kit.ArkUI';
import { LEGAL_CONFIG, privacyPolicyParagraphs, userAgreementParagraphs } from '../common/AppLegal';

export interface LegalRouteParams {
  kind: string;
}

@Entry
@Component
struct LegalPage {
  @State kind: string = 'privacy';

  aboutToAppear(): void {
    const params = router.getParams() as LegalRouteParams;
    if (params && params.kind === 'agreement') {
      this.kind = 'agreement';
    }
  }

  private title(): string {
    return this.kind === 'agreement' ? '用户协议' : '隐私政策';
  }

  private paragraphs(): string[] {
    return this.kind === 'agreement' ? userAgreementParagraphs() : privacyPolicyParagraphs();
  }

  private isHeading(paragraph: string): boolean {
    return /^[一二三四五六七八九十]+、/.test(paragraph);
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Text('‹').fontSize(26).fontColor('#287451').onClick(() => router.back())
        Text(this.title()).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#16251F')
      }.width('100%').height(52).padding({ left: 18, right: 18 })
       .alignItems(VerticalAlign.Center)
       .backgroundColor('#F8FAF8')
       .border({ width: { bottom: 1 }, color: '#E1EAE3' })

      Scroll() {
        Column({ space: 12 }) {
          Column({ space: 6 }) {
            Text(`${LEGAL_CONFIG.appName} · ${this.title()}`)
              .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#16251F').width('100%')
            Text(`生效日期：${LEGAL_CONFIG.effectiveDate}`)
              .fontSize(12).fontColor('#6E7F75').width('100%')
            Text(`开发者/运营主体：${LEGAL_CONFIG.developerName}`)
              .fontSize(12).fontColor('#6E7F75').width('100%')
            Text(`联系方式：${LEGAL_CONFIG.contactEmail}`)
              .fontSize(12).fontColor('#6E7F75').width('100%')
          }.width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(14)

          ForEach(this.paragraphs().slice(3), (paragraph: string, i: number) => {
            Text(paragraph)
              .fontSize(this.isHeading(paragraph) ? 15 : 13)
              .fontWeight(this.isHeading(paragraph) ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.isHeading(paragraph) ? '#1D2B24' : '#4E5E55')
              .lineHeight(22)
              .width('100%')
              .margin({ top: this.isHeading(paragraph) ? 6 : 0 })
          }, (paragraph: string, i: number) => `legal_${i}`)

          Column() {
            Text('本应用不提供诊断、处方、剂量或用药建议')
              .fontSize(11).fontColor('#6E7F75')
              .textAlign(TextAlign.Center).width('100%')
          }.width('100%').padding({ top: 11, bottom: 11, left: 12, right: 12 })
           .backgroundColor('#E8F0EA').borderRadius(10)
           .margin({ top: 8, bottom: 24 })
        }.width('100%').padding({ left: 18, right: 18, top: 14 })
      }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor('#F1F5F1')
  }
}
