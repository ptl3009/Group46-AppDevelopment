export class ExpiryFilter {
  static readonly ALL: string = '全部效期';
  static readonly EXPIRED: string = '已过期';
  static readonly THIS_MONTH: string = '本月到期';
  static readonly VALID: string = '未到期';
}

export class MemberFilter {
  static readonly ALL: string = '全部成员';
  static readonly COMMON: string = '通用药';
}

export class CategoryFilter {
  static readonly ALL: string = '全部分类';
  static readonly NONE: string = '未分类';
}

export class ReviewFilter {
  static readonly ALL: string = '全部状态';
  static readonly PENDING: string = '待核查';
  static readonly CHECKED: string = '已检查';
  static readonly EXPIRED: string = '已过期';
}

export class ReviewDisplay {
  static of(expiryMonth: string, reviewStatus: string): string {
    return AppDate.diffMonths(expiryMonth) < 0 ? ReviewFilter.EXPIRED : reviewStatus;
  }

  static color(status: string): string {
    if (status === ReviewFilter.EXPIRED) {
      return '#B44A43';
    }
    if (status === ReviewFilter.CHECKED) {
      return '#16A34A';
    }
    return '#EA580C';
  }

  static background(status: string): string {
    if (status === ReviewFilter.EXPIRED) {
      return '#FBE9E7';
    }
    if (status === ReviewFilter.CHECKED) {
      return '#E7F8EE';
    }
    return '#FFEDD5';
  }

  static icon(status: string): string {
    if (status === ReviewFilter.CHECKED) {
      return '✓';
    }
    return '●';
  }
}

export class Presets {
  static readonly CATEGORIES: string[] = ['常用药', '外用药', '内服药', '儿童药', '慢病药', '保健品', '急救'];
}

export class CategoryIcons {
  static readonly MEDICINE_ICONS: Resource[] = [
    $r('app.media.medicineIcon_1'),
    $r('app.media.medicineIcon_2'),
    $r('app.media.medicineIcon_3'),
    $r('app.media.medicineIcon_4'),
    $r('app.media.medicineIcon_5'),
    $r('app.media.medicineIcon_6'),
    $r('app.media.medicineIcon_7')
  ];

  static of(category: string): Resource {
    const index: number = Presets.CATEGORIES.indexOf(category);
    return index >= 0 ? CategoryIcons.MEDICINE_ICONS[index] : CategoryIcons.MEDICINE_ICONS[0];
  }
}

export class MemberIcons {
  static readonly LIST: Resource[] = [
    $r('app.media.memberIcon_1'),
    $r('app.media.memberIcon_2'),
    $r('app.media.memberIcon_3'),
    $r('app.media.memberIcon_4'),
    $r('app.media.memberIcon_5')
  ];

  static of(avatar: string): Resource {
    const index: number = Number.parseInt(avatar, 10);
    if (index >= 1 && index <= MemberIcons.LIST.length) {
      return MemberIcons.LIST[index - 1];
    }
    return MemberIcons.LIST[0];
  }
}

export class DoseSlots {
  static readonly ALL: string[] = ['早餐后', '午餐后', '晚餐后', '睡前'];
  private static readonly KEYS: string[] =
    ['早餐前', '早餐后', '午餐前', '午餐后', '晚餐前', '晚餐后', '睡前'];
  private static readonly TIMES: string[] = ['07:30', '08:30', '11:30', '12:30', '17:30', '18:30', '21:30'];

  static isCustom(slot: string): boolean {
    return /^\d{1,2}:\d{2}$/.test(slot);
  }

  static pad(value: number): string {
    return value < 10 ? '0' + value : `${value}`;
  }

  static normalize(slot: string): string {
    const parts: string[] = slot.split(':');
    return `${DoseSlots.pad(Number.parseInt(parts[0], 10))}:${DoseSlots.pad(Number.parseInt(parts[1], 10))}`;
  }

  static isValidTime(value: string): boolean {
    if (!/^\d{1,2}:\d{2}$/.test(value)) {
      return false;
    }
    const parts: string[] = value.split(':');
    const hour: number = Number.parseInt(parts[0], 10);
    const minute: number = Number.parseInt(parts[1], 10);
    return hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59;
  }

  static timeOf(slot: string): string {
    if (DoseSlots.isCustom(slot)) {
      return DoseSlots.normalize(slot);
    }
    const index: number = DoseSlots.KEYS.indexOf(slot);
    return index >= 0 ? DoseSlots.TIMES[index] : '08:00';
  }

  static display(slot: string): string {
    if (DoseSlots.isCustom(slot)) {
      return DoseSlots.normalize(slot);
    }
    return `${slot} ${DoseSlots.timeOf(slot)}`;
  }

  static minuteTotal(slot: string): number {
    return DoseSlots.hourOf(slot) * 60 + DoseSlots.minuteOf(slot);
  }

  static sortByTime(slots: string[]): string[] {
    return slots.slice().sort((a: string, b: string) => DoseSlots.minuteTotal(a) - DoseSlots.minuteTotal(b));
  }

  static hourOf(slot: string): number {
    return Number.parseInt(DoseSlots.timeOf(slot).split(':')[0], 10);
  }

  static minuteOf(slot: string): number {
    return Number.parseInt(DoseSlots.timeOf(slot).split(':')[1], 10);
  }

  static summary(slots: string[]): string {
    if (slots.length === 0) {
      return '';
    }
    const parts: string[] = [];
    for (let i = 0; i < slots.length; i += 1) {
      parts.push(DoseSlots.display(slots[i]));
    }
    return parts.join('、');
  }
}

