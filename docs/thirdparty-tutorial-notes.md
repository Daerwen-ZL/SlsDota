# 第三方教程归档与核实（B 站 UP 主「烟汐忆梦_YM」六篇）

> 来源：B 站 opus 六篇《杀戮尖塔2 模组开发教程 01–06》（环境搭建 / 遗物 / 卡牌 / 药水 / 附魔 / 事件），
> 发布于 2026-03 前后（清单注释写「截止 2026-3-13」）。
> **本仓库游戏版本是 0.115.0（2026-12-10），比教程晚约 9 个月**，已观察到破坏性 API 变化。
> 本文件只做「收录 + 核实」，**不是**新的唯一事实来源；与 `docs/00-facts.md` 冲突处以实测为准并在 §3 列出。

## 0. 可信度分级（后文每条结论都带级别）

| 级别 | 含义 |
|---|---|
| **A** | 本机实测：`SlayTheSpire2.pck` 目录索引，或 `sts2.xml`（0.115.0 随包 API 文档）原文确认 |
| **B** | 与 0.115.0 不冲突、但未在本机运行时验证（多为教程经验/美术尺寸/流程建议） |
| **C** | 与当前版本冲突，或无法证实 → **禁止直接照抄**，需先按 §2/§5 处理 |

原始抓取件（JSON + 提取的 Markdown）为一次性产物，不入库；需要复查时按文末命令重新抓。

---

## 1. 六篇要点（含级别标注）

### 1.1 教程 01 · 环境搭建与模组构成

- 一个 mod = **三件同名文件**：`<id>.json` 清单 + `<id>.pck` + `<id>.dll`；pck/dll 是否必需由清单的 `has_pck`/`has_dll` 决定。**A**（与本仓库结构一致）
- 清单字段：`id` `name` `author` `description` `version` `has_pck` `has_dll` `dependencies` `affects_gameplay`。
  `affects_gameplay=false` 视为「客户端 mod」，联机不做一致性校验；加角色/卡牌等改玩法内容必须 `true`，否则联机不同步。**B**
- 清单结构随版本变化，权威位置是 `res://src/Core/Modding/ModManifest.cs`。**B**（类名在 `MegaCrit.Sts2.Core.Modding.ModManifest`，已确认存在）
- 环境必须与本体一致：.NET 9 + C# 13（由 `global.json` / 解包工程的 `sys2.csproj` 得知），版本不一致会 `CS1705`。**A**（`00-facts.md` §1 已记 net9.0 / runtime 9.0.7）
- 推荐 **MegaDot 4.5.1 分支**而非官方 Godot 4.5.1：本体依赖的类库版本可能与官方分支不同导致兼容问题。**A**（`00-facts.md` 引擎行一致）
- 入口写法：`[ModInitializer(nameof(Initialize))]` 标在**静态类**上，初始化方法必须 **static / 无参 / 无返回**。**A**
  （`sts2.xml` 原文：`ModInitializerAttribute`「Declares a class as the main entry point… we'll call the method named initializerMethod within the class」）
