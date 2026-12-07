import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { AppDate, CategoryFilter, ExpiryFilter, MemberFilter, MessageKind, ReviewFilter } from '../common/AppUtils';

export interface Medicine {
  id: number;
  name: string;
  category: string;
  expiryMonth: string;
  quantity: number;
  notes: string;
  imageUri: string;
  memberName: string;
  reviewStatus: string;
  doseSlots: string;
  registeredMonth: string;
}

export interface NameCount {
  name: string;
  count: number;
}

export interface ReportDay {
  day: number;
  planned: number;
  taken: number;
}

export interface MonthReport {
  month: string;
  registered: number;
  expiring: number;
  takenTotal: number;
  activeDays: number;
  fullDays: number;
  missedDays: number;
  days: ReportDay[];
  memberShares: NameCount[];
  categoryShares: NameCount[];
}

export interface DosePlan {
  medicineId: number;
  name: string;
  memberName: string;
  slot: string;
  taken: boolean;
}

export interface AppMessage {
  id: number;
  kind: string;
  title: string;
  body: string;
  createdAt: string;
  read: boolean;
}

export interface HomeSummary {
  total: number;
  expired: number;
  thisMonth: number;
  pendingReview: number;
  todayPlan: number;
  todayTaken: number;
  unread: number;
  memberCount: number;
}

export interface Member {
  id: number;
  name: string;
  note: string;
}

export interface MemberStat {
  id: number;
  name: string;
  note: string;
  total: number;
  expired: number;
  pending: number;
}

export interface MedicineStats {
  total: number;
  expired: number;
  thisMonth: number;
  pendingReview: number;
}

export class MedicineQuery {
  keyword: string = '';
  expiry: string = ExpiryFilter.ALL;
  member: string = MemberFilter.ALL;
  category: string = CategoryFilter.ALL;
  review: string = ReviewFilter.ALL;
}

const MEDICINE_TABLE = 'medicine';
const MEMBER_TABLE = 'member';
const DOSE_TABLE = 'dose_log';
const MESSAGE_TABLE = 'app_message';

const CREATE_MEDICINE_SQL = `CREATE TABLE IF NOT EXISTS ${MEDICINE_TABLE} (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT '',
  expiry_month TEXT NOT NULL,
  quantity INTEGER NOT NULL DEFAULT 1,
  notes TEXT NOT NULL DEFAULT '',
  image_uri TEXT NOT NULL DEFAULT '',
  member_name_snapshot TEXT NOT NULL DEFAULT '',
  review_status TEXT NOT NULL DEFAULT '待核查',
  dose_slots TEXT NOT NULL DEFAULT '',
  registered_month TEXT NOT NULL DEFAULT ''
)`;

const CREATE_MEMBER_SQL = `CREATE TABLE IF NOT EXISTS ${MEMBER_TABLE} (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  note TEXT NOT NULL DEFAULT ''
)`;

const CREATE_DOSE_SQL = `CREATE TABLE IF NOT EXISTS ${DOSE_TABLE} (
  medicine_id INTEGER NOT NULL,
  log_day TEXT NOT NULL,
  slot TEXT NOT NULL,
  taken INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (medicine_id, log_day, slot)
)`;

const CREATE_MESSAGE_SQL = `CREATE TABLE IF NOT EXISTS ${MESSAGE_TABLE} (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL,
  title TEXT NOT NULL,
  body TEXT NOT NULL DEFAULT '',
  dedup_key TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL,
  is_read INTEGER NOT NULL DEFAULT 0
)`;

const COLUMNS: string[] = ['id', 'name', 'category', 'expiry_month', 'quantity', 'notes',
  'image_uri', 'member_name_snapshot', 'review_status', 'dose_slots', 'registered_month'];

export class MedicineRepository {
  private static store: relationalStore.RdbStore | null = null;
  private static opening: Promise<relationalStore.RdbStore> | null = null;

  static async initialize(context: common.UIAbilityContext): Promise<void> {
    await MedicineRepository.getStore(context);
  }

