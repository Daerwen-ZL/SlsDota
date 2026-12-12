# 开发计划 · 斯拉达（深渊守卫）· 杀戮尖塔 2 角色 Mod

> **本文是唯一计划书**（进度、范围、验收标准）。
> 环境与版本事实看 [`docs/00-facts.md`](00-facts.md)；日常操作看 [`docs/runbook.md`](runbook.md)；
> Git 规范看 [`docs/git-workflow.md`](git-workflow.md)；版本兼容看 [`docs/compat-matrix.md`](compat-matrix.md)。
> 牌池的**唯一规格源**是 [`design/cards.csv`](../design/cards.csv)，本文只写设计原则。

---

## 1. 执行进度（每个里程碑完成后更新此表）

| 里程碑 | 内容 | 状态 | 验收证据 |
|---|---|---|---|
| **M0** | 工具链、Git 流程、可构建可部署的角色工程 | ✅ **2026-12-12** | 标签 `v0.1.0-m0`：3 个 mod 全部加载；角色 The Slithereen 可选、可开局、进战斗；日志 `Preloading characters=SLARDARMOD-SLARDAR_MOD` |
| **M1** | 机制骨架：破甲 / 重击 / 疾行 | ⬜ 未开始 | 待定（见 §5 Phase 1） |
| **M2** | 起始牌组 + 20 张普通牌 | ⬜ 未开始 | S1 |
| **M3** | 罕见 25 + 稀有 15 + 古代牌 2 | ⬜ 未开始 | S2 |
| **M4** | 遗物 9 / 药水 3 / 双语文本 / 视觉占位 | ⬜ 未开始 | S5 |
| **M5** | 平衡与测试 | ⬜ 未开始 | S3 / S4 |
| **M6** | 美术替换 + Workshop 发布 | ⬜ 未开始 | S6 |

**当前技术债（已知占位，按里程碑偿还）**

| 项 | 现状 | 何时替换 |
|---|---|---|
| 起始牌组 | 铁甲战士的 5 打击 + 4 防御 | M2 |
| 起始遗物 | 燃烧之血 | M4 |
| 生命上限 | 70（模板默认） | M2（改 80） |
| 角色视觉 | 复用铁甲战士占位 | M6 |
| 中文文本 | 仅英文（zhs 回落到 eng） | M4 |

**与原计划的偏差（已执行，保留记录）**

1. **打包链路**：原计划用 PckPacker 免 Godot；MegaDot 4.5.1-m.14 已成功安装（用 Range 分块下载绕开 CDN tarpit，551 MB/24 s），
   因此 `publish.ps1` 默认改走 **MegaDot `--export-pack` 正式链**（pck 与游戏同引擎版本），`-Quick` 仍保留 PckPacker 快速链。
2. **工具链位置**：`.tools/`（仓库内、gitignore）而非 `C:\Tools`——沙箱只允许写工作区，且工程自包含。
3. **BaseLibCompatibilityHelper**：GitHub 不可达，最终由人工浏览器下载后安装；已实机验证可用（见 00-facts §8.2）。
4. **UI 自动化**：`SendInput`/键盘注入在本机**完全无效**，只有 `PostMessage` 直发窗口消息可用（`scripts/click-post.ps1`）。

---

## 2. 目标与成功判据

**目标**：在 Slay the Spire 2 `v0.115.0`（EA）上做出可玩的原创角色 **斯拉达（深渊守卫）**，
体量对标原版角色，中英双语，最终上架 Steam Workshop。

| # | 判据 | 验证方式 |
|---|---|---|
| S1 | 角色可选，起始牌组/遗物/HP 与规格一致 | 新开一局逐项核对 |
| S2 | 图鉴 60 张牌标题/描述/费用/稀有度/升级数值全部正确 | 图鉴逐页翻查，无"牌堆左上角"现象 |
| S3 | 完整通关一次 A0（至少抵达第三幕 Boss） | 实录一次完整 run |
| S4 | 连续 3 局后 `godot.log` 无指向本 mod 的 ERROR | `scripts/verify.ps1` |
| S5 | 中英双语零缺失 | 日志无缺本地化告警 |
| S6 | Workshop 审核 approved | `ModUploader.exe status -w <workspace>` |
| S7 | Git 历史可审计：里程碑有附注标签，每张牌独立提交且提交体含验证证据 | `git log --oneline --decorate` |
| S8 | 干净克隆可复现：`clone → bootstrap → publish` 产出可加载 mod | 临时目录实跑 |