- 教程没写但同样重要的一条：**没有**该特性时，游戏会自己为 mod 建 Harmony 实例并 `Harmony.PatchAll`。**A**（同上 XML 原文）
- 引用依赖：`sts2.dll` + `0Harmony.dll`，取自本体 `data_sts2_<platform>\`。**A**
- 构建后用 MSBuild `AfterTargets="Build"` 把 `$(AssemblyName).dll/.pdb` 复制到 `build\`。**B**（可用，但本仓库用 `Directory.Build.props` + PckPacker 另一套流程）
- 资源包 mod（材质/贴图/本地化替换）：只要 pck 内路径与本体**完全一致**即可覆盖，图片、音效、Spine 动画同理（C# 除外）。**A**（与 Godot 的 pack 挂载语义一致）

### 1.2 教程 02 · 自定义遗物

- 所有遗物继承 `RelicModel`；类名全局唯一（ID 由大驼峰类名转 `UPPER_SNAKE_CASE`），本地化键就用这个 ID。**B**
- `RelicRarity`：`None/Starter/Common/Uncommon/Rare/Shop/Event/Ancient`。Starter/Event/Ancient 不进宝箱/精英随机池且不可被「交换类事件」选中；Shop 只在商店；Common/Uncommon/Rare 才是常规池。**B**
- 动态变量：`protected override IEnumerable<DynamicVar> CanonicalVars => [new EnergyVar(2)]`，取值 `DynamicVars.Energy.BaseValue`；字段名清单见 `DynamicVarSet.cs`。**B**
- 生效时 `Flash()` 让遗物图标闪；`PlayerCmd.GainEnergy(decimal, Player)` 发能量。**A**（签名在 XML）
- 回合钩子：
  - 教程：`public override async Task AfterSideTurnStart(CombatSide side, CombatState combatState)`，用 `combatState.RoundNumber == 1` 判首回合。
  - **0.115.0 实际：`AbstractModel.AfterSideTurnStart(CombatSide, IReadOnlyList<…>)`——第二参不是 `CombatState`**，另新增 `AfterSideTurnStartLate`。**A** → 教程写法属 **C**，必须按新签名改写，回合数从别处取。
- 遗物池（决定来源）：
  - 角色池 `IroncladRelicPool` / `SilentRelicPool` / `DefectRelicPool` / `NecrobinderRelicPool` / `RegentRelicPool`；
  - `SharedRelicPool`（**精英+商店+宝箱**都出）、`EventRelicPool`（仅问号事件）、`FallbackRelicPool`（头环兜底）、`DeprecatedRelicPool`（不参与获取）。**B**
- 池注册：教程写 `ModHelper.AddModelToPool(typeof(IroncladRelicPool), typeof(MyCustomRelic))` → **C**；
  0.115.0 XML 中只有泛型版 `ModHelper.AddModelToPool<TModel, TPool>()`。**A**（与 `00-facts.md` §5 一致）
- 改角色初始遗物：Harmony **Postfix** patch `StartingRelics` 的 **Getter**，把 `__result` 换成追加过自定义遗物的新列表（原版 `IReadOnlyList<RelicModel>` 不可变，需 `ToList()` 后重建）。**B**
- 本地化：`res://<mod_id>/localization/<lang>/relics.json`，键 `<ID>.title` / `.description` / `.flavor`；
  语言码 `eng/deu/esp/ita/jpn/kor/pol/ptb/rus/tha/tur/zhs`（12 种）。**B**
- 图标两层：**大图** `images/relics/<snake>.png`（教程建议 256×256）；**小图标**走 atlas 资源 `images/atlases/relic_atlas.sprites/<snake>.tres`（`AtlasTexture`，Region 填图标尺寸），描边走 `relic_outline_atlas.sprites/`；小图标找不到时会回退用大图。**A**（两个 `.sprites` 目录存在）/ **B**（尺寸、回退顺序）
- 已知报错：`PlatformNotSupportedException: CoreCLR 10.0.4 is not supported at HarmonyLib` → 是编辑器宿主 .NET 版本过高，改 `GodotSharp\Api\Debug\GodotPlugins.runtimeconfig.json` 锁 `net9.0`。**B**

### 1.3 教程 03 · 自定义卡牌

- 构造：`protected CardModel(int canonicalEnergyCost, CardType type, CardRarity rarity, TargetType targetType, bool shouldShowInCardLibrary = true)`。**A**（XML 签名逐字一致）
  注意：`CardType` / `CardRarity` / `TargetType` / `CardTag` / `CardKeyword` 都在命名空间 **`MegaCrit.Sts2.Core.Entities.Cards`**，教程的 using 列表里没有 `Entities.Cards`。**A**