  private static async getStore(context: common.UIAbilityContext): Promise<relationalStore.RdbStore> {
    if (MedicineRepository.store) {
      return MedicineRepository.store;
    }
    if (!MedicineRepository.opening) {
      MedicineRepository.opening = relationalStore.getRdbStore(context, {
        name: 'family_medicine.db', securityLevel: relationalStore.SecurityLevel.S1
      }).then(async (store: relationalStore.RdbStore) => {
        await store.executeSql(CREATE_MEDICINE_SQL);
        await store.executeSql(CREATE_MEMBER_SQL);
        await store.executeSql(CREATE_DOSE_SQL);
        await store.executeSql(CREATE_MESSAGE_SQL);
        await MedicineRepository.ensureColumn(store, 'image_uri', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'member_name_snapshot', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'review_status', 'TEXT NOT NULL DEFAULT \'待核查\'');
        await MedicineRepository.ensureColumn(store, 'dose_slots', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'registered_month', 'TEXT NOT NULL DEFAULT \'\'');
        await store.executeSql(`UPDATE ${MEDICINE_TABLE} SET registered_month = '${AppDate.currentMonth()}'
          WHERE registered_month = ''`);
        MedicineRepository.store = store;
        return store;
      });
    }
    return MedicineRepository.opening;
  }

  private static async ensureColumn(store: relationalStore.RdbStore, column: string, definition: string): Promise<void> {
    try {
      await store.executeSql(`ALTER TABLE ${MEDICINE_TABLE} ADD COLUMN ${column} ${definition}`);
    } catch {
      // 列已存在：旧版本数据库升级时属于正常情况。
    }
  }

  private static toMedicine(result: relationalStore.ResultSet): Medicine {
    const item: Medicine = {
      id: result.getLong(result.getColumnIndex('id')),
      name: result.getString(result.getColumnIndex('name')),
      category: result.getString(result.getColumnIndex('category')),
      expiryMonth: result.getString(result.getColumnIndex('expiry_month')),
      quantity: result.getLong(result.getColumnIndex('quantity')),
      notes: result.getString(result.getColumnIndex('notes')),
      imageUri: result.getString(result.getColumnIndex('image_uri')),
      memberName: result.getString(result.getColumnIndex('member_name_snapshot')),
      reviewStatus: result.getString(result.getColumnIndex('review_status')),
      doseSlots: result.getString(result.getColumnIndex('dose_slots')),
      registeredMonth: result.getString(result.getColumnIndex('registered_month'))
    };
    return item;
  }

  private static buildPredicates(query: MedicineQuery, ordered: boolean): relationalStore.RdbPredicates {
    const predicates = new relationalStore.RdbPredicates(MEDICINE_TABLE);
    const keyword: string = query.keyword.trim();
    if (keyword.length > 0) {
      predicates.contains('name', keyword);
    }
    const current: string = AppDate.currentMonth();
    if (query.expiry === ExpiryFilter.EXPIRED) {
      predicates.lessThan('expiry_month', current);
    } else if (query.expiry === ExpiryFilter.THIS_MONTH) {
      predicates.equalTo('expiry_month', current);
    } else if (query.expiry === ExpiryFilter.VALID) {
      predicates.greaterThan('expiry_month', current);
    }
    if (query.member === MemberFilter.COMMON) {
      predicates.equalTo('member_name_snapshot', '');
    } else if (query.member !== MemberFilter.ALL && query.member.length > 0) {
      predicates.equalTo('member_name_snapshot', query.member);
    }
    if (query.category === CategoryFilter.NONE) {
      predicates.equalTo('category', '');
    } else if (query.category !== CategoryFilter.ALL && query.category.length > 0) {
      predicates.equalTo('category', query.category);
    }
    if (query.review === ReviewFilter.EXPIRED) {
      predicates.lessThan('expiry_month', current);
    } else if (query.review !== ReviewFilter.ALL && query.review.length > 0) {
      predicates.equalTo('review_status', query.review);
    }
    if (ordered) {
      predicates.orderByAsc('expiry_month');
    }
    return predicates;
  }

