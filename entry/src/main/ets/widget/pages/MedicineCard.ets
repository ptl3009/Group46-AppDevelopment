// ArkTS 桌面卡片使用 V1 状态管理：数据通过 LocalStorageProp 按 form_config 中的键名注入
@Entry
@Component
struct MedicineCard {
  @LocalStorageProp('med_list_str') medListStr: string = '[]';
  @LocalStorageProp('med_count') medCount: string = '';
  @LocalStorageProp('med_time_1') medTime1: string = '';

  private medList(): string[] {
    if (this.medListStr.length === 0) {
      return [];
    }
    try {
      return JSON.parse(this.medListStr) as string[];
    } catch {
      return [];
    }
  }

  build() {
    Column({ space: 6 }) {
      Text(this.medCount)
        .fontSize(12).fontColor('#7D8982')
        .maxLines(1)

      ForEach(this.medList(), (item: string) => {
        Text(item)
          .fontSize(16).fontWeight(FontWeight.Medium).fontColor('#287451')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%').textAlign(TextAlign.Center)
      }, (item: string) => item)
    }
    .width('100%')
    .height('100%')
    .padding(10)
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .onClick(() => {
      postCardAction(this, {
        action: 'router',
        bundleName: 'com.example.app_1',
        abilityName: 'EntryAbility',
        params: { 'target': 'home' }
      });
    })
  }
}