- `CardType`：`None/Attack/Skill/Power/Status/Curse/Quest`；`CardRarity`：`None/Basic/Common/Uncommon/Rare/Ancient/Event/Token/Status/Curse/Quest`；`TargetType`：`None/Self/AnyEnemy/AllEnemies/RandomEnemy/AnyPlayer/AnyAlly/AllAllies/TargetedNoCreature/Osty`。**A**
- `CardTag`：`None/Strike/Defend/Minion/OstyAttack/Shiv`；`CardKeyword`：`None/Exhaust/Ethereal/Innate/Unplayable/Retain/Sly/Eternal`。**A**
- 重写面：`OnPlay(PlayerChoiceContext, CardPlay)`、`OnUpgrade()`、`IsPlayable`（可 lambda）、`ShouldGlowGoldInternal`、`OnTurnEndInHand(PlayerChoiceContext)`。**A**（XML 均有成员）
- 伤害链：`DamageCmd.Attack(decimal)` 或 `(CalculatedDamageVar)` → `AttackCommand`：
  `FromCard/FromOsty/FromMonster`、`Targeting(Creature)`、`TargetingAllOpponents(CombatState)`、`TargetingRandomOpponents(CombatState, bool)`、`WithHitFx(vfx, sfx, tmpSfx)`、`WithHitCount(int)`、`Execute(ctx)`（必须最后调用且已指定来源与目标）。**A**（`Attack` 重载）/ **B**（各链式方法名与顺序）
- 施加能力：教程 `await PowerCmd.Apply<WeakPower>(target, amount, source, this)` → **C**；
  0.115.0 的 `PowerCmd.Apply<T>` 首参是 `PlayerChoiceContext`（另有 `IEnumerable<Creature>` 批量重载与非泛型 `Apply(PlayerChoiceContext, PowerModel, …)`）。**A**
- 直接伤害（不受格挡/加成影响）：`CreatureCmd.Damage(ctx, creature, amount, ValueProp, sourceModel)`；
  `ValueProp` 组合：`Unblockable`（不可格挡）/`Unpowered`（不吃增益减益）/`Move`（常规伤害，参与修正）/`SkipHurtAnim`。**B**
- `Cmd.Wait(0.25f)` 做停顿。**B**
- 抽牌 `CardPileCmd.Draw(ctx, 2, player)`。**B**
- 选牌：`CardSelectCmd.FromHand(ctx, player, CardSelectorPrefs, Func<CardModel,bool>, AbstractModel)`
  —— **A**（XML 五参签名逐字一致），`CardSelectorPrefs` 在 `Core.CardSelection` 命名空间；
  `CardSelectorPrefs(prompt, selectCount)` / `(prompt, min, max)`；内置 prompt：`Transform/Exhaust/Remove/Enchant/Discard/UpgradeSelectionPrompt`。**B**
  变体：`FromHandForUpgrade`、`FromHandForDiscard`（只负责选，升级/丢弃要自己再调 `UpgradeInternal()` / `CardCmd.Discard`）。**B**
- 卡池：`ColorlessCardPool`、`IroncladCardPool`、`SilentCardPool`、`DefectCardPool`、`NecrobinderCardPool`、`RegentCardPool`、`CurseCardPool`、`QuestCardPool`、`StatusCardPool`、`TokenCardPool`、`EventCardPool`。**B**（池名与 atlas 目录名 `colorless/curse/defect/event/ironclad/necrobinder/quest/regent/silent/status/token` 一致，后者 **A**）
- 卡图两层：atlas 小图 `images/atlases/card_atlas.sprites/<pool>/<snake>.tres`；大图 `images/packed/card_portraits/<pool>/<snake>.png`（建议 1000×760 或同比例）。**A**（路径存在）/ **B**（尺寸）
- 本地化 `cards.json`：`<ID>.title` / `<ID>.description`，支持 `{Damage:diff()}`（升级前后差异显示）、`{WeakPower:diff()}`。**B**

### 1.4 教程 04 · 自定义药水