---

## 3. 内容设计

### 3.1 定位

力量型、慢启动、越打越痛的**破甲攻城锤**。与现有 6 个角色不撞车：
铁甲偏直伤、静默偏毒、君威偏星币、死灵偏召唤、缺陷偏球、愚者偏箭；
斯拉达独占「**削甲 → 多段吃满加成 → 重击处决**」的放大器曲线，外加高风险高回报的「疾行」节奏轴。

### 3.2 三个核心机制

| 机制 | 规则 | 实现路径 | 降级方案 |
|---|---|---|---|
| **破甲 ArmorBreak**（敌方 debuff） | 每层使目标受**攻击**伤害 +1，上限 25（遗物可至 35） | 自定义 Power + `Hook.ModifyDamage` | Harmony postfix（规则允许） |
| **重击 Bash**（攻击牌关键词） | 命中带破甲目标追加 X 伤害并**眩晕**，每目标每回合一次 | `[CustomEnum]` 关键词 + 命中判定 | 无通用眩晕则改为"下次攻击伤害减半 + 移除 2 层破甲" |
| **疾行 Sprint**（自身临时 Power） | 每层攻击 +1 伤害；回合结束失去等量生命并清除 | 临时 Power + 回合结束结算 | 退化为"回合结束移除全部层数" |

**机制预算**：全池只允许这 3 个自定义机制 + 原生机制（伤害、格挡、力量、荆棘、虚弱、易伤、抽牌、能量、弃牌、力竭、Token）。
**MVP 阶段禁止引入第 4 个自定义系统**——这是控制 60 张牌工作量的硬约束。

### 3.3 牌池配比

| 分组 | 数量 | 备注 |
|---|---|---|
| 起始牌组 | 10（4 打击 + 4 防御 + 2 签名） | S1 |
| 普通 | 20 | 建立三流派可读性 |
| 罕见 | 25 | 流派核心 |
| 稀有 | 15 | 每流派 4–5 张终结技 |
| 古代牌 | 2 | 需 `ITranscendenceCard` |
| Token/状态 | 3 | `[Pool(typeof(TokenCardPool))]` |
| 多人牌 | 5（3 罕见 + 2 稀有） | M6，不阻塞 MVP |

三流派：**A 碎甲碾压**（叠破甲→高单发/重击）、**B 疾行爆发**（0 费链、抽牌、以生命换节奏）、**C 深海坚守**（格挡/荆棘/受击反击转伤害）。

> 具体每张牌的数值/升级/流派，见 [`design/cards.csv`](../design/cards.csv)（48 张已定义 + 22 张待设计）。

### 3.4 起始牌组（规格）

| 中文名 | 费 | 类型 | 效果 | 升级 |
|---|---|---|---|---|
| 打击 | 1 | 攻击 | 造成 6 伤害 | +3 |
| 防御 | 1 | 技能 | 获得 5 格挡 | +3 |
| 守卫疾行 | 0 | 技能 | 获得 2 层疾行；抽 1 | 3 疾行 |
| 逆流重击 | 1 | 攻击 | 5 伤害；施加 2 破甲；重击 3 | 8 / 3 / 重击 4 |

角色 HP **80**；起始遗物**三叉戟碎片**（战斗开始对所有敌人施加 2 破甲）。

### 3.5 遗物 / 药水 / 古代牌

见 [`design/relics.csv`](../design/relics.csv)（9 件）、[`design/potions.csv`](../design/potions.csv)（3 瓶）；
古代牌 2 张：逆流重击 →（Archaic Tooth）深渊裂地；群潮霸主（Dusty Tome）。

### 3.6 文本

`characters.json` 需含 `shortTitle`（beta 113 起必需）与 `aromaPrinciple`；
`ancients.json` MVP 交付 Architect 1 段 + Neow 1 段，其余 7 位古代者 M6 补齐。
**中文第一语言，英文同步**（英文需人工润色，禁止机翻腔）。

---

## 4. 工程架构

