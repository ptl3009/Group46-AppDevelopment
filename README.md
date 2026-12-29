# 超能药管家（Group46 - App Development）

《移动应用开发》课程项目 · 第 46 组

一款运行在 HarmonyOS 手机端的家庭药品信息管理与效期盘点应用：把家里所有药登记进一个本地药箱，按成员、分类、效期检索，按月份做盘点核查，并记录日常用药打卡与月度回顾。

应用包名：`com.familymedicine.app`（单机离线，无需登录）。

**产品边界：本应用只做信息管理与效期盘点，不提供任何用药建议。**页面上的提醒文案仅陈述台账事实（如"本月到期""待核查"），是否补服、停用或处理实物需自行核对或咨询医生、药师。

## 👥 团队成员 (Members)

* PUAH TAY LEE
* ZHEN YIN WONG HENG
* THEW HO YONG

## 📱 功能说明

启动后先进入开屏页，随后进入主框架。底部导航共 5 个面板（`Index.ets` 中 `Tabs`，支持左右滑动切换，首/尾面板继续滑动会给出边界提示；切换时通过 `refreshTick` 统一刷新各面板）：

**1. 首页（HomePanel）**
* 药箱概览：在册总数、已过期、本月到期、待核查、成员数、未读消息。
* 今日用药打卡：按各药品设定的时段逐项打勾，列表按时段实际时刻由早到晚排序，显示"已记录 x / y"。
* 过期处理：列出已过期药品，可"确认已检查并删除"记录。
* 入口：消息中心、登记药品、使用引导、药箱月度回放。

**2. 药品清单（InventoryPanel）**
* 已登记药品以卡片形式展示，按效期升序排列；无照片的药品按分类显示对应的分类图标。
* 支持关键词搜索，以及效期（全部/本月到期/已过期/有效）、成员、分类多维组合筛选，可一键重置。

**3. 效期盘点（ReviewPanel）**
* 按"已过期 / 本月到期 / 后续到期"分组，支持整组"标记已检查"。
* 盘点状态（待核查 / 已检查）可与效期、成员组合筛选，用于逐人逐批核查实物。

**4. 成员管理（MemberPanel）**
* 新增成员表单可折叠展开，添加、重命名、删除成员标签，并附说明备注。
* 每位成员可从 5 个预设头像中选择一个，成员列表以头像标识；"通用药"仍用首字圆形标识。
* 展示每位成员及"通用药"（未指定归属）的持有数、过期数、待核查数。
* 药品记录的是登记时的成员归属快照，删除成员标签不会清空已有药品快照；重命名会同步既有快照。

**5. 分析报告（ReportPanel）**
* 可切换月份回看，统计当月登记数、到期数、打卡总次数、活跃天数、满勤天数、漏打卡天数。
* 按日展示"应打卡 vs 已打卡"日历视图。
* 成员持有分布与药品分类分布 Top 5。
* 当月提供库存观察：按近期打卡估算"预计快用完"与"到期前可能用不完/同类囤货偏多"，仅供核对实物参考。
* 顶部入口「药箱回放 ›」跳转到月度回放页。

**用药时段**
* 预设时段为 4 个：早餐后（08:30）、午餐后（12:30）、晚餐后（18:30）、睡前（21:30）。
* 预设不够用时，可在登记页用滚轮选择任意 `HH:MM` 作为自定义打卡时段，重复时刻会被拦截，添加后按时间排序，可随时移除。
* 时段同时用于系统日历提醒的触发时间；不选时段则不产生提醒，仅作台账记录。
* 每条药品记录"时段生效日"：修改时段会重置生效时间，早于生效日的日期不会被追溯判定为漏打卡，月度报告的应打卡天数也从生效日起算。