- 继承 `PotionModel`，覆写 `Rarity`(`None/Common/Uncommon/Rare/Event/Token`)、`Usage`(`None/CombatOnly/AnyTime/Automatic`)、`TargetType`、`OnUse(PlayerChoiceContext, Creature?)`。**B**（类型存在 **A**）
- 三种典型：战斗 AoE 伤害药水（`CreatureCmd.Damage(ctx, Owner.Creature.CombatState.HittableEnemies, …)`）、自我增益药水、**死亡拦截**自动药水。**B**
- 死亡拦截靠 `ShouldDie(Creature)` 返回 false 阻止死亡 + `AfterPreventingDeath(Creature)` 事后触发（自动消耗并复活）。
  两者都在 **`AbstractModel`** 上（药水继承可用）。**A**（XML 中为 `AbstractModel.ShouldDie` / `AbstractModel.AfterPreventingDeath`）
- `CanBeGeneratedInCombat => false`：战斗内随机产药（如「炼制药水」）不会抽到它。**B**
- 药水池：`SharedPotionPool`、五个角色池、`EventPotionPool`、`TokenPotionPool`、`DeprecatedPotionPool`。**B**
- 图标：教程给 `images/potions/<snake>.tres`、`potion_outline_atlas.sprites/<snake>.tres`、`images/potions/<snake>.png`。
  → **C**：本体实际大图在 `images/potions/large/<snake>.png`，且**没有** `images/potions/outline/` 目录；两个 atlas `.sprites` 目录确实存在。**A**
- 本地化 `potions.json`：`<ID>.title` / `<ID>.description`。**B**

### 1.5 教程 05 · 自定义附魔

