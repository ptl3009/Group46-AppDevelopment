import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { AppMessage, MedicineRepository } from '../data/MedicineRepository';
import { MessageKind } from '../common/AppUtils';

@Entry
@Component
struct Messages {
  @State messages: AppMessage[] = [];
  @State kind: string = MessageKind.ALL;
  @State loading: boolean = true;
  @State summary: string = '正在读取提醒…';
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private kinds: string[] = [MessageKind.ALL, MessageKind.PENDING, MessageKind.MISSED,
    MessageKind.EXPIRY, MessageKind.REVIEW, MessageKind.STOCK, MessageKind.REPORT];

  onPageShow(): void {
    this.load();
  }

  async aboutToAppear(): Promise<void> {
    await this.load();
  }

  private async load(): Promise<void> {
    try {
      this.messages = await MedicineRepository.listMessages(this.context, this.kind);
      const unread: number = await MedicineRepository.unreadCount(this.context);
      this.summary = unread > 0 ? `${this.messages.length} 条 · ${unread} 条未读` : `${this.messages.length} 条，全部已读`;
    } catch {
      this.summary = '提醒数据读取失败';
    } finally {
      this.loading = false;
    }
  }

  private kindColor(kind: string): string {
    if (kind === MessageKind.MISSED || kind === MessageKind.EXPIRY) {
      return '#B44A43';
    }
    if (kind === MessageKind.PENDING || kind === MessageKind.REVIEW) {
      return '#A5670B';
    }
    if (kind === MessageKind.STOCK) {
      return '#0F766E';
    }
    return kind === MessageKind.REPORT ? '#0E7490' : '#287451';
  }

  private kindBackground(kind: string): string {
    if (kind === MessageKind.MISSED || kind === MessageKind.EXPIRY) {
      return '#FBE9E7';
    }
    if (kind === MessageKind.PENDING || kind === MessageKind.REVIEW) {
      return '#FBF1DE';
    }
    if (kind === MessageKind.STOCK) {
      return '#DFF4F0';
    }
    return kind === MessageKind.REPORT ? '#DFF4F8' : '#EAF4ED';
  }

  private markRead(message: AppMessage): void {
    if (message.read) {
      return;
    }
    MedicineRepository.markMessageRead(this.context, message.id).then(() => this.load());
  }

  private markAll(): void {
    MedicineRepository.markAllRead(this.context).then((count: number) => {
      this.load();
      promptAction.showToast({ message: count > 0 ? `已标记 ${count} 条为已读` : '没有未读消息' });
    }).catch(() => promptAction.showToast({ message: '操作失败，请重试' }));
  }

  private removeOne(message: AppMessage): void {
    MedicineRepository.removeMessage(this.context, message.id).then(() => this.load())
      .catch(() => promptAction.showToast({ message: '删除失败，请重试' }));
  }

  private clearAll(): void {
    if (this.messages.length === 0) {
      promptAction.showToast({ message: '消息列表已经是空的' });
      return;
    }
    AlertDialog.show({
      title: '清空全部提醒？',
      message: '所有站内提醒记录将从本机删除，药品与盘点数据不受影响。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '清空', fontColor: '#B44A43', action: () => {
          MedicineRepository.clearMessages(this.context).then((count: number) => {
            this.kind = MessageKind.ALL;
            this.load();
            promptAction.showToast({ message: `已清空 ${count} 条提醒` });
          }).catch(() => promptAction.showToast({ message: '清空失败，请重试' }));
        }
      }
    });
  }

  build() {
    Column({ space: 14 }) {
      Row({ space: 10 }) {
        Text('‹').fontSize(26).fontColor('#287451').onClick(() => router.back())
        Column({ space: 3 }) {
          Text('消息中心').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#16251F')
          Text(this.summary).fontSize(12).fontColor('#718078')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text('全部已读').fontSize(12).fontColor('#287451').backgroundColor('#EAF4ED')
          .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(10)
          .onClick(() => this.markAll())
      }.width('100%')

      Column({ space: 8 }) {
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.kinds, (option: string) => {
              Text(option).fontSize(13)
                .fontColor(this.kind === option ? '#FFFFFF' : '#52635A')
                .backgroundColor(this.kind === option ? '#287451' : '#F1F5F1')
                .padding({ left: 14, right: 14, top: 8, bottom: 8 }).borderRadius(18)
                .onClick(() => {
                  this.kind = option;
                  this.load();
                })
            }, (option: string) => option)
          }
        }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')

        Text('提醒在每次打开应用时按本机数据生成，不读取位置、不联网上传。')
          .fontSize(11).fontColor('#93A098').width('100%')
      }.padding(16).width('100%').backgroundColor('#FFFFFF').borderRadius(18)

      if (this.loading) {
        Text('正在加载…').fontSize(14).fontColor('#718078').width('100%').padding({ top: 30, bottom: 30 })
      } else if (this.messages.length === 0) {
        Column({ space: 8 }) {
          Text('✓').fontSize(28).fontColor('#8DB5A0')
          Text('这个分类下没有提醒').fontSize(14).fontColor('#718078')
          Text('登记药品并设置服用时段后，打开应用会生成提醒').fontSize(12).fontColor('#9AA69F')
        }.width('100%').padding({ top: 30, bottom: 30 }).backgroundColor('#FFFFFF').borderRadius(18)
      } else {
        List({ space: 10 }) {
          ForEach(this.messages, (message: AppMessage) => {
            ListItem() {
              Column({ space: 8 }) {
                Row({ space: 8 }) {
                  Text(message.kind).fontSize(10).fontColor(this.kindColor(message.kind))
                    .backgroundColor(this.kindBackground(message.kind))
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
                  if (!message.read) {
                    Text('未读').fontSize(10).fontColor('#B44A43').backgroundColor('#FBE9E7')
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
                  }
                  Blank()
                  Text(message.createdAt).fontSize(11).fontColor('#93A098')
                }.width('100%')

                Text(message.title).fontSize(15).fontWeight(FontWeight.Medium)
                  .fontColor(message.read ? '#7D8982' : '#1D2B24').width('100%')
                if (message.body.length > 0) {
                  Text(message.body).fontSize(12).fontColor('#718078').width('100%')
                }

                Row({ space: 14 }) {
                  Blank()
                  if (!message.read) {
                    Text('标记已读').fontSize(12).fontColor('#287451').onClick(() => this.markRead(message))
                  }
                  Text('删除').fontSize(12).fontColor('#B44A43').onClick(() => this.removeOne(message))
                }.width('100%')
              }.width('100%').padding(14).backgroundColor('#FFFFFF').borderRadius(16)
              .onClick(() => this.markRead(message))
            }
          }, (message: AppMessage) => `${message.id}_${message.read}`)
        }.width('100%').layoutWeight(1).scrollBar(BarState.Off)
      }

      Row({ space: 10 }) {
        Button('清空提醒记录').height(44).layoutWeight(1).backgroundColor('#FBE9E7').fontColor('#B44A43')
          .fontSize(14).borderRadius(13).onClick(() => this.clearAll())
      }.width('100%')
    }.padding({ left: 18, right: 18, top: 20, bottom: 18 }).width('100%').height('100%')
     .backgroundColor('#F1F5F1')
  }
}