**路由页（非 Tab）**
* `Splash` 开屏页：首次启动先弹出隐私政策同意弹窗（未同意不进入主功能，同意状态保存在 `preferences` 的 `privacy_accepted`）；同意后从 5 张背景图中随机展示一张，约 1.5 秒后自动进入主框架，也可点击提前进入。
* `AboutPage` 关于页：展示应用名称、版本号、开发者与联系方式，提供隐私政策、用户协议入口；从首页底部「关于与隐私政策 ›」进入。
* `LegalPage` 政策页：按路由参数展示隐私政策或用户协议全文，内容与可托管的 HTML 保持一致。
* `EditMedicine` 登记/编辑药品：名称、分类、效期月份（`YYYY-MM`）、数量、成员、时段（预设 + 滚轮自定义时间）、规格（每盒片数、每次用量、当前剩余）、备注、照片；保存后同步系统日历提醒并提示同步结果。
* `MedicineDetail` 药品详情：分类图标占位、盘点状态切换、登记信息、服用时段、库存观察（按剩余量与时段估算可用天数）、编辑与删除；服用时段按时间排序并显示对应时刻。
* `Messages` 消息中心：站内提醒（待打卡、漏打卡、到期、待核查、库存、月度小结），按类型筛选、标记已读、全部已读、删除与清空。
* `Guide` 使用引导：首次启动自动打开（由 `preferences` 中 `guide_seen` 控制），也可从首页重复查看。共 6 步，涵盖登记、归属、效期、盘点、提醒与桌面卡片；步数与文案随 `STEPS` 数组自动联动。
* `LedgerPage` 药箱月度回放：从首页「药箱月度回放 ›」或分析报告「药箱回放 ›」进入。按月左右翻看，按登记日与归档日还原该月月末在册清单（含后来归档、当时仍在册的药品），并显示本月新增/清出进出账、本月到期、已核查数，以及「近三月未打卡」的呆滞药；只陈述台账事实，不构成用药建议。

**桌面卡片（Form）**
* 动态卡片（`isDynamic: true`），支持 2×2 / 2×4 规格。顶部显示"已服 x/n · 待服 m"或"下一剂 HH:MM · 药名"，下方按**服药时间从早到晚**列出今日各时段的用药，同一时段内按药名排序。
* 一个药品的多个时段拆成独立行，每行单独打卡/撤销：空心圈＝待服，实心勾＋删除线＝已服；点行即可切换状态，卡片与首页数据实时同步。条目较多时用 `Swiper` 左右翻页（2×2 每页 2 条、2×4 每页 4 条）。
* 卡片随深浅色模式切换配色，并使用内置药箱插画作背景。
* 点击卡片空白处跳回应用；点击药品行是打卡操作，不会跳转。
* 卡片数据由 `FormPushUtil.buildCardData` 实时查库组装，应用内打卡/编辑/删除、系统定时刷新（`updateDuration` 2 分钟）都会推送最新数据，不再回放旧快照。
* formId 登记在数据库的 `card_form` 表中（跨进程共享，避免卡片扩展进程与主进程缓存不一致），卡片失效（错误码 16501001）时自动移除记录。

## 🏗️ 技术栈与架构

* HarmonyOS / ArkTS + ArkUI 声明式 UI（`@Entry` / `@Component` / `@State` / `@Prop @Watch`）
* 数据持久化：`@kit.ArkData` relationalStore 本地关系型数据库 + preferences（引导已读状态、隐私同意状态、桌面卡片 formId 映射）
* 系统级提醒：`@kit.CalendarKit` calendarManager，写入应用专属本地日历账户后由系统日历到点弹横幅（原先使用 reminderAgentManager，但手机端三方应用需向 AGC 申请开放能力且调试签名实测报 1700002，故按官方指引改用日历日程提醒）。首次保存药品时动态申请日历读写权限；拒绝后站内消息与打卡仍可用。
* 路由：`@kit.ArkUI` router；开屏页以 `router.replaceUrl` 进入主框架，避免返回时再次看到开屏

```
entry/src/main/ets/
├── entryability/EntryAbility.ets          # 应用入口（加载 pages/Splash）
├── entrybackupability/                    # 备份扩展
├── EntryFormAbility/                      # 桌面卡片扩展（formId 登记、实时查库推送、卡片内打卡）
├── widget/pages/MedicineCard.ets          # 桌面卡片 UI
├── pages/
│   ├── Splash.ets                         # 开屏页 + 首次启动隐私同意弹窗
│   ├── Index.ets                          # Tabs 主框架
│   ├── EditMedicine.ets  MedicineDetail.ets
│   ├── Messages.ets      Guide.ets
│   ├── LedgerPage.ets                     # 药箱月度回放（按归档日还原历史在册与进出账）
│   ├── AboutPage.ets                      # 关于页（版本号与政策入口）
│   └── LegalPage.ets                      # 隐私政策 / 用户协议正文页
├── view/                                  # 五个面板 + 复用组件
│   ├── HomePanel.ets  InventoryPanel.ets  ReviewPanel.ets
│   ├── MemberPanel.ets  ReportPanel.ets
│   └── MedicineCard.ets  ChipRow.ets  Widgets.ets
├── data/
│   ├── MedicineRepository.ets             # 静态数据访问层（唯一 DB 入口）
│   ├── ReminderService.ets                # 提醒统一入口（转调 CalendarReminder）
│   └── CalendarReminder.ets               # 应用专属日历账户的日程提醒全量重建
├── common/
│   ├── AppUtils.ets                       # AppDate 效期计算、DoseSlots 时段、
│   │                                      # CategoryIcons / MemberIcons、筛选常量、路由参数
│   ├── FormPushUtil.ets                   # 桌面卡片数据推送
│   └── AppLegal.ets                       # 主体信息占位配置、政策正文、隐私同意状态
```

