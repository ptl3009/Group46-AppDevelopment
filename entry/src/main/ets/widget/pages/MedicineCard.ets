// ArkTS 桌面卡片使用 V1 状态管理：数据通过 LocalStorageProp 按 form_config 中的键名注入
let cardStorage = new LocalStorage();

interface CardMedItem {
  name: string;
  time: string;
  medicineId: number;
  slots: string;
  done: boolean;
}

@Entry(cardStorage)
@Component
struct MedicineCard {
  @LocalStorageProp('med_list_str') medListStr: string = '[]';
  @LocalStorageProp('med_count') medCount: string = '';
  @LocalStorageProp('med_time_1') medTime1: string = '';
  @LocalStorageProp('form_dimension') formDimension: string = '2*2';

  // 每页条数：2*2 放 2 条、2*4 放 4 条；左右滑动翻页查看全部药品
  private pageSize(): number {
    return this.formDimension === '2*4' ? 4 : 2;
  }

  private medList(): CardMedItem[] {
    if (this.medListStr.length === 0) {
      return [];
    }
    try {
      return JSON.parse(this.medListStr) as CardMedItem[];
    } catch {
      return [];
    }
  }

  // 把全部药品切成多页；页数只由药品数量决定，打卡不会改变页数
  private pagedItems(): CardMedItem[][] {
    const all: CardMedItem[] = this.medList();
    const size: number = this.pageSize();
    const pages: CardMedItem[][] = [];
    for (let i = 0; i < all.length; i += size) {
      pages.push(all.slice(i, i + size));
    }
    return pages;
  }

  // 待服点击=打卡，已服点击=撤销；带 taken 字段让应用侧区分
  private toggleDose(item: CardMedItem): void {
    postCardAction(this, {
      action: 'message',
      params: {
        'medicineId': item.medicineId,
        'slots': item.slots,
        'taken': !item.done
      }
    });
  }

  private openApp(): void {
    postCardAction(this, {
      action: 'router',
      bundleName: 'com.example.app_1',
      abilityName: 'EntryAbility',
      params: { 'target': 'home' }
    });
  }

  @Builder
  private statusIcon(item: CardMedItem) {
    if (item.done) {
      // 已完成：实心勾 + 删除线文字，表示已服药
      Stack() {
        Text('✓')
          .fontSize(13)
          .fontColor($r('app.color.card_check_text'))
          .textAlign(TextAlign.Center)
      }
      .width(22).height(22)
      .borderRadius(11)
      .backgroundColor($r('app.color.card_text_primary'))
    } else {
      // 待服：空心圈 + 中心点，点击打卡
      Stack() {
        Text('')
          .width(8).height(8)
          .borderRadius(4)
          .backgroundColor($r('app.color.card_check_dot'))
      }
      .width(22).height(22)
      .borderRadius(11)
      .border({ width: 1.5, color: $r('app.color.card_text_primary') })
      .backgroundColor($r('app.color.card_check_bg'))
    }
  }

  @Builder
  private itemRow(item: CardMedItem) {
    Row({ space: 8 }) {
      Text(`${item.name}`)
        .fontSize(this.formDimension === '2*4' ? 14 : 13)
        .fontColor(item.done
          ? $r('app.color.card_text_done')
          : $r('app.color.card_text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .decoration({ type: item.done ? TextDecorationType.LineThrough : TextDecorationType.None })
        .layoutWeight(1)

      Text(item.time)
        .fontSize(9)
        .fontColor($r('app.color.card_text_secondary'))
        .maxLines(1)

      this.statusIcon(item)
    }
    .width('100%')
    .padding({ top: 3, bottom: 3 })
    .onClick(() => this.toggleDose(item))
  }

  @Builder
  private pageView(items: CardMedItem[]) {
    Column({ space: 2 }) {
      ForEach(items, (item: CardMedItem) => {
        this.itemRow(item)
      }, (item: CardMedItem) => `${item.medicineId}_${item.slots}_${item.done}`)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  build() {
    Stack() {
      // 药箱插画铺满卡片，Cover 模式在 2*2 / 2*4 下都裁切居中区域
      Image($r('app.media.card_bg'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      // 半透明蒙层（随深浅色切换）：压低图片对比度，保证文字清晰可读
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.card_overlay'))

      Column({ space: 2 }) {
        Text(this.medCount)
          .fontSize(11)
          .fontColor($r('app.color.card_text_secondary'))
          .maxLines(1)
          .textAlign(TextAlign.Center)
          .width('100%')

        Text(this.medTime1)
          .fontSize(10)
          .fontColor($r('app.color.card_text_secondary'))
          .maxLines(1)
          .textAlign(TextAlign.Center)
          .width('100%')

        // 动态卡片支持滑动：左右翻页查看/打卡全部药品
        if (this.pagedItems().length > 0) {
          Swiper() {
            ForEach(this.pagedItems(), (page: CardMedItem[], pageIndex: number) => {
              this.pageView(page)
            }, (page: CardMedItem[], pageIndex: number) => {
              // key 带完成状态摘要：数据变化时强制 Swiper 重建页面，避免翻页看到旧状态
              let states: string = '';
              for (const item of page) {
                states += item.done ? '1' : '0';
              }
              return `page_${pageIndex}_${states}`;
            })
          }
          .width('100%')
          .layoutWeight(1)
          .indicator(true)
          .loop(false)
        } else {
          Text('今日暂无用药安排')
            .fontSize(12)
            .fontColor($r('app.color.card_text_done'))
            .textAlign(TextAlign.Center)
            .width('100%')
            .layoutWeight(1)
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 10, right: 10, top: 8, bottom: 8 })
      .onClick(() => this.openApp())
    }
    .width('100%')
    .height('100%')
    .borderRadius(16)
    .clip(true)
  }
}