- 继承 `EnchantmentModel`，覆写 `ShowAmount`、`HasExtraCardText`、`CanEnchantCardType(CardType)`、`CanEnchant(CardModel)`、`OnEnchant()`、`RecalculateValues()`、`OnPlay(PlayerChoiceContext, CardPlay?)`、`EnchantDamageAdditive(decimal, ValueProp)`、`EnchantBlockAdditive`。`Amount` = 附魔层数。**A**（`EnchantDamageAdditive` 签名逐字一致）/ **C**（`RecalculateValues` 在 0.115.0 XML 中查不到，可能改名或未收文档，需反射确认）
- 施加附魔：`CardCmd.Enchant<T>(CardModel, decimal)`。**A**
- 本地化 `enchantments.json`：`<ID>.title` / `.description` / `.extraCardText`，可写 `[gold]…[/gold]`。**B**
- 图标 `images/enchantments/<snake>.png`。**A**
- 控制台调试：`` ` `` 开控制台，`enchant <附魔ID> <层数> <手牌索引>`。**B**

### 1.6 教程 06 · 自定义事件与先古之民

- `EventModel`：`CanonicalVars`（`StringVar`/`GoldVar`）、`GenerateInitialOptions()` 返回 `List<EventOption>`、
  `new EventOption(this, 回调, InitialOptionKey("KEY"))`（可加第 4 参 `HoverTipFactory.FromRelic<T>()` 显示图标）、
  `SetEventFinished(L10NLookup("<ID>.pages.XXX.description"))`、`SetEventState(描述, 选项列表)` 开新一页。**A**（`InitialOptionKey` / `SetEventFinished(LocString)`）
- 注册：事件**硬编码**在 `ActModel.AllEvents`，只能用 Harmony Postfix 追加（一层 `Overgrowth`、二层 `Hive`）；
  先古之民同理改 `AllAncients`（教程示例是把 Hive 的先古之民**整体锁定**为自定义）。**B**
- 先古之民：继承 `AncientEventModel`，额外实现 `DefineDialogues()`（返回 `AncientDialogueSet`：`FirstVisitEverDialogue` / `CharacterDialogues[CharKey<T>()]` / `AgnosticDialogues`，`VisitIndex` 控制第几次见面）与 `AllPossibleOptions`。**A**（`DefineDialogues`、`AncientDialogueSet` 及其 `FirstVisitEverDialogue` 属性）
- 对话音效是 FMOD 路径（`event:/sfx/npcs/darv/darv_excited`），基本音效在 `banks/desktop/sfx.bank`。**B**
- 本地化键结构（三种文件）：
  - 事件 `events.json`：`<ID>.title`、`<ID>.pages.INITIAL.description`、`<ID>.pages.INITIAL.options.<OPT>.title|description`、`<ID>.pages.<PAGE>.description`；
  - 先古 `ancients.json`：`<ID>.title`、`<ID>.epithet`、`<ID>.pages.*`、对话 `<ID>.talk.firstVisitEver.<组>-<行>.ancient|next|char`、`<ID>.talk.<角色ID>.<组>-<行>`、通用 `<ID>.talk.ANY.<组>-<行>r`。**B**
- 先古素材**五件套**（缺一不可）：背景图 `images/events/<snake>.png`、地图图标 `images/packed/map/ancients/ancient_node_<snake>.png`、描边 `…_outline.png`、run history 头像 `images/ui/run_history/<snake>.png`（+`_outline`）、背景场景 `scenes/events/background_scenes/<snake>.tscn`。**A**（路径全部实测存在）/ **B**（「缺一不可」）
- 事件背景图原版分辨率 3440×1613。**B**

---

## 2. 与 0.115.0 的破坏性差异（照抄必炸）

| # | 教程写法 | 0.115.0 实际 | 处理 |
|---|---|---|---|
| 1 | `AfterSideTurnStart(CombatSide, CombatState)`，用 `combatState.RoundNumber` | `AfterSideTurnStart(CombatSide, IReadOnlyList<…>)`；另有 `AfterSideTurnStartLate` | 按新签名重写，回合状态另取（**A**） |
| 2 | `ModHelper.AddModelToPool(typeof(Pool), typeof(Model))` | 只有泛型 `AddModelToPool<TModel, TPool>()` | 改泛型调用（**A**） |
| 3 | `PowerCmd.Apply<WeakPower>(target, amt, src, this)` | 首参必须是 `PlayerChoiceContext` | 补 `ctx`（**A**） |
| 4 | 枚举在 `MegaCrit.Sts2.Core.Models` 下（按 using 推断） | `CardType/CardRarity/TargetType/CardTag/CardKeyword` 在 `Core.Entities.Cards` | 加 using（**A**） |
| 5 | 药水大图 `images/potions/<id>.png` | `images/potions/large/<id>.png` | 见 §3（**A**） |
| 6 | `EnchantmentModel.RecalculateValues()` | XML 无此成员 | 反射确认后再用（**C**） |

> 结论：**教程的「概念模型」（Model 树、Hook 覆写、池注册、动态变量、本地化键、atlas 两层贴图）至今成立；
> 具体签名以 `sts2.xml` 为准，不要照抄代码。**

---

## 3. 与 `docs/00-facts.md` 的冲突（以 pck 实测为准）

实测方式：`scripts/extract-game-file.ps1 -List <pattern>`（只读目录索引，不展开 2.16 GB）。

| 条目 | `00-facts.md` 现说法 | pck 实测（0.115.0） | 结论 |
|---|---|---|---|
| 卡图 | `images/card_portraits/big/<snake>.png` | **`images/card_portraits/` 整个目录不存在**；原版在 `images/packed/card_portraits/<pool>/<snake>.png` | 00-facts 该条需更正；`images/card_portraits/…` 是本 **mod 工程侧**自定义路径（`SlardarMod/SlardarMod/images/card_portraits/card.png`） |
| 遗物图 | `images/relics/<name>.png`（94×94）+ `images/relics/big/<name>.png`（256×256） | `images/relics/<name>.png` 存在；**`images/relics/big/` 不存在** | 大图应为 `images/relics/<name>.png`，小图标走 atlas（与教程一致） |
| 药水图 | `images/potions/<name>.png`（256）+ `images/potions/outline/<name>.png` | 只有 `images/potions/large/<name>.png`、`images/potions/potion_pop_up/`、`images/potions/missing_potion.png`；**无 `outline/`** | 两处都需更正；`outline/` 是本 mod 工程侧路径 |
| 侧车文件 | 「Godot 4 要求图片旁有 `*.import`（**必须提交**）」 | 源码树里**没有**任何 `.import`，而构建出的 `SlardarMod.pck` 内既有 `*.png.import` 也有 `.godot/imported/*.ctex` | 侧车由打包环节生成（PckPacker），**不需要手工提交**；本条需改写 |
| 贴图格式 | （未记） | 本体 pck **不含裸 PNG**，只有 `*.png.import` + `.godot/imported/<name>.png-<md5>.ctex` | 新增贴图必须经导入（生成 ctex）；「往 pck 里塞 PNG」不等于可用 |
| 能力图 | `images/powers/<name>.png` + `images/powers/big/` | `images/powers/<name>.png` 存在 | `big/` 未单独验证（仅知 `images/powers/big/` 未在首批结果出现） |
| 档案路径 | `res://localization/<lang>/<表>.json` | 未复核 | 与教程的 `res://<mod_id>/localization/…` 可能是「本体 vs mod」两套；待验证 |

---

## 4. 对本仓库（SlardarMod）的直接动作

1. **池注册**统一改泛型 `ModHelper.AddModelToPool<TModel, TPool>()`（若现有代码用了 typeof 版，属编译期就会暴露的问题）。
2. **能力施加**（`PowerCmd.Apply<T>`）补 `PlayerChoiceContext`；**遗物回合钩子**按 `IReadOnlyList` 新签名改写（若已实现，需回归）。
3. **新增贴图**：确认 PckPacker 会为其生成 `.import` + `.ctex`；不要假设「放 PNG 就生效」，验收标准是游戏内实际显示。
4. **路径命名**保持 mod 侧现有约定（`images/relics/`、`images/potions/`、`images/potions/outline/`、`images/powers/`、
   `images/card_portraits/`、`images/charui/`），**不要**照搬原版 `packed/` 与 `large/` 结构——除非实测证明游戏按原版路径查找 mod 资源。
5. 事件/先古之民注册走 Harmony patch `AllEvents` / `AllAncients`——与本仓库「禁 `Assembly.LoadFrom`、允许 Harmony」的红线不冲突。

## 5. 待确认清单（下一轮可验证，均可本地完成）

- [ ] 反射确认 `EnchantmentModel.RecalculateValues` 是否改名/移除（`sts2.dll`，用 `.tools/refscan` 思路的元数据扫描）。
- [ ] 反射列出 `AbstractModel` 上全部 Hook 与 `ModManifest` 全部字段，替换 `00-facts.md` §5 的概述。
- [ ] 实测：mod pck 内贴图放在**原版路径**（`images/potions/large/`、`images/packed/card_portraits/<pool>/`）能否被游戏读取。
- [ ] 实测：mod 侧 `localization/<lang>/` 与本体 `localization/<lang>/` 的合并优先级。
- [ ] 补记 `CardPlay`、`DynamicVarSet` 的实际成员，供动态变量命名使用。

---

## 附：重新抓取这六篇的命令

B 站 opus 页面直接抓会撞验证码，需走 WBI 签名的官方 API
（`/x/polymer/web-dynamic/v1/opus/detail`，`w_rid` = md5(query + mixin_key)）。
临时脚本放在 `.dsh-tmp/`（不入库），流程：取 `finger/spi` 拿 buvid → 取 `nav` 的 `wbi_img` 导出 `img_key`/`sub_key`
→ 拼 `id`、`timezone_offset=-480`、`wts` 签名 → 取 JSON → 解析 `modules[MODULE_TYPE_CONTENT].module_content.paragraphs[]`
（正文节点类型是 `TEXT_NODE_TYPE_WORD`，文字在 `node.word.words`）。

| 篇 | opus id |
|---|---|
| 01 环境搭建 | 1179300682687053826 |
| 02 自定义遗物 | 1179604439936270359 |
| 03 自定义卡牌 | 1179979923167641608 |
| 04 自定义药水 | 1180032536494997541 |
| 05 自定义附魔 | 1180713881530531843 |
| 06 自定义事件 | 1180714323922649110 |