设计要点：
* 所有效期计算集中在 `AppDate`（按月比较 `YYYY-MM` 字符串），UI 层不自行推算日期。
* 时段与触发时刻统一由 `DoseSlots` 处理：预设查表、自定义 `HH:MM` 直接归一化，展示与排序均走同一入口（`display` / `sortByTime` / `minuteTotal`）。
* 新增字段 `slots_since` 记录时段生效时间：保存药品时若时段变更则重置为当前时刻；`dayPlan` 与报告统计从"登记日、时段生效日中较晚者"起算，避免用后设的时段回判历史漏卡；历史误报消息会在生成提醒前清理。
* 视觉资源集中在 `resources/base/media`：`bg_1~bg_5` 用于开屏与报告卡背景，`medicineIcon_1~7` 按分类索引取用，`memberIcon_1~5` 为成员头像；图标按 `member.avatar` / 分类名索引，取值异常时回退首项。
* 删除药品采用归档（`archived` + `archived_day`）而非物理删除，历史月份报告按归档日期还原当时在册状态。`MedicineRepository.monthLedger` 沿用同一还原口径生成月度回放：`月末在册 = 登记月不晚于参考月且（未归档或归档月晚于参考月）`，并统计当月新增/清出/到期与近三月零打卡的呆滞药；`availableMonths` 同时纳入归档月份，保证只有清出记录的月份也能回看。
* 系统日历提醒在每次保存/删除药品后全量重建：只清空应用专属日历账户（不动用户日历），跳过已过期药品，每个时段生成一条每日重复、到期月月末结束的日程，上限 60 条；事件起始时间的秒与毫秒须为 0 才能触发提醒。
* 打卡会同步扣减"当前盒"剩余片数，当前盒用尽自动开下一盒；取消打卡对称回退。
* 列表 `ForEach` 键值包含名称、剩余量、图片等可变字段，确保编辑后卡片及时重绘。
* 应用不做数据库版本迁移脚本，靠 `ensureColumn` 逐列 `ALTER TABLE` 兼容旧库（新增列如 `member.avatar` 亦如此）。
* 桌面卡片数据来自 `getTodayMedications`（复用 `dayPlan` 的时段生效日与过期过滤），每个时段一条、按 `DoseSlots.minuteTotal` 排序，通过 `FormPushUtil.buildCardData` 实时查库后推送到已登记的 formId；打卡/撤销写回 dose_log 后立即回刷卡片。formId 存 `card_form` 表实现跨进程共享；卡片点击跳转的目标包名随应用 `bundleName` 配置。
* 首次启动为空药箱，不预置任何演示数据。

## 🗄️ 数据库

`family_medicine.db`（SecurityLevel S1），共 4 张表：

| 表 | 说明 |
| --- | --- |
| `medicine` | 药品主表，含 `expiry_month`、`member_name_snapshot`（成员归属快照）、`review_status`（待核查/已检查）、`dose_slots`（预设名或自定义 `HH:MM`，逗号分隔）、`slots_since`（时段生效时间，用于历史漏卡判定与报告起算）、`unit_size`/`remaining`/`dose_size`（用量跟踪）、`registered_month`/`registered_day`、`archived`/`archived_day`、`image_uri` |
| `member` | 成员标签（`name` 唯一，`note` 备注，`avatar` 头像索引，为空时按 id 回退默认头像） |
| `dose_log` | 用药打卡记录，主键 `(medicine_id, log_day, slot)` |
| `app_message` | 站内消息，`dedup_key` 唯一，用于同类提醒去重 |