export interface ReminderSyncResult {
  published: number;
  failed: number;
  skipped: number;
  notifyOpen: boolean;
  channel: string;
  errorText: string;
}

export class MessageKind {
  static readonly ALL: string = '全部消息';
  static readonly PENDING: string = '今日待服';
  static readonly MISSED: string = '漏打卡';
  static readonly DONE: string = '已完成';
  static readonly EXPIRY: string = '效期提醒';
  static readonly REVIEW: string = '盘点提醒';
  static readonly STOCK: string = '库存提醒';
  static readonly REPORT: string = '月度报告';
}

export class GuideRouteParams {
  fromHome: boolean = false;
}

export class MedicineRouteParams {
  id: number = 0;
}

export class AppDate {
  static formatMonth(year: number, month: number): string {
    return month < 10 ? (year + '-0' + month) : (year + '-' + month);
  }

  static currentMonth(): string {
    const now: Date = new Date();
    return AppDate.formatMonth(now.getFullYear(), now.getMonth() + 1);
  }

  static offsetMonth(delta: number): string {
    const now: Date = new Date();
    const index: number = now.getFullYear() * 12 + now.getMonth() + delta;
    const year: number = Math.floor(index / 12);
    const month: number = index % 12 + 1;
    return AppDate.formatMonth(year, month);
  }

  static currentHM(): string {
    const now: Date = new Date();
    const h: number = now.getHours();
    const m: number = now.getMinutes();
    return (h < 10 ? '0' : '') + h + ':' + (m < 10 ? '0' : '') + m;
  }

  static minuteOfDay(): number {
    const now: Date = new Date();
    return now.getHours() * 60 + now.getMinutes();
  }

  static diffMonths(expiryMonth: string): number {
    if (!/^\d{4}-\d{2}$/.test(expiryMonth)) {
      return 0;
    }
    const parts: string[] = expiryMonth.split('-');
    const year: number = Number.parseInt(parts[0], 10);
    const month: number = Number.parseInt(parts[1], 10);
    const now: Date = new Date();
    return (year * 12 + (month - 1)) - (now.getFullYear() * 12 + now.getMonth());
  }

  static statusOf(expiryMonth: string): string {
    const diff: number = AppDate.diffMonths(expiryMonth);
    if (diff < 0) {
      return ExpiryFilter.EXPIRED;
    }
    if (diff === 0) {
      return ExpiryFilter.THIS_MONTH;
    }
    return ExpiryFilter.VALID;
  }

  static statusDetail(expiryMonth: string): string {
    const diff: number = AppDate.diffMonths(expiryMonth);
    if (diff < 0) {
      return '已过期 ' + (-diff) + ' 个月';
    }
    if (diff === 0) {
      return '本月到期';
    }
    if (diff === 1) {
      return '下月到期';
    }
    return '还有 ' + diff + ' 个月';
  }

  static statusColor(status: string): string {
    if (status === ExpiryFilter.EXPIRED) {
      return '#B44A43';
    }
    if (status === ExpiryFilter.THIS_MONTH) {
      return '#A5670B';
    }
    return '#287451';
  }

  static statusBackground(status: string): string {
    if (status === ExpiryFilter.EXPIRED) {
      return '#FBE9E7';
    }
    if (status === ExpiryFilter.THIS_MONTH) {
      return '#FBF1DE';
    }
    return '#EAF4ED';
  }

  static isValidMonth(value: string): boolean {
    return /^\d{4}-(0[1-9]|1[0-2])$/.test(value);
  }

  static formatDay(year: number, month: number, day: number): string {
    const m: string = month < 10 ? '0' + month : `${month}`;
    const d: string = day < 10 ? '0' + day : `${day}`;
    return year + '-' + m + '-' + d;
  }

  static currentDay(): string {
    const now: Date = new Date();
    return AppDate.formatDay(now.getFullYear(), now.getMonth() + 1, now.getDate());
  }

  static dayOffset(delta: number): string {
    const now: Date = new Date();
    const shifted: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate() + delta);
    return AppDate.formatDay(shifted.getFullYear(), shifted.getMonth() + 1, shifted.getDate());
  }

  // 距效期月末还剩的天数；已过期月份返回 -1。
  static daysUntilMonthEnd(month: string): number {
    if (!/^\d{4}-\d{2}$/.test(month)) {
      return -1;
    }
    const parts: string[] = month.split('-');
    const year: number = Number.parseInt(parts[0], 10);
    const mon: number = Number.parseInt(parts[1], 10);
    const end: Date = new Date(year, mon, 0);
    const now: Date = new Date();
    const today: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const diff: number = Math.round((end.getTime() - today.getTime()) / 86400000);
    return diff >= 0 ? diff : -1;
  }

  static dayLabel(day: string): string {
    if (day === AppDate.currentDay()) {
      return '今天';
    }
    if (day === AppDate.dayOffset(-1)) {
      return '昨天';
    }
    return day;
  }

  static greeting(): string {
    const hour: number = new Date().getHours();
    if (hour < 6) {
      return '夜深了';
    }
    if (hour < 11) {
      return '早上好';
    }
    if (hour < 14) {
      return '中午好';
    }
    if (hour < 18) {
      return '下午好';
    }
    return '晚上好';
  }

  static todayLabel(): string {
    const now: Date = new Date();
    const weeks: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    return `${now.getMonth() + 1} 月 ${now.getDate()} 日 · ${weeks[now.getDay()]}`;
  }

  static splitSlots(value: string): string[] {
    if (value.length === 0) {
      return [];
    }
    return value.split(',');
  }
}