  static async list(context: common.UIAbilityContext, query: MedicineQuery = new MedicineQuery()): Promise<Medicine[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.query(MedicineRepository.buildPredicates(query, true), COLUMNS);
    const items: Medicine[] = [];
    try {
      while (result.goToNextRow()) {
        items.push(MedicineRepository.toMedicine(result));
      }
    } finally {
      result.close();
    }
    return items;
  }

  static async get(context: common.UIAbilityContext, id: number): Promise<Medicine | null> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.query(new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', id), COLUMNS);
    let item: Medicine | null = null;
    try {
      if (result.goToFirstRow()) {
        item = MedicineRepository.toMedicine(result);
      }
    } finally {
      result.close();
    }
    return item;
  }

  static async save(context: common.UIAbilityContext, item: Medicine): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = {
      name: item.name.trim(),
      category: item.category.trim(),
      expiry_month: item.expiryMonth,
      quantity: item.quantity,
      notes: item.notes.trim(),
      image_uri: item.imageUri,
      member_name_snapshot: item.memberName,
      review_status: item.reviewStatus.length > 0 ? item.reviewStatus : ReviewFilter.PENDING,
      dose_slots: item.doseSlots
    };
    if (item.id > 0) {
      await store.update(values, new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', item.id));
      return item.id;
    }
    values['registered_month'] = AppDate.currentMonth();
    const rowId: number = await store.insert(MEDICINE_TABLE, values);
    return rowId;
  }

  static async setReviewStatus(context: common.UIAbilityContext, id: number, status: string): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = { review_status: status };
    await store.update(values, new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', id));
  }

  static async checkByIds(context: common.UIAbilityContext, ids: number[]): Promise<number> {
    let updated: number = 0;
    for (let i = 0; i < ids.length; i += 1) {
      await MedicineRepository.setReviewStatus(context, ids[i], ReviewFilter.CHECKED);
      updated += 1;
    }
    return updated;
  }

  static async remove(context: common.UIAbilityContext, id: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    await store.delete(new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', id));
    await store.delete(new relationalStore.RdbPredicates(DOSE_TABLE).equalTo('medicine_id', id));
  }

  static async countByName(context: common.UIAbilityContext, name: string, excludeId: number): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const predicates = new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('name', name.trim());
    if (excludeId > 0) {
      predicates.notEqualTo('id', excludeId);
    }
    const result = await store.query(predicates, ['id']);
    let count: number = 0;
    try {
      while (result.goToNextRow()) {
        count += 1;
      }
    } finally {
      result.close();
    }
    return count;
  }