## ⚙️ 构建与运行

环境要求：DevEco Studio + HarmonyOS SDK（`targetSdkVersion` 26.0.0，`compatibleSdkVersion` 6.1.1(24)，`runtimeOS: HarmonyOS`，设备类型 `phone`）。

1. 用 DevEco Studio 打开本目录，等待 `ohpm` 依赖同步完成。
2. 配置调试签名：`File > Project Structure > Signing Configs` 登录华为账号后使用自动签名，生成 `default` 签名配置。DevEco 会把材料生成在用户目录 `~/.ohos/config/` 下（含 `.cer` / `.p7b` / `.p12`），并把路径与口令写入 `build-profile.json5`。
3. 在项目根目录运行 `python tools/refresh-local-signing.py`：脚本会把 `build-profile.json5` 中刚生成的签名配置转存到 `sign/local-signing.json`（已被 `.gitignore` 忽略），并把 `build-profile.json5` 还原为占位模板。
4. 根目录 `hvigorfile.ts` 通过 hook 读取 `sign/local-signing.json` 注入 `signingConfigs`；若本机签名材料与当前 `bundleName` 不匹配，会在构建日志中给出重新自动签名的提示。因此仓库中的 `build-profile.json5` 保留占位值即可，无需也不能提交本机口令。
5. 连接真机或启动模拟器后直接 Run。命令行 `hvigorw assembleHap` 需先将 `DEVECO_SDK_HOME` 指向 IDE 自带 sdk 目录；若 hvigor 守护进程连接超时可加 `--no-daemon`，并确保 `java` 在 PATH 中（可用 IDE 自带的 `jbr/bin`），否则 HAP 打包阶段会报 `spawn java ENOENT`。

> ⚠️ **改包名后必须重新自动签名**：`.p7b` 调试描述文件与 `bundleName` 绑定，修改 `AppScope/app.json5` 的 `bundleName` 后旧签名会报 "bundleName does not match"，需回到第 2、3 步重新生成。

> ⚠️ **签名材料禁止提交**：`sign/` 目录已在 `.gitignore` 中忽略，`.cer` / `.p7b` / `.p12` 也全局忽略。这些材料与本机华为账号绑定，提交会导致他人签名冲突且存在安全风险。

已声明权限：`ohos.permission.READ_CALENDAR` 与 `ohos.permission.WRITE_CALENDAR`（均为 `when: inuse`，用于向应用专属日历账户写入用药提醒，`module.json5` 中附用途说明；首次保存药品时动态申请）。

## 🚀 上架准备（AGC）

`docs/release/` 存放上架素材与法务文案：

| 文件 | 用途 |
| --- | --- |
| `privacy-policy.html` | 隐私政策正文，需上传到公网 HTTPS 地址后填入 AGC 与应用内 `AppLegal.ets` |
| `user-agreement.html` | 用户协议正文，同上 |
| `app-icon-1024.png` | 由分层图标合成的 1024×1024 单张 PNG，用于 AGC 上传 |

上架前待办：
1. 替换 `entry/src/main/ets/common/AppLegal.ets` 中 `LEGAL_CONFIG` 的【】占位符（主体名称、联系邮箱、生效日期、隐私政策与用户协议公网 URL），并同步替换两份 HTML 中的相同占位符。
2. 将两份 HTML 托管到公网可访问的 HTTPS 地址，在 AGC 中填入隐私政策 URL。
3. 使用正式版 DevEco Studio 构建 Release 包；发布签名采用 **AGC 云管理证书**（DevEco 26+ 上传时由 AGC 自动重签名），无需本地手动准备发布证书。
4. 在 AGC 如实填写：单机应用、不收集/不上传数据、日历权限用途；应用分类避免含医疗诊断暗示，并保留应用内"不提供诊断、处方、剂量或用药建议"免责声明。
5. 在真机上截取 ≥3 张上架截图（首页、药品清单、效期盘点/报告），按 AGC 要求的分辨率上传。

## 📁 其他

* `docs/release/` — 上架用隐私政策、用户协议与 1024×1024 应用图标。
* `tools/refresh-local-signing.py` — 从 DevEco 自动签名结果生成本地忽略签名配置。
* 本 README 与代码同步维护；新增页面或表字段时请一并更新上文清单。
