import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { AppDate, CategoryFilter, DoseSlots, ExpiryFilter, MemberFilter, MessageKind, ReviewFilter } from '../common/AppUtils';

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
  unitSize: number;
  remaining: number;
  doseSize: number;
  slotsSince: string;
}

export interface StockWatch {
  low: string[];
  slowUse: string[];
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

export interface LedgerItem {
  id: number;
  name: string;
  memberName: string;
  category: string;
  expiryMonth: string;
  quantity: number;
  reviewStatus: string;
  events: string[];
}

export interface MonthLedger {
  month: string;
  onHand: number;
  checked: number;
  added: number;
  removed: number;
  expiring: number;
  stagnant: number;
  changes: LedgerItem[];
  onHandItems: LedgerItem[];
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
  avatar: string;
}

export interface MemberStat {
  id: number;
  name: string;
  note: string;
  avatar: string;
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

// 桌面卡片展示项：合并同一药品的多个时段
export interface TodayMedItem {
  name: string;
  time: string;
  // 打卡所需的原始键值。每条只代表一个时段，slots 为单个时段名。
  medicineId: number;
  slots: string;
  // 该时段是否已打卡。卡片据此显示实心勾/空心圈。
  done: boolean;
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
// 桌面卡片登记表：存于数据库而非 preferences，保证卡片扩展进程与应用主进程跨进程实时共享。
const CARD_FORM_TABLE = 'card_form';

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
  registered_month TEXT NOT NULL DEFAULT '',
  registered_day TEXT NOT NULL DEFAULT '',
  archived INTEGER NOT NULL DEFAULT 0,
  archived_day TEXT NOT NULL DEFAULT '',
  unit_size INTEGER NOT NULL DEFAULT 0,
  remaining INTEGER NOT NULL DEFAULT -1,
  dose_size INTEGER NOT NULL DEFAULT 1,
  slots_since TEXT NOT NULL DEFAULT ''
)`;

const CREATE_MEMBER_SQL = `CREATE TABLE IF NOT EXISTS ${MEMBER_TABLE} (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  note TEXT NOT NULL DEFAULT '',
  avatar TEXT NOT NULL DEFAULT ''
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

const CREATE_CARD_FORM_SQL = `CREATE TABLE IF NOT EXISTS ${CARD_FORM_TABLE} (
  form_id TEXT PRIMARY KEY,
  created_at TEXT NOT NULL
)`;

const COLUMNS: string[] = ['id', 'name', 'category', 'expiry_month', 'quantity', 'notes',
  'image_uri', 'member_name_snapshot', 'review_status', 'dose_slots', 'registered_month',
  'unit_size', 'remaining', 'dose_size', 'slots_since'];

export class MedicineRepository {
  private static store: relationalStore.RdbStore | null = null;
  private static opening: Promise<relationalStore.RdbStore> | null = null;

  static async initialize(context: common.Context): Promise<void> {
    await MedicineRepository.getStore(context);
  }

  // ===== 桌面卡片 formId 登记（存数据库，跨进程共享）=====
  // 卡片扩展进程 addFormId 写入，应用主进程 pushToday 读取，
  // 用数据库而非 preferences，避免各进程内存缓存不一致导致推送落空。
  static async addCardForm(context: common.Context, formId: string): Promise<void> {
    try {
      const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
      const values: relationalStore.ValuesBucket = {
        'form_id': formId,
        'created_at': AppDate.currentDay()
      };
      await store.insert(CARD_FORM_TABLE, values, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
    } catch (e) {
      console.error('>>> 【卡片ID登记失败】:', JSON.stringify(e));
    }
  }

  static async removeCardForm(context: common.Context, formId: string): Promise<void> {
    try {
      const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
      await store.delete(new relationalStore.RdbPredicates(CARD_FORM_TABLE).equalTo('form_id', formId));
    } catch (e) {
      console.error('>>> 【卡片ID清理失败】:', JSON.stringify(e));
    }
  }

  static async listCardForms(context: common.Context): Promise<string[]> {
    try {
      const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
      const result = await store.query(new relationalStore.RdbPredicates(CARD_FORM_TABLE), ['form_id']);
      const ids: string[] = [];
      while (result.goToNextRow()) {
        ids.push(result.getString(result.getColumnIndex('form_id')));
      }
      result.close();
      return ids;
    } catch (e) {
      console.error('>>> 【卡片ID读取失败】:', JSON.stringify(e));
      return [];
    }
  }

  // 用药计划统一排序入口：按服药时段从早到晚。
  // 首页「今日用药」与桌面卡片必须共用此规则，否则同一份 dayPlan 在两处顺序不一致
  // （dayPlan 原始顺序是按药品分组、同一药品的多个时段挨在一起）。
  // 相等时刻（如都设 08:30）用稳定排序保留药品登记顺序，两边表现完全一致。
  static sortPlansByTime(plans: DosePlan[]): DosePlan[] {
    return plans.slice().sort((a: DosePlan, b: DosePlan) =>
      DoseSlots.minuteTotal(a.slot) - DoseSlots.minuteTotal(b.slot));
  }

  // 桌面卡片数据源：今日全部用药计划（含已打卡），每个时段独立一条。
  // 例如同一药品设置早餐后/午餐后/晚餐后，卡片会显示三行，各自独立打卡/撤销。
  // 返回全部而非仅待服，卡片页数才不会因打卡而变化；done 表示该时段是否已打卡。
  // 复用 dayPlan 并按 sortPlansByTime 排序，因此时段生效日、过期过滤与展示顺序均与首页一致。
  static async getTodayMedications(context: common.Context): Promise<TodayMedItem[]> {
    try {
      const today: string = AppDate.currentDay();
      const raw: DosePlan[] = await MedicineRepository.dayPlan(context, today);
      const plans: DosePlan[] = MedicineRepository.sortPlansByTime(raw);
      const items: TodayMedItem[] = [];
      for (let i = 0; i < plans.length; i += 1) {
        const plan: DosePlan = plans[i];
        items.push({
          name: plan.name,
          time: plan.slot,
          medicineId: plan.medicineId,
          slots: plan.slot,
          done: plan.taken
        });
      }
      return items;
    } catch {
      return [];
    }
  }

  private static async getStore(context: common.Context): Promise<relationalStore.RdbStore> {
    if (MedicineRepository.store) {
      return MedicineRepository.store;
    }
    if (!MedicineRepository.opening) {
      MedicineRepository.opening = relationalStore.getRdbStore(context, {
        name: 'family_medicine.db', securityLevel: relationalStore.SecurityLevel.S1
      }).then(async (store: relationalStore.RdbStore) => {
        await store.executeSql(CREATE_MEDICINE_SQL);
        await store.executeSql(CREATE_MEMBER_SQL);
        try {
          await store.executeSql(`ALTER TABLE ${MEMBER_TABLE} ADD COLUMN avatar TEXT NOT NULL DEFAULT ''`);
        } catch {
          // 列已存在：旧版本数据库升级时属于正常情况。
        }
        await store.executeSql(CREATE_DOSE_SQL);
        await store.executeSql(CREATE_MESSAGE_SQL);
        await store.executeSql(CREATE_CARD_FORM_SQL);
        await MedicineRepository.ensureColumn(store, 'image_uri', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'member_name_snapshot', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'review_status', 'TEXT NOT NULL DEFAULT \'待核查\'');
        await MedicineRepository.ensureColumn(store, 'dose_slots', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'registered_month', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'registered_day', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'archived', 'INTEGER NOT NULL DEFAULT 0');
        await MedicineRepository.ensureColumn(store, 'archived_day', 'TEXT NOT NULL DEFAULT \'\'');
        await MedicineRepository.ensureColumn(store, 'unit_size', 'INTEGER NOT NULL DEFAULT 0');
        await MedicineRepository.ensureColumn(store, 'remaining', 'INTEGER NOT NULL DEFAULT -1');
        await MedicineRepository.ensureColumn(store, 'dose_size', 'INTEGER NOT NULL DEFAULT 1');
        await MedicineRepository.ensureColumn(store, 'slots_since', 'TEXT NOT NULL DEFAULT \'\'');
        await store.executeSql(`UPDATE ${MEDICINE_TABLE} SET remaining = unit_size
          WHERE unit_size > 0 AND remaining > unit_size`);
        await store.executeSql(`UPDATE ${MEDICINE_TABLE} SET registered_month = '${AppDate.currentMonth()}'
          WHERE registered_month = ''`);
        await store.executeSql(`UPDATE ${MEDICINE_TABLE} SET registered_day = COALESCE(
          (SELECT MIN(d.log_day) FROM ${DOSE_TABLE} d WHERE d.medicine_id = ${MEDICINE_TABLE}.id),
          CASE WHEN registered_month = '${AppDate.currentMonth()}' THEN '${AppDate.currentDay()}'
          ELSE registered_month || '-01' END)
          WHERE registered_day = ''`);
        await store.executeSql(`UPDATE ${MEDICINE_TABLE} SET slots_since = registered_day
          WHERE slots_since = '' AND dose_slots <> ''`);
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
      registeredMonth: result.getString(result.getColumnIndex('registered_month')),
      unitSize: result.getLong(result.getColumnIndex('unit_size')),
      remaining: result.getLong(result.getColumnIndex('remaining')),
      doseSize: result.getLong(result.getColumnIndex('dose_size')),
      slotsSince: result.getString(result.getColumnIndex('slots_since'))
    };
    return item;
  }

  private static buildPredicates(query: MedicineQuery, ordered: boolean): relationalStore.RdbPredicates {
    const predicates = new relationalStore.RdbPredicates(MEDICINE_TABLE);
    predicates.equalTo('archived', 0);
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

  static async list(context: common.Context, query: MedicineQuery = new MedicineQuery()): Promise<Medicine[]> {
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

  static async get(context: common.Context, id: number): Promise<Medicine | null> {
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

  static async save(context: common.Context, item: Medicine): Promise<number> {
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
      dose_slots: item.doseSlots,
      unit_size: item.unitSize,
      dose_size: item.doseSize > 0 ? item.doseSize : 1
    };
    if (item.id > 0) {
      if (item.remaining >= 0) {
        values['remaining'] = item.remaining;
      }
      let oldSlots: string = '';
      let oldSince: string = '';
      const probe = await store.query(new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', item.id),
        ['dose_slots', 'slots_since']);
      try {
        if (probe.goToFirstRow()) {
          oldSlots = probe.getString(probe.getColumnIndex('dose_slots'));
          oldSince = probe.getString(probe.getColumnIndex('slots_since'));
        }
      } finally {
        probe.close();
      }
      if (item.doseSlots.length === 0) {
        values['slots_since'] = '';
      } else if (item.doseSlots !== oldSlots || oldSince.length === 0) {
        values['slots_since'] = AppDate.currentDay() + ' ' + AppDate.currentHM();
      } else {
        values['slots_since'] = oldSince;
      }
      await store.update(values, new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', item.id));
      return item.id;
    }
    values['registered_month'] = AppDate.currentMonth();
    values['registered_day'] = AppDate.currentDay();
    values['slots_since'] = item.doseSlots.length > 0 ?
      AppDate.currentDay() + ' ' + AppDate.currentHM() : '';
    values['remaining'] = item.remaining >= 0 ? item.remaining : (item.unitSize > 0 ? item.unitSize : -1);
    const rowId: number = await store.insert(MEDICINE_TABLE, values);
    return rowId;
  }

  static async setReviewStatus(context: common.Context, id: number, status: string): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = { review_status: status };
    await store.update(values, new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', id));
  }

  static async checkByIds(context: common.Context, ids: number[]): Promise<number> {
    let updated: number = 0;
    for (let i = 0; i < ids.length; i += 1) {
      await MedicineRepository.setReviewStatus(context, ids[i], ReviewFilter.CHECKED);
      updated += 1;
    }
    return updated;
  }

  static async remove(context: common.Context, id: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = { archived: 1, archived_day: AppDate.currentDay() };
    await store.update(values, new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', id));
    // 保留药品行与打卡历史：列表与统计默认过滤 archived，历史月份报告按归档日期还原当时在册状态。
  }

  static async countByName(context: common.Context, name: string, excludeId: number): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const predicates = new relationalStore.RdbPredicates(MEDICINE_TABLE)
      .equalTo('name', name.trim()).equalTo('archived', 0);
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

  static async stats(context: common.Context): Promise<MedicineStats> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.query(new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('archived', 0),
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

  static async categories(context: common.Context): Promise<string[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.querySql(
      `SELECT DISTINCT category FROM ${MEDICINE_TABLE} WHERE archived = 0 ORDER BY category`);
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

  static async listMembers(context: common.Context): Promise<Member[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const result = await store.query(new relationalStore.RdbPredicates(MEMBER_TABLE).orderByAsc('id'),
      ['id', 'name', 'note', 'avatar']);
    const members: Member[] = [];
    try {
      while (result.goToNextRow()) {
        const member: Member = {
          id: result.getLong(result.getColumnIndex('id')),
          name: result.getString(result.getColumnIndex('name')),
          note: result.getString(result.getColumnIndex('note')),
          avatar: result.getString(result.getColumnIndex('avatar'))
        };
        if (member.avatar.length === 0) {
          member.avatar = `${(member.id % 5) + 1}`;
        }
        members.push(member);
      }
    } finally {
      result.close();
    }
    return members;
  }

  static async memberStats(context: common.Context): Promise<MemberStat[]> {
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
      const stat: MemberStat = { id: member.id, name: member.name, note: member.note, avatar: member.avatar,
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
    const commonStat: MemberStat = { id: 0, name: MemberFilter.COMMON, note: '全家共用的常备药品', avatar: '',
      total: commonTotal, expired: commonExpired, pending: commonPending };
    stats.unshift(commonStat);
    return stats;
  }

  static async addMember(context: common.Context, name: string, note: string, avatar: string): Promise<boolean> {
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
    const values: relationalStore.ValuesBucket = { name: trimmed, note: note.trim(), avatar: avatar };
    await store.insert(MEMBER_TABLE, values);
    return true;
  }

  static async renameMember(context: common.Context, id: number, name: string): Promise<boolean> {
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

  static async removeMember(context: common.Context, id: number): Promise<void> {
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

  static async dayPlan(context: common.Context, day: string): Promise<DosePlan[]> {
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
      // 时段从设置之日起生效：不能用今天配置的时段去判定更早日期的漏卡。
      if (item.slotsSince.length >= 10 && day < item.slotsSince.substring(0, 10)) {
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

  static async setDoseTaken(context: common.Context, medicineId: number, day: string,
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
    await MedicineRepository.adjustRemaining(store, medicineId, taken);
  }

  // 打卡扣减：remaining 表示“当前正在用的这盒”剩余片数，quantity 为含当前盒的总盒数。
  // 每次扣 dose_size 片；当前盒不够时自动开下一盒（quantity 减一，从新盒补足缺口），
  // 取消打卡对称回退（合回一盒则 quantity 加一）。未填规格或未跟踪的药不动。
  private static async adjustRemaining(store: relationalStore.RdbStore, medicineId: number, taken: boolean): Promise<void> {
    const result = await store.query(new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', medicineId),
      ['quantity', 'unit_size', 'remaining', 'dose_size']);
    let unit: number = -1;
    let remaining: number = -1;
    let quantity: number = 0;
    let dose: number = 1;
    try {
      if (result.goToFirstRow()) {
        unit = result.getLong(result.getColumnIndex('unit_size'));
        if (unit > 0) {
          quantity = result.getLong(result.getColumnIndex('quantity'));
          remaining = result.getLong(result.getColumnIndex('remaining'));
          dose = result.getLong(result.getColumnIndex('dose_size'));
          if (dose <= 0) {
            dose = 1;
          }
        }
      }
    } finally {
      result.close();
    }
    if (unit < 0 || remaining < 0) {
      return;
    }
    let newRemaining: number = remaining;
    let newQuantity: number = quantity;
    if (taken) {
      newRemaining = remaining - dose;
      if (newRemaining < 0) {
        if (newQuantity > 1) {
          newQuantity -= 1;
          newRemaining += unit;
        } else {
          newRemaining = 0;
        }
      }
    } else {
      newRemaining = remaining + dose;
      if (newRemaining > unit) {
        newQuantity += 1;
        newRemaining -= unit;
      }
    }
    if (newRemaining < 0) {
      newRemaining = 0;
    }
    if (newQuantity < 0) {
      newQuantity = 0;
    }
    if (newRemaining === remaining && newQuantity === quantity) {
      return;
    }
    const patch: relationalStore.ValuesBucket = { remaining: newRemaining, quantity: newQuantity };
    await store.update(patch, new relationalStore.RdbPredicates(MEDICINE_TABLE).equalTo('id', medicineId));
  }

  // 库存观察：只陈述台账算得出的事实，供用户核对实物，不构成补药或停药建议。
  // low 为按当前用量预计约 3 天内用完；slowUse 为按当前用量预计到期前用不完，或同类囤货偏多。
  static async stockWatch(context: common.Context): Promise<StockWatch> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const items: Medicine[] = await MedicineRepository.list(context, new MedicineQuery());
    const start: string = AppDate.dayOffset(-13);
    const recent: number[] = [];
    for (let i = 0; i < items.length; i += 1) {
      recent.push(0);
    }
    const ids: string[] = [];
    for (let i = 0; i < items.length; i += 1) {
      ids.push(`${items[i].id}`);
    }
    if (ids.length > 0) {
      const result = await store.querySql(
        `SELECT medicine_id, COUNT(*) AS c FROM ${DOSE_TABLE}
         WHERE taken = 1 AND log_day >= ? GROUP BY medicine_id`, [start]);
      try {
        while (result.goToNextRow()) {
          const mid: number = result.getLong(0);
          const index: number = ids.indexOf(`${mid}`);
          if (index >= 0) {
            recent[index] = result.getLong(1);
          }
        }
      } finally {
        result.close();
      }
    }
    const low: string[] = [];
    const slowUse: string[] = [];
    const catKeys: string[] = [];
    const catVals: number[] = [];
    for (let i = 0; i < items.length; i += 1) {
      const item: Medicine = items[i];
      const slots: string[] = AppDate.splitSlots(item.doseSlots);
      if (item.unitSize > 0 && item.remaining >= 0 && slots.length > 0) {
        const perDose: number = item.doseSize > 0 ? item.doseSize : 1;
        const perDay: number = slots.length * perDose;
        const daysLeft: number = recent[i] / slots.length;
        const extra: number = item.quantity > 1 ? (item.quantity - 1) * item.unitSize : 0;
        const total: number = item.remaining + extra;
        const runway: number = Math.round(total / perDay);
        if (runway <= 3 && total <= perDay * 3) {
          low.push(`${item.id}`);
        }
        const window: number = AppDate.daysUntilMonthEnd(item.expiryMonth);
        if (window >= 0 && runway > window && daysLeft >= 10) {
          slowUse.push(`${item.id}`);
        }
      }
      if (item.category.length > 0 && AppDate.diffMonths(item.expiryMonth) <= 3) {
        const key: string = item.category;
        const pos: number = catKeys.indexOf(key);
        if (pos >= 0) {
          catVals[pos] += 1;
        } else {
          catKeys.push(key);
          catVals.push(1);
        }
      }
    }
    for (let i = 0; i < items.length; i += 1) {
      const item: Medicine = items[i];
      if (item.category.length === 0 || AppDate.diffMonths(item.expiryMonth) > 3) {
        continue;
      }
      const pos: number = catKeys.indexOf(item.category);
      if (pos >= 0 && catVals[pos] >= 3 && slowUse.indexOf(`${item.id}`) < 0) {
        slowUse.push(`${item.id}`);
      }
    }
    const watch: StockWatch = { low: low, slowUse: slowUse };
    return watch;
  }

  static async clearMedicineLogs(context: common.Context, medicineId: number): Promise<void> {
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

  // 清理历史误报：漏卡/待服消息若记录的日期早于该药时段生效日，或该药已删除，则删除。
  private static async pruneInvalidDoseMessages(store: relationalStore.RdbStore,
    items: Medicine[], today: string): Promise<void> {
    const ids: string[] = [];
    const since: string[] = [];
    for (let i = 0; i < items.length; i += 1) {
      ids.push(`${items[i].id}`);
      const value: string = items[i].slotsSince;
      since.push(value.length >= 10 ? value.substring(0, 10) : '');
    }
    const nowMinute: number = AppDate.minuteOfDay();
    const result = await store.querySql(
      `SELECT id, kind, dedup_key FROM ${MESSAGE_TABLE} WHERE kind IN (?, ?)`,
      [MessageKind.MISSED, MessageKind.PENDING]);
    const doomed: number[] = [];
    try {
      while (result.goToNextRow()) {
        const kind: string = result.getString(result.getColumnIndex('kind'));
        const key: string = result.getString(result.getColumnIndex('dedup_key'));
        const parts: string[] = key.split('_');
        if (parts.length < 3) {
          continue;
        }
        const index: number = ids.indexOf(parts[1]);
        const day: string = parts[2];
        if (index < 0 || (since[index].length === 10 && day < since[index])) {
          doomed.push(result.getLong(result.getColumnIndex('id')));
          continue;
        }
        if (kind === MessageKind.PENDING && day === today && parts.length >= 4 &&
          DoseSlots.minuteTotal(parts[3]) > nowMinute) {
          doomed.push(result.getLong(result.getColumnIndex('id')));
        }
      }
    } finally {
      result.close();
    }
    for (let i = 0; i < doomed.length; i += 1) {
      await store.delete(new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('id', doomed[i]));
    }
  }

  static async generateReminders(context: common.Context): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const items: Medicine[] = await MedicineRepository.list(context, new MedicineQuery());
    const current: string = AppDate.currentMonth();
    const today: string = AppDate.currentDay();
    const yesterday: string = AppDate.dayOffset(-1);
    await MedicineRepository.pruneInvalidDoseMessages(store, items, today);
    const todayPlan: DosePlan[] = await MedicineRepository.dayPlan(context, today);
    let created: number = 0;
    const nowMinute: number = AppDate.minuteOfDay();
    for (let i = 0; i < todayPlan.length; i += 1) {
      const plan: DosePlan = todayPlan[i];
      if (plan.taken) {
        continue;
      }
      if (DoseSlots.minuteTotal(plan.slot) > nowMinute) {
        continue;
      }
      created += await MedicineRepository.pushMessage(store, MessageKind.PENDING,
        `${plan.name} ${plan.slot}未记录`,
        `归属：${plan.memberName.length > 0 ? plan.memberName : '通用药'} · 可在首页今日用药中打卡`,
        `dose_${plan.medicineId}_${today}_${plan.slot}`, false);
    }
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
    const watch: StockWatch = await MedicineRepository.stockWatch(context);
    for (let i = 0; i < watch.low.length; i += 1) {
      const id: number = Number.parseInt(watch.low[i], 10);
      let stockName: string = '';
      for (let j = 0; j < items.length; j += 1) {
        if (items[j].id === id) {
          stockName = items[j].name;
        }
      }
      if (stockName.length > 0) {
        created += await MedicineRepository.pushMessage(store, MessageKind.STOCK,
          `「${stockName}」预计快用完`, '按近期打卡估算，仅供核对实物参考；是否补充请咨询医生或药师。',
          `stock_low_${id}_${current}`, false);
      }
    }
    const currentMonth: string = AppDate.currentMonth();
    const report: MonthReport = await MedicineRepository.monthReport(context, currentMonth);
    if (report.takenTotal + report.registered + report.expiring > 0) {
      const label: string = `${Number.parseInt(currentMonth.split('-')[1], 10)} 月`;
      created += await MedicineRepository.pushMessage(store, MessageKind.REPORT,
        `${label}药箱小结已更新`,
        `本月登记 ${report.registered} 种 · 到期 ${report.expiring} 种 · 打卡 ${report.takenTotal} 次，可在底部「分析报告」查看`,
        `report_${currentMonth}`, false);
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

  static async listMessages(context: common.Context, kind: string = MessageKind.ALL): Promise<AppMessage[]> {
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

  static async unreadCount(context: common.Context): Promise<number> {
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

  static async markMessageRead(context: common.Context, id: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = { is_read: 1 };
    await store.update(values, new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('id', id));
  }

  static async markAllRead(context: common.Context): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const values: relationalStore.ValuesBucket = { is_read: 1 };
    return await store.update(values, new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('is_read', 0));
  }

  static async removeMessage(context: common.Context, id: number): Promise<void> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    await store.delete(new relationalStore.RdbPredicates(MESSAGE_TABLE).equalTo('id', id));
  }

  static async clearMessages(context: common.Context): Promise<number> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    return await store.delete(new relationalStore.RdbPredicates(MESSAGE_TABLE));
  }

  static async homeSummary(context: common.Context): Promise<HomeSummary> {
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

  private static shareAdd(names: string[], counts: number[], raw: string, fallback: string): void {
    const label: string = raw.length > 0 ? raw : fallback;
    const index: number = names.indexOf(label);
    if (index >= 0) {
      counts[index] += 1;
    } else {
      names.push(label);
      counts.push(1);
    }
  }

  private static topShares(names: string[], counts: number[]): NameCount[] {
    const pairs: NameCount[] = [];
    for (let i = 0; i < names.length; i += 1) {
      const pair: NameCount = { name: names[i], count: counts[i] };
      pairs.push(pair);
    }
    pairs.sort((a: NameCount, b: NameCount) => b.count - a.count);
    return pairs.slice(0, 5);
  }

  static async monthReport(context: common.Context, month: string): Promise<MonthReport> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    let registered: number = 0;
    let expiring: number = 0;
    const memberNames: string[] = [];
    const memberCounts: number[] = [];
    const categoryNames: string[] = [];
    const categoryCounts: number[] = [];
    // 按参考月还原：登记/到期/分布均包含后来被删除（归档）的药品，
    // 在册判定 = 登记月不晚于参考月，且（未删除 或 删除月份晚于参考月）。
    const dayTotal: number = MedicineRepository.daysInMonth(month);
    const plannedByDay: number[] = [];
    for (let d = 0; d <= dayTotal; d += 1) {
      plannedByDay.push(0);
    }
    const metaResult = await store.querySql(`SELECT registered_month, registered_day, expiry_month,
      dose_slots, member_name_snapshot, category, archived, archived_day, slots_since FROM ${MEDICINE_TABLE}`);
    try {
      while (metaResult.goToNextRow()) {
        const regMonth: string = metaResult.getString(metaResult.getColumnIndex('registered_month'));
        const regDay: string = metaResult.getString(metaResult.getColumnIndex('registered_day'));
        const expiry: string = metaResult.getString(metaResult.getColumnIndex('expiry_month'));
        const archived: number = metaResult.getLong(metaResult.getColumnIndex('archived'));
        const archivedDay: string = metaResult.getString(metaResult.getColumnIndex('archived_day'));
        const archivedMonth: string = archivedDay.length >= 7 ? archivedDay.substring(0, 7) : '';
        if (regMonth === month) {
          registered += 1;
        }
        if (expiry === month) {
          expiring += 1;
        }
        const existed: boolean = regMonth.length === 7 && regMonth <= month &&
          (archived === 0 || archivedMonth >= month);
        if (existed) {
          MedicineRepository.shareAdd(memberNames, memberCounts,
            metaResult.getString(metaResult.getColumnIndex('member_name_snapshot')), '通用药');
          MedicineRepository.shareAdd(categoryNames, categoryCounts,
            metaResult.getString(metaResult.getColumnIndex('category')), '未分类');
        }
        const regDayStr: string = regDay.length > 0 ? regDay :
          (regMonth.length === 7 ? `${regMonth}-01` : '9999-99-99');
        const sinceStr: string = metaResult.getString(metaResult.getColumnIndex('slots_since'));
        const sinceDay: string = sinceStr.length >= 10 ? sinceStr.substring(0, 10) : '';
        // 计划从“登记日与时段设置日中较晚者”起算，避免用后设的时段回判更早日期。
        const startDay: string = sinceDay.length === 10 && sinceDay > regDayStr ? sinceDay : regDayStr;
        const slots: number = AppDate.splitSlots(
          metaResult.getString(metaResult.getColumnIndex('dose_slots'))).length;
        if (slots === 0 || regMonth.length !== 7 || regMonth > month || expiry < month ||
          startDay > `${month}-${dayTotal}`) {
          continue;
        }
        const deletedInMonth: boolean = archived === 1 && archivedDay.length >= 10 && archivedMonth === month;
        for (let d = 1; d <= dayTotal; d += 1) {
          const dayStr: string = `${month}-${d < 10 ? '0' : ''}${d}`;
          if (startDay <= dayStr && (!deletedInMonth || dayStr < archivedDay)) {
            plannedByDay[d] += slots;
          }
        }
      }
    } finally {
      metaResult.close();
    }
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
      const planned: number = d <= capDay ? plannedByDay[d] : 0;
      if (planned > 0) {
        if (taken >= planned) {
          fullDays += 1;
        } else {
          missedDays += 1;
        }
      }
      const cell: ReportDay = { day: d, planned: planned, taken: taken };
      days.push(cell);
    }
    const report: MonthReport = {
      month: month, registered: registered, expiring: expiring, takenTotal: takenTotal,
      activeDays: activeDays, fullDays: fullDays, missedDays: missedDays, days: days,
      memberShares: MedicineRepository.topShares(memberNames, memberCounts),
      categoryShares: MedicineRepository.topShares(categoryNames, categoryCounts)
    };
    return report;
  }

  private static shiftMonth(month: string, delta: number): string {
    const parts: string[] = month.split('-');
    const index: number = Number.parseInt(parts[0], 10) * 12 + Number.parseInt(parts[1], 10) - 1 + delta;
    const year: number = Math.floor(index / 12);
    const mon: number = index - year * 12 + 1;
    return AppDate.formatMonth(year, mon);
  }

  // 药箱月度回放：按登记日与归档日还原该月月末在册药品，并列出当月进出与呆滞事实。
  // 只陈述台账事实，不判断实物能否继续使用，也不构成用药建议。
  static async monthLedger(context: common.Context, month: string): Promise<MonthLedger> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const dayTotal: number = MedicineRepository.daysInMonth(month);
    const monthEnd: string = `${month}-${dayTotal < 10 ? '0' : ''}${dayTotal}`;
    const windowMonth: string = MedicineRepository.shiftMonth(month, -2);
    const windowStart: string = `${windowMonth}-01`;

    const activeIds: number[] = [];
    const activeResult = await store.querySql(
      `SELECT DISTINCT medicine_id FROM ${DOSE_TABLE} WHERE taken = 1 AND log_day >= ? AND log_day <= ?`,
      [windowStart, monthEnd]);
    try {
      while (activeResult.goToNextRow()) {
        activeIds.push(activeResult.getLong(0));
      }
    } finally {
      activeResult.close();
    }

    const changes: LedgerItem[] = [];
    const onHandItems: LedgerItem[] = [];
    const metaResult = await store.querySql(`SELECT id, name, category, expiry_month, quantity,
      member_name_snapshot, review_status, registered_month, archived, archived_day
      FROM ${MEDICINE_TABLE}`);
    try {
      while (metaResult.goToNextRow()) {
        const id: number = metaResult.getLong(metaResult.getColumnIndex('id'));
        const name: string = metaResult.getString(metaResult.getColumnIndex('name'));
        const category: string = metaResult.getString(metaResult.getColumnIndex('category'));
        const expiry: string = metaResult.getString(metaResult.getColumnIndex('expiry_month'));
        const quantity: number = metaResult.getLong(metaResult.getColumnIndex('quantity'));
        const memberName: string = metaResult.getString(metaResult.getColumnIndex('member_name_snapshot'));
        const reviewStatus: string = metaResult.getString(metaResult.getColumnIndex('review_status'));
        const regMonth: string = metaResult.getString(metaResult.getColumnIndex('registered_month'));
        const archived: number = metaResult.getLong(metaResult.getColumnIndex('archived'));
        const archivedDay: string = metaResult.getString(metaResult.getColumnIndex('archived_day'));
        const archivedMonth: string = archivedDay.length >= 7 ? archivedDay.substring(0, 7) : '';

        const added: boolean = regMonth === month;
        const removed: boolean = archived === 1 && archivedMonth === month;
        const expiring: boolean = expiry === month;
        const onHand: boolean = regMonth.length === 7 && regMonth <= month &&
          (archived === 0 || archivedMonth > month);
        const stagnant: boolean = onHand && regMonth <= windowMonth && activeIds.indexOf(id) < 0;
        const events: string[] = [];
        if (added) {
          events.push('本月新增');
        }
        if (removed) {
          events.push('本月清出');
        }
        if (expiring) {
          events.push('本月到期');
        }
        if (stagnant) {
          events.push('近三月未打卡');
        }
        const item: LedgerItem = {
          id: id, name: name, memberName: memberName, category: category,
          expiryMonth: expiry, quantity: quantity, reviewStatus: reviewStatus, events: events
        };
        if (events.length > 0) {
          changes.push(item);
        }
        if (onHand) {
          onHandItems.push(item);
        }
      }
    } finally {
      metaResult.close();
    }
    onHandItems.sort((a: LedgerItem, b: LedgerItem) =>
      a.expiryMonth < b.expiryMonth ? -1 : (a.expiryMonth > b.expiryMonth ? 1 : 0));
    changes.sort((a: LedgerItem, b: LedgerItem) =>
      b.events.length - a.events.length ||
      (a.expiryMonth < b.expiryMonth ? -1 : (a.expiryMonth > b.expiryMonth ? 1 : 0)));

    let addedCount: number = 0;
    let removedCount: number = 0;
    let expiringCount: number = 0;
    let checkedCount: number = 0;
    let stagnantCount: number = 0;
    for (let i = 0; i < changes.length; i += 1) {
      const ev: string[] = changes[i].events;
      if (ev.indexOf('本月新增') >= 0) {
        addedCount += 1;
      }
      if (ev.indexOf('本月清出') >= 0) {
        removedCount += 1;
      }
      if (ev.indexOf('本月到期') >= 0) {
        expiringCount += 1;
      }
    }
    for (let i = 0; i < onHandItems.length; i += 1) {
      if (onHandItems[i].reviewStatus === ReviewFilter.CHECKED) {
        checkedCount += 1;
      }
      if (onHandItems[i].events.indexOf('近三月未打卡') >= 0) {
        stagnantCount += 1;
      }
    }
    const ledger: MonthLedger = {
      month: month, onHand: onHandItems.length, checked: checkedCount,
      added: addedCount, removed: removedCount, expiring: expiringCount, stagnant: stagnantCount,
      changes: changes, onHandItems: onHandItems
    };
    return ledger;
  }

  // 返回不晚于当前月、且存在登记、打卡或归档数据的月份（升序），供逐月回看。
  static async availableMonths(context: common.Context): Promise<string[]> {
    const store: relationalStore.RdbStore = await MedicineRepository.getStore(context);
    const current: string = AppDate.currentMonth();
    const months: string[] = [];
    const doseResult = await store.querySql(
      `SELECT DISTINCT substr(log_day, 1, 7) AS m FROM ${DOSE_TABLE} WHERE taken = 1`);
    try {
      while (doseResult.goToNextRow()) {
        const m: string = doseResult.getString(0);
        if (m.length === 7 && m <= current && months.indexOf(m) < 0) {
          months.push(m);
        }
      }
    } finally {
      doseResult.close();
    }
    const regResult = await store.querySql(
      `SELECT DISTINCT registered_month AS m FROM ${MEDICINE_TABLE} WHERE registered_month <> ''`);
    try {
      while (regResult.goToNextRow()) {
        const m: string = regResult.getString(0);
        if (m.length === 7 && m <= current && months.indexOf(m) < 0) {
          months.push(m);
        }
      }
    } finally {
      regResult.close();
    }
    const archResult = await store.querySql(
      `SELECT DISTINCT substr(archived_day, 1, 7) AS m FROM ${MEDICINE_TABLE} WHERE archived = 1 AND archived_day <> ''`);
    try {
      while (archResult.goToNextRow()) {
        const m: string = archResult.getString(0);
        if (m.length === 7 && m <= current && months.indexOf(m) < 0) {
          months.push(m);
        }
      }
    } finally {
      archResult.close();
    }
    months.sort();
    return months;
  }
}