  static async stats(context: common.UIAbilityContext): Promise<MedicineStats> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.query(new relationalStore.RdbPredicates(MEDICINE_TABLE),
      ['expiry_month', 'review_status']);
    const current: string = AppDate.currentMonth();
    const stats: MedicineStats = { total: 0, expired: 0, thisMonth: 0, pendingReview: 0 };
    try {
      while (result.goToNextRow()) {
        stats.total += 1;
        const expiry: string = result.getString(result.getColumnIndex('expiry_month'));
        if (expiry < current) {
          stats.expired += 1;
        } else if (expiry === current) {
          stats.thisMonth += 1;
        }
        if (result.getString(result.getColumnIndex('review_status')) === ReviewFilter.PENDING) {
          stats.pendingReview += 1;
        }
      }
    } finally {
      result.close();
    }
    return stats;
  }

  static async categories(context: common.UIAbilityContext): Promise<string[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.querySql(`SELECT DISTINCT category FROM ${MEDICINE_TABLE} ORDER BY category`);
    const list: string[] = [];
    try {
      while (result.goToNextRow()) {
        list.push(result.getString(0));
      }
    } finally {
      result.close();
    }
    return list;
  }

  static async listMembers(context: common.UIAbilityContext): Promise<Member[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.query(new relationalStore.RdbPredicates(MEMBER_TABLE).orderByAsc('id'),
      ['id', 'name', 'note']);
    const members: Member[] = [];
    try {
      while (result.goToNextRow()) {
        const member: Member = {
          id: result.getLong(result.getColumnIndex('id')),
          name: result.getString(result.getColumnIndex('name')),
          note: result.getString(result.getColumnIndex('note'))
        };
        members.push(member);
      }
    } finally {
      result.close();
    }
    return members;
  }

  static async memberStats(context: common.UIAbilityContext): Promise<MemberStat[]> {
    const members: Member[] = await MedicineRepository.listMembers(context);
    const all: Medicine[] = await MedicineRepository.list(context, new MedicineQuery());
    const current: string = AppDate.currentMonth();
    const stats: MemberStat[] = [];
    for (let i = 0; i < members.length; i += 1) {
      const member: Member = members[i];
      let total: number = 0;
      let expired: number = 0;
      let pending: number = 0;
      for (let j = 0; j < all.length; j += 1) {
        if (all[j].memberName !== member.name) {
          continue;
        }
        total += 1;
        if (all[j].expiryMonth < current) {
          expired += 1;
        }
        if (all[j].reviewStatus === ReviewFilter.PENDING) {
          pending += 1;
        }
      }
      const stat: MemberStat = { id: member.id, name: member.name, note: member.note,
        total: total, expired: expired, pending: pending };
      stats.push(stat);
    }
    let commonTotal: number = 0;
    let commonExpired: number = 0;
    let commonPending: number = 0;
    for (let k = 0; k < all.length; k += 1) {
      if (all[k].memberName.length > 0) {
        continue;
      }
      commonTotal += 1;
      if (all[k].expiryMonth < current) {
        commonExpired += 1;
      }
      if (all[k].reviewStatus === ReviewFilter.PENDING) {
        commonPending += 1;
      }
    }
    const commonStat: MemberStat = { id: 0, name: MemberFilter.COMMON, note: '全家共用的常备药品',
      total: commonTotal, expired: commonExpired, pending: commonPending };
    stats.unshift(commonStat);
    return stats;
  }

  static async addMember(context: common.UIAbilityContext, name: string, note: string): Promise<boolean> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const trimmed: string = name.trim();
    if (trimmed.length === 0) {
      return false;
    }
    const exists: Member[] = await MedicineRepository.listMembers(context);
    for (let i = 0; i < exists.length; i += 1) {
      if (exists[i].name === trimmed) {
        return false;
      }
    }
    const values: relationalStore.ValuesBucket = { name: trimmed, note: note.trim() };
    await store.insert(MEMBER_TABLE, values);
    return true;
  }

  static async renameMember(context: common.UIAbilityContext, id: number, name: string): Promise<boolean> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const members: Member[] = await MedicineRepository.listMembers(context);
    let oldName: string = '';
    for (let i = 0; i < members.length; i += 1) {
      if (members[i].id === id) {
        oldName = members[i].name;
      }
    }
    if (oldName.length === 0) {
      return false;
    }
    const values: relationalStore.ValuesBucket = { name: name.trim() };
    await store.update(values, new relationalStore.RdbPredicates(MEMBER_TABLE).equalTo('id', id));
    const snapshot: relationalStore.ValuesBucket = { member_name_snapshot: name.trim() };
    await store.update(snapshot,
      new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('member_name_snapshot', oldName));
    return true;
  }

  static async removeMember(context: common.UIAbilityContext, id: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    await store.delete(new relationalStore.RdbPredicates(MEMBER_TABLE).equalTo('id', id));
  }

  private static nowStamp(): string {
    const now: Date = new Date();
    const h: string = now.getHours() < 10 ? '0' + now.getHours() : `${now.getHours()}`;
    const m: string = now.getMinutes() < 10 ? '0' + now.getMinutes() : `${now.getMinutes()}`;
    return `${AppDate.currentDay()} ${h}:${m}`;
  }

  private static async takenSet(store: relationalStore.RdbStore, day: string): Promise<Set<string>> {
    const result = await store.query(new relationalStore.RdbPredicates(DOSE_TABLE)
      .equalTo('log_day', day).equalTo('taken', 1), ['medicine_id', 'slot']);
    const keys = new Set<string>();
    try {
      while (result.goToNextRow()) {
        keys.add(`${result.getLong(result.getColumnIndex('medicine_id'))}|${result.getString(result.getColumnIndex('slot'))}`);
      }
    } finally {
      result.close();
    }
    return keys;
  }

  static async dayPlan(context: common.UIAbilityContext, day: string): Promise<DosePlan[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const items: Medicine[] = await MedicineRepository.list(context, new MedicineQuery());
    const taken = await MedicineRepository.takenSet(store, day);
    const current: string = AppDate.currentMonth();
    const plans: DosePlan[] = [];
    for (let i = 0; i < items.length; i += 1) {
      const item: Medicine = items[i];
      if (item.expiryMonth < current) {
        continue;
      }
      const slots: string[] = AppDate.splitSlots(item.doseSlots);
      for (let j = 0; j < slots.length; j += 1) {
        const plan: DosePlan = {
          medicineId: item.id, name: item.name, memberName: item.memberName, slot: slots[j],
          taken: taken.has(`${item.id}|${slots[j]}`)
        };
        plans.push(plan);
      }
    }
    return plans;
  }

  static async setDoseTaken(context: common.UIAbilityContext, medicineId: number, day: string,
    slot: string, taken: boolean): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = {
      medicine_id: medicineId, log_day: day, slot: slot, taken: taken ? 1 : 0
    };
    const rows = await store.update(values, new relationalStore.RdbPredicates(DOSE_TABLE)
      .equalTo('medicine_id', medicineId).equalTo('log_day', day).equalTo('slot', slot));
    if (rows === 0) {
      await store.insert(DOSE_TABLE, values);
    }
  }

  static async clearMedicineLogs(context: common.UIAbilityContext, medicineId: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    await store.delete(new relationalStore.RdbPredicates(DOSE_TABLE).equalTo('medicine_id', medicineId));
  }

  private static async pushMessage(store: relationalStore.RdbStore, kind: string, title: string,
    body: string, dedupKey: string, force: boolean): Promise<number> {
    if (!force) {
      const exist = await store.query(new relationalStore.RdbPredicates(MESSAGE_TABLE)
        .equalTo('dedup_key', dedupKey), ['id']);
      let found: boolean = false;
      try {
        found = exist.goToFirstRow();
      } finally {
        exist.close();
      }
      if (found) {
        return 0;
      }
    }
    const values: relationalStore.ValuesBucket = {
      kind: kind, title: title, body: body, dedup_key: dedupKey,
      created_at: MedicineRepository.nowStamp(), is_read: 0
    };
    await store.insert(MESSAGE_TABLE, values);
    return 1;
  }

  static async generateReminders(context: common.UIAbilityContext): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const items: Medicine[] = await MedicineRepository.list(context, new MedicineQuery());
    const current: string = AppDate.currentMonth();
    const today: string = AppDate.currentDay();
    const todayPlan: DosePlan[] = await MedicineRepository.dayPlan(context, today);
    let created: number = 0;
    for (let i = 0; i < todayPlan.length; i += 1) {
      const plan: DosePlan = todayPlan[i];
      if (plan.taken) {
        continue;
      }
      created += await MedicineRepository.pushMessage(store, MessageKind.PENDING,
        `${plan.name} ${plan.slot}未记录`,
        `归属：${plan.memberName.length > 0 ? plan.memberName : '通用药'} · 可在首页今日用药中打卡`,
        `dose_${plan.medicineId}_${today}_${plan.slot}`, false);
    }
    const yesterday: string = AppDate.dayOffset(-1);
    const missedPlan: DosePlan[] = await MedicineRepository.dayPlan(context, yesterday);
    for (let i = 0; i < missedPlan.length; i += 1) {
      const plan: DosePlan = missedPlan[i];
      if (plan.taken) {
        continue;
      }
      created += await MedicineRepository.pushMessage(store, MessageKind.MISSED,
        `昨天 ${plan.slot}的「${plan.name}」未打卡`,
        '漏打卡只做记录提醒，不判断是否需要补服。', `missed_${plan.medicineId}_${yesterday}_${plan.slot}`, false);
    }
    for (let i = 0; i < items.length; i += 1) {
      const item: Medicine = items[i];
      if (item.expiryMonth < current) {
        created += await MedicineRepository.pushMessage(store, MessageKind.EXPIRY,
          `「${item.name}」有效期已过`, `有效期月份 ${item.expiryMonth} · 建议核对实物后处理记录`,
          `expired_${item.id}_${item.expiryMonth}`, false);
      } else if (item.expiryMonth === current) {
        created += await MedicineRepository.pushMessage(store, MessageKind.EXPIRY,
          `「${item.name}」本月到期`, `有效期月份 ${item.expiryMonth} · 请在盘点页核查实物`,
          `thismonth_${item.id}_${item.expiryMonth}`, false);
      }
      if (item.reviewStatus === ReviewFilter.PENDING) {
        created += await MedicineRepository.pushMessage(store, MessageKind.REVIEW,
          `「${item.name}」待核查`, '盘点状态仅记录是否核查过，不判断能否继续使用。',
          `pending_${item.id}`, false);
      }
    }
    const lastMonth: string = AppDate.offsetMonth(-1);
    const report: MonthReport = await MedicineRepository.monthReport(context, lastMonth);
    if (report.takenTotal + report.registered + report.expiring > 0) {
      const label: string = `${Number.parseInt(lastMonth.split('-')[1], 10)} 月`;
      created += await MedicineRepository.pushMessage(store, MessageKind.REPORT,
        `${label}药箱报告已生成`,
        `登记 ${report.registered} 种 · 到期 ${report.expiring} 种 · 打卡 ${report.takenTotal} 次，可在底部「分析报告」查看`,
        `report_${lastMonth}`, false);
    }
    return created;
  }

  private static toMessage(result: relationalStore.ResultSet): AppMessage {
    const message: AppMessage = {
      id: result.getLong(result.getColumnIndex('id')),
      kind: result.getString(result.getColumnIndex('kind')),
      title: result.getString(result.getColumnIndex('title')),
      body: result.getString(result.getColumnIndex('body')),
      createdAt: result.getString(result.getColumnIndex('created_at')),
      read: result.getLong(result.getColumnIndex('is_read')) === 1
    };
    return message;
  }

  private static readonly MESSAGE_COLUMNS: string[] = ['id', 'kind', 'title', 'body', 'created_at', 'is_read'];

  static async listMessages(context: common.UIAbilityContext, kind: string = MessageKind.ALL): Promise<AppMessage[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const predicates = new relationalStore.RdbPredicates(MESSAGE_TABLE);
    if (kind !== MessageKind.ALL) {
      predicates.equalTo('kind', kind);
    }
    predicates.orderByDesc('id');
    const result = await store.query(predicates, MedicineRepository.MESSAGE_COLUMNS);
    const list: AppMessage[] = [];
    try {
      while (result.goToNextRow()) {
        list.push(MedicineRepository.toMessage(result));
      }
    } finally {
      result.close();
    }
    return list;
  }

  static async unreadCount(context: common.UIAbilityContext): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.query(new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('is_read', 0), ['id']);
    let count: number = 0;
    try {
      while (result.goToNextRow()) {
        count += 1;
      }
    } finally {
      result.close();
    }
    return count;
  }

  static async markMessageRead(context: common.UIAbilityContext, id: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = { is_read: 1 };
    await store.update(values, new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('id', id));
  }

  static async markAllRead(context: common.UIAbilityContext): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = { is_read: 1 };
    return await store.update(values, new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('is_read', 0));
  }

  static async removeMessage(context: common.UIAbilityContext, id: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    await store.delete(new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('id', id));
  }

  static async clearMessages(context: common.UIAbilityContext): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    return await store.delete(new relationalStore.RdbPredicates(MESSAGE_TABLE));
  }

  static async homeSummary(context: common.UIAbilityContext): Promise<HomeSummary> {
    const stats: MedicineStats = await MedicineRepository.stats(context);
    const today: string = AppDate.currentDay();
    const plan: DosePlan[] = await MedicineRepository.dayPlan(context, today);
    let taken: number = 0;
    for (let i = 0; i < plan.length; i += 1) {
      if (plan[i].taken) {
        taken += 1;
      }
    }
    const members: Member[] = await MedicineRepository.listMembers(context);
    const summary: HomeSummary = {
      total: stats.total, expired: stats.expired, thisMonth: stats.thisMonth,
      pendingReview: stats.pendingReview, todayPlan: plan.length, todayTaken: taken,
      unread: await MedicineRepository.unreadCount(context), memberCount: members.length
    };
    return summary;
  }

  private static daysInMonth(month: string): number {
    const parts: string[] = month.split('-');
    const year: number = Number.parseInt(parts[0], 10);
    const mon: number = Number.parseInt(parts[1], 10);
    return new Date(year, mon, 0).getDate();
  }

  private static sharesOf(items: Medicine[], byMember: boolean): NameCount[] {
    const names: string[] = [];
    const counts: number[] = [];
    for (let i = 0; i < items.length; i += 1) {
      const raw: string = byMember ? items[i].memberName : items[i].category;
      const label: string = raw.length > 0 ? raw : (byMember ? '通用药' : '未分类');
      const index: number = names.indexOf(label);
      if (index >= 0) {
        counts[index] += 1;
      } else {
        names.push(label);
        counts.push(1);
      }
    }
    const pairs: NameCount[] = [];
    for (let i = 0; i < names.length; i += 1) {
      const pair: NameCount = { name: names[i], count: counts[i] };
      pairs.push(pair);
    }
    pairs.sort((a: NameCount, b: NameCount) => b.count - a.count);
    return pairs.slice(0, 5);
  }

  static async monthReport(context: common.UIAbilityContext, month: string): Promise<MonthReport> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const items: Medicine[] = await MedicineRepository.list(context, new MedicineQuery());
    let registered: number = 0;
    let expiring: number = 0;
    let plannedEach: number = 0;
    for (let i = 0; i < items.length; i += 1) {
      if (items[i].registeredMonth === month) {
        registered += 1;
      }
      if (items[i].expiryMonth === month) {
        expiring += 1;
      }
      if (items[i].expiryMonth >= month) {
        plannedEach += AppDate.splitSlots(items[i].doseSlots).length;
      }
    }
    const dayTotal: number = MedicineRepository.daysInMonth(month);
    const takenByDay: number[] = [];
    for (let d = 0; d <= dayTotal; d += 1) {
      takenByDay.push(0);
    }
    const result = await store.query(new relationalStore.RdbPredicates(DOSE_TABLE)
      .like('log_day', month + '%').equalTo('taken', 1), ['log_day']);
    try {
      while (result.goToNextRow()) {
        const day: string = result.getString(result.getColumnIndex('log_day'));
        const parts: string[] = day.split('-');
        const num: number = Number.parseInt(parts[2], 10);
        if (num >= 1 && num <= dayTotal) {
          takenByDay[num] += 1;
        }
      }
    } finally {
      result.close();
    }
    const capDay: number = month === AppDate.currentMonth() ? new Date().getDate() : dayTotal;
    const days: ReportDay[] = [];
    let takenTotal: number = 0;
    let activeDays: number = 0;
    let fullDays: number = 0;
    let missedDays: number = 0;
    for (let d = 1; d <= dayTotal; d += 1) {
      const taken: number = takenByDay[d];
      takenTotal += taken;
      if (taken > 0) {
        activeDays += 1;
      }
      if (plannedEach > 0 && d <= capDay) {
        if (taken >= plannedEach) {
          fullDays += 1;
        } else {
          missedDays += 1;
        }
      }
      const cell: ReportDay = { day: d,
        planned: (plannedEach > 0 && d <= capDay) ? plannedEach : 0, taken: taken };
      days.push(cell);
    }
    const report: MonthReport = {
      month: month, registered: registered, expiring: expiring, takenTotal: takenTotal,
      activeDays: activeDays, fullDays: fullDays, missedDays: missedDays, days: days,
      memberShares: MedicineRepository.sharesOf(items, true),
      categoryShares: MedicineRepository.sharesOf(items, false)
    };
    return report;
  }
}