```
SlardarMod/                 模板工程（.sln / .csproj / project.godot / export_presets.cfg）
  SlardarMod.json           manifest（id/name/version/has_pck/has_dll/min_game_version/dependencies/affects_gameplay）
  Directory.Build.props     GodotPath（指向 .tools\MegaDot）、Publicize
  SlardarModCode/           C# 源码（Character/ Cards/ Relics/ Potions/ Powers/ Patches/）
  SlardarMod/               mod 资源根：localization/、images/（res://SlardarMod/…）
design/                     规格源（cards/relics/potions/art-manifest.csv）
docs/                       本文 + 事实基线 + 运行手册 + Git 规范 + 兼容矩阵 + 第三方教程归档
scripts/                    工具链、下载、构建发布、占位图、PCK 提取、截图/点击自动化
.tools/                     ★ gitignore：.NET SDK、MegaDot、GDRE、NuGet 缓存
assets_local/               ★ gitignore：Dota2/AI 素材，永不入库
```

**打包链路（当前）**：`publish.ps1` → `dotnet publish` → `GodotPublish` → MegaDot `--export-pack`
→ 复制 `json/dll/pdb/pck` 到 `<游戏>\mods\SlardarMod\`。
`-Quick` 走 `BSchneppe.StS2.PckPacker`（无 Godot，秒级，仅适合占位素材自查）。

**出牌约定**：`OnPlay` 内只用 Commands（`DamageCmd.Attack` / `CreatureCmd.GainBlock` / `PowerCmd.Apply<T>`），
绝不直接改数值字段；跨牌状态用 `[SavedProperty]`；随机一律用游戏内 RNG（多人一致），禁用 `System.Random`。

---

## 5. 分阶段实施与 DoD

### Phase 1 — 机制骨架（下一个里程碑，M1）
1. **K1 破甲**：自定义 Power + `ModifyDamage` 挂接；验证：给敌人 5 层破甲后，5 伤害牌打出 10。
2. **K2 重击**：`[CustomEnum]` 关键词 + 命中判定；30 分钟 spike 确认"眩晕"API，不通则走降级方案。
3. **K3 疾行**：临时 Power + 回合结束按层数掉血；验证：3 层疾行 → 攻击 +3、回合结束掉 3 血。

**DoD**：三个机制各有一条可复现的 dev console 步骤写入 `docs/runbook.md`；各一个提交；`verify.ps1` 退出码 0。

### Phase 2 — 起始牌组 + 20 张普通牌（M2）
先补全 `design/cards.csv` 规格 → 每张牌闭环：写码 → `verify.ps1` → 游戏内打出 → 双语文本 → **单卡提交**。
**DoD**：S1 达成；30 张牌图鉴显示无误；A0 能打到第一幕 Boss。

### Phase 3 — 罕见 25 + 稀有 15 + 古代牌 2（M3）
先 10 张签名牌，再按三流派补 22 张（设计规则见 §3.2 机制预算）。
**DoD**：60 张牌池齐；S2；A0 通关一次。

### Phase 4 — 遗物 / 药水 / 文本 / 视觉占位（M4）
9 遗物（含 `GetUpgradeReplacement()` 升级链）+ 3 药水 + 中英双语 + 疾行 HUD（BaseLib `AddedNode`）+ 角色立绘占位。
**DoD**：S5；每件遗物实战触发一次并记录。

### Phase 5 — 平衡与测试（M5）
按 §7 矩阵跑；数值改动单独提交并写理由。
**DoD**：S3、S4。

### Phase 6 — 美术替换与发布（M6）
AI/委托素材替换全部占位 → `art-manifest.csv` 全部 `final` → 补 5 张多人牌 → 联机冒烟 → 上传 Workshop。
**DoD**：S6。

---

## 6. AI 驱动开发协议（本项目最重要的执行纪律）

1. **先查后写**：可信来源只有三处——反编译的 `sts2.dll`、BaseLib 源码/Wiki、`docs/thirdparty-tutorial-notes.md` 中已核实的条目。
   查到的签名立即写入 `docs/api/*.md` 作为跨会话记忆。
2. **单步闭环**：一次只做 1 张牌/1 个机制；写码 → `verify.ps1` → 游戏内实测 → 提交。禁止批量盲写。
3. **双门禁**：编译器 0 error + `godot.log` 无本 mod 异常。两道都过才算完成。
4. **失败签名速查**（见 runbook）：mod 标红=初始化异常；牌卡屏幕中央=`OnPlay` 异常；图鉴牌堆左上角=本地化缺失。
5. **合规红线机器化**：禁 `Assembly.LoadFrom` / `LoadResourcePack` / `DynamicMethod` / `DllImport` / `Process.Start`。
6. **游戏更新后**：先 `git tag game-<版本>`，在 `compat/<版本>` 分支适配，更新 00-facts 与 compat-matrix。
7. **AI 不做**：最终美术、手感调优、版权判断、账号上传。

---

## 7. 测试矩阵

| 层级 | 内容 | 通过标准 |
|---|---|---|
| 单卡 | 60 张逐张 console 生成并打出 | 数值与文本一致，无异常栈 |
| 机制回归 | 破甲上限、疾行结算致死、重击每回合一次、眩晕与 Boss 交互 | 步骤写入 runbook |
| 集成 | 3 次完整 run（A0/A5/A10） | 无阻断性 bug；S3/S4 |
| 文本 | 双语全量 + 自定义关键词 tooltip | 日志零缺失告警 |
| pck 内容 | GDRE 检查：不含 `.cs`、含本地化 | `verify.ps1` 通过 |
| 兼容 | 与 BaseLib 版本、1 个常见第三方 mod 共存 | 能正常开局 |
| 联机 | 本地双开 `-fastmp` | 无 desync（M6） |
| 可复现 | 干净目录 clone → bootstrap → publish | 产出可加载 mod（S8） |

---

## 8. 风险登记

| 风险 | 影响 | 对策 |
|---|---|---|
| **版权**：Dota 2 素材属 Valve | Workshop 拒审/下架 | 官方素材只进 `assets_local/`（gitignore）；发布前全换原创/AI；`art-manifest.csv` 全 `final` 作自查凭据；角色名沿用致敬式命名 |
| EA 破坏性更新（月更/周更） | mod 失效 | `compat/<版本>` 分支 + `game-*` 标签 + `min_game_version` |
| 眩晕 API 与预期不符 | K2 受阻 | Phase 1 先 spike，预备降级（§3.2） |
| 自定义角色战斗立绘 | 最贵单项 | 先复用现有 Spine 占位，M6 再做 |
| 60 张牌工作量 | 排期滑 | 模板化 + 签名词优先；csv 先规格后实现 |
| 破甲 × 多段数值爆炸 | 平衡崩 | 上限 25/35、叠甲成本递增、每周数值复盘 |
| 本机网络受限（脚本通道被拦） | 下载类动作失败 | 用 `git` 或人工浏览器下载（见 00-facts §8.1） |
| UI 注入受限 | 无法自动验收 UI | 用 `scripts/click-post.ps1`（PostMessage） |
| D 盘空间（~19 GB） | 塞满 | 工具链/解包/仓库全在 C 盘 |

---

## 9. 排期（每周 10–15 h 人工监督 + AI 编码）

| 周 | 里程碑 | 产出 | Git 动作 |
|---|---|---|---|
| W1 | M0 ✅ / M1 | 环境 + 三机制 | `v0.1.0-m0`（已打）/ `v0.1.0-m1` |
| W2–W3 | M2 | 起始组 + 20 普通 | `v0.2.0-m2` |
| W4–W6 | M3 | 60 张 + 2 古代牌 | `v0.5.0-m3` |
| W7 | M4 | 9 遗物 + 3 药水 + 双语 | `v0.9.0-m4` |
| W8 | M5 | 3 次完整 run 修复 | `v0.9.0-m5` |
| W9 | M6 | 美术 + Workshop approved | `v1.0.0` |

---

## 10. 假设

1. 基座为 **BaseLib + Alchyr 社区模板**，不自建框架。
2. 引擎 = MegaDot **4.5.1-m.14**（与游戏同版本），`min_game_version` = `0.115.0`。
3. 起始只保证**单人**；多人牌与联机测试在 M6。
4. 中文第一语言、英文同步。
5. 美术占位期可用 Dota 2 素材，但**只存在于 `assets_local/`，永不入库**。
6. 人工提供：Steam 账号（Workshop 上传）、最终美术决策、手感判断。

---

## 11. 变更记录

| 日期 | 变更 | 原因 |
|---|---|---|
| 2026-12-12 | 计划首次落盘为本文档 | 此前仅存在于对话，不便追踪 |
| 2026-12-12 | 打包链路改为 MegaDot 正式导出（PckPacker 降为 `-Quick`） | MegaDot 已成功安装 |
| 2026-12-12 | 记录 UI 注入限制与 `click-post.ps1` 方案 | SendInput 在本机无效 |
