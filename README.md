# 家庭药箱（Group46 - App Development）

《移动应用开发》课程项目 · 第 46 组（答辩用）

一款运行在 HarmonyOS 手机端的家庭药品信息管理与效期盘点应用：把家里所有药登记进一个本地药箱，按成员、分类、效期检索，按月份做盘点核查，并记录日常用药打卡与月度回顾。

**产品边界：本应用只做信息管理与效期盘点，不提供任何用药建议。**页面上的提醒文案仅陈述台账事实（如"本月到期""待核查"），是否补服、停用或处理实物需自行核对或咨询医生、药师。

## 👥 团队成员 (Members)

* PUAH TAY LEE
* ZHEN YIN WONG HENG
* THEW HO YONG

## 📱 功能说明

底部导航共 5 个面板（`Index.ets` 中 `Tabs`，切换时通过 `refreshTick` 统一刷新各面板）：

**1. 首页（HomePanel）**
* 药箱概览：在册总数、已过期、本月到期、待核查、成员数、未读消息。
* 今日用药打卡：按时段（早餐前/后、午餐前/后、晚餐前/后、睡前）逐项打勾，显示"已记录 x / y"。
* 过期处理：列出已过期药品，可"确认已检查并删除"记录。
* 入口：消息中心、登记药品、使用引导。

**2. 药品清单（InventoryPanel）**
* 已登记药品以卡片形式展示，按效期升序排列。
* 支持关键词搜索，以及效期（全部/本月到期/已过期/有效）、成员、分类多维组合筛选，可一键重置。

**3. 效期盘点（ReviewPanel）**
* 按"已过期 / 本月到期 / 后续到期"分组，支持整组"标记已检查"。
* 盘点状态（待核查 / 已检查）可与效期、成员组合筛选，用于逐人逐批核查实物。

**4. 成员管理（MemberPanel）**
* 添加、重命名、删除成员标签，并附说明备注。
* 展示每位成员及"通用药"（未指定归属）的持有数、过期数、待核查数。
* 药品记录的是登记时的成员归属快照，删除成员标签不会清空已有药品快照；重命名会同步既有快照。

**5. 分析报告（ReportPanel）**
* 可切换月份回看，统计当月登记数、到期数、打卡总次数、活跃天数、满勤天数、漏打卡天数。
* 按日展示"应打卡 vs 已打卡"日历视图。
* 成员持有分布与药品分类分布 Top 5。
* 当月提供库存观察：按近期打卡估算"预计快用完"与"到期前可能用不完/同类囤货偏多"，仅供核对实物参考。

**路由页（非 Tab）**
* `EditMedicine` 登记/编辑药品：名称、分类、效期月份（`YYYY-MM`）、数量、成员、时段、规格（每盒片数、每次片数）、备注、照片。
* `MedicineDetail` 药品详情：盘点状态切换、打卡历史、剩余量、编辑与删除。
* `Messages` 消息中心：站内提醒（待打卡、漏打卡、到期、待核查、库存、月度小结），按类型筛选、标记已读、全部已读、删除与清空。
* `Guide` 使用引导：首次启动自动打开（由 `preferences` 中 `guide_seen` 控制），也可从首页重复查看。

## 🏗️ 技术栈与架构

* HarmonyOS / ArkTS + ArkUI 声明式 UI（`@Entry` / `@Component` / `@State` / `@Prop @Watch`）
* 数据持久化：`@kit.ArkData` relationalStore 本地关系型数据库 + preferences（引导状态、提醒 ID 映射）
* 系统级提醒：`@kit.BackgroundTasksKit` reminderAgentManager + `@kit.NotificationKit`（首次使用请求通知授权，拒绝后站内消息与打卡仍可用）
* 路由：`@kit.ArkUI` router

```
entry/src/main/ets/
├── entryability/EntryAbility.ets          # 应用入口
├── entrybackupability/                    # 备份扩展
├── pages/
│   ├── Index.ets                          # Tabs 主框架
│   ├── EditMedicine.ets  MedicineDetail.ets
│   └── Messages.ets      Guide.ets
├── view/                                  # 五个面板 + 复用组件
│   ├── HomePanel.ets  InventoryPanel.ets  ReviewPanel.ets
│   ├── MemberPanel.ets  ReportPanel.ets
│   └── MedicineCard.ets  ChipRow.ets  Widgets.ets
├── data/
│   ├── MedicineRepository.ets             # 静态数据访问层（唯一 DB 入口）
│   └── ReminderService.ets                # 提醒注册与取消
└── common/AppUtils.ets                    # AppDate 效期计算、筛选常量、路由参数
```

设计要点：
* 所有效期计算集中在 `AppDate`（按月比较 `YYYY-MM` 字符串），UI 层不自行推算日期。
* 删除药品采用归档（`archived` + `archived_day`）而非物理删除，历史月份报告按归档日期还原当时在册状态。
* 打卡会同步扣减"当前盒"剩余片数，当前盒用尽自动开下一盒；取消打卡对称回退。
* 应用不做数据库版本迁移脚本，靠 `ensureColumn` 逐列 `ALTER TABLE` 兼容旧库。
* 首次启动为空药箱，不预置任何演示数据。

## 🗄️ 数据库

`family_medicine.db`（SecurityLevel S1），共 4 张表：

| 表 | 说明 |
| --- | --- |
| `medicine` | 药品主表，含 `expiry_month`、`member_name_snapshot`（成员归属快照）、`review_status`（待核查/已检查）、`dose_slots`、`unit_size`/`remaining`/`dose_size`（用量跟踪）、`registered_month`/`registered_day`、`archived`/`archived_day`、`image_uri` |
| `member` | 成员标签（`name` 唯一，`note` 备注） |
| `dose_log` | 用药打卡记录，主键 `(medicine_id, log_day, slot)` |
| `app_message` | 站内消息，`dedup_key` 唯一，用于同类提醒去重 |

## ⚙️ 构建与运行

环境要求：DevEco Studio + HarmonyOS SDK（`targetSdkVersion` 26.0.0，`compatibleSdkVersion` 6.1.1(24)，`runtimeOS: HarmonyOS`，设备类型 `phone`）。

1. 用 DevEco Studio 打开本目录，等待 `ohpm` 依赖同步完成。
2. 在 `File > Project Structure > Signing Configs` 配置自动签名（仓库内 `signingConfigs` 为空，属预期，不提交签名材料）。
3. 连接真机或启动模拟器后直接 Run。命令行 `hvigorw assembleHap` 需先将 `DEVECO_SDK_HOME` 指向 IDE 自带 sdk 目录。

已声明权限：`ohos.permission.PUBLISH_AGENT_REMINDER`（用于按时段推送用药提醒，`module.json5` 中附用途说明）。

## 📁 其他

* `docs/家庭药箱_UI图片生成提示词.md` — 界面插画的生成提示词存档。
* 本 README 与代码同步维护；新增页面或表字段时请一并更新上文清单。
