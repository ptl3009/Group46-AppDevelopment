@Entry
@ComponentV2
struct MedicineCard {
  @Local med_list_str: string = ''; // 接收主应用推过来的 JSON 字符串
  @Local med_count: string = '';
  @Local med_time_1: string = ''; // 保留这个字段兼容旧逻辑

  // 解析字符串为数组
  @Computed
  get medList(): string[] {
    if (!this.med_list_str) return [];
    try {
      return JSON.parse(this.med_list_str) as string[];
    } catch {
      return [];
    }
  }

  build() {
    Column({ space: 6 }) {
      Text(this.med_count)
        .fontSize(12)
        .fontColor('#7D8982')
        .maxLines(1)

      // 用 ForEach 循环显示所有的药
      ForEach(this.medList, (item: string, index: number) => {
        Column() {
          Text(item)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#287451')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width('100%').alignItems(HorizontalAlign.Center)
      })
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