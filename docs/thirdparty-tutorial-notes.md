# 第三方教程归档与核实（B 站 UP 主「烟汐忆梦_YM」九篇）

> 来源：B 站 opus 九篇《杀戮尖塔2 模组开发教程 01–09》
> （环境搭建 / 遗物 / 卡牌 / 药水 / 附魔 / 事件 / 能力 / 角色 / 敌怪），
> 发布于 2026-03 前后（清单注释写「截止 2026-3-13」）。
> **本仓库游戏版本是 0.115.0（2026-12-10），比教程晚约 9 个月**，已观察到破坏性 API 变化。
> 本文件只做「收录 + 核实」，**不是**新的唯一事实来源；与 `docs/00-facts.md` 冲突处以实测为准并在 §3 列出。

## 0. 可信度分级（后文每条结论都带级别）

| 级别 | 含义 |
|---|---|
| **A** | 本机实测三选一：`SlayTheSpire2.pck` 目录索引（`scripts/extract-game-file.ps1 -List`）、`sts2.xml` API 文档、**`sts2.dll` 元数据导出**（`.tools/apidump`，含参数类型） |
| **B** | 与 0.115.0 不冲突、但未在本机运行时验证（多为教程经验/美术尺寸/流程建议） |
| **C** | 与当前版本冲突，或无法证实 → **禁止直接照抄**，需先按 §2/§5 处理 |

> `sts2.xml` 只收录**带 `<summary>` 注释**的成员，所以「XML 里没有」不能证明成员不存在——
> 本文件第二版起改用 `.tools/apidump` 全量导出（10867 类型 / 12.6 万成员）核对，
> 已据此**推翻**第一版中两条由 XML 缺席推出的错误结论（见 §5 修订记录）。

原始抓取件（JSON + 提取的 Markdown）为一次性产物，不入库；需要复查时按文末命令重新抓。

---

## 1. 九篇要点（含级别标注）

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
- 池注册：教程写 `ModHelper.AddModelToPool(typeof(IroncladRelicPool), typeof(MyCustomRelic))` —— **A：0.115.0 两个重载都在**
  （`AddModelToPool<TModel, TPool>()` 与 `AddModelToPool(Type, Type)`，元数据导出确认），两种写法都能编译。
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

- 继承 `EnchantmentModel`，覆写 `ShowAmount`、`HasExtraCardText`、`CanEnchantCardType(CardType)`、`CanEnchant(CardModel)`、`OnEnchant()`、`RecalculateValues()`、`OnPlay(PlayerChoiceContext, CardPlay?)`、`EnchantDamageAdditive(decimal, ValueProp)`、`EnchantBlockAdditive`。`Amount` = 附魔层数（`int`）。**A**（`EnchantDamageAdditive` 签名、`RecalculateValues() -> void`、`ShowAmount`/`Amount` 均由元数据导出确认）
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

### 1.7 教程 07 · 自定义能力（Power / Buff）

- 一切 Buff/减益继承 `PowerModel`（基类 `AbstractModel`）。**A**
- 覆写面：`Type`（`PowerType`：`None/Buff/Debuff`，命名空间 **`Core.Entities.Powers`**，不在 `Models` 下）、
  `StackType`（`PowerStackType`：`None/Counter/Single`）、`AllowNegative`（层数可否为负；false 时归零即移除）。**A**（成员存在）/ **B**（语义）
- 教程把 `IsInstanced` 列为 `PowerModel` 属性 → **C：0.115.0 没有这个成员**。
  `PowerModel` 共 43 个属性，无 `IsInstanced`；全库 `Instanced` 只出现在 `HoverTip`/`CardHoverTip` 上。
- 触发面：`AfterCardPlayed(PlayerChoiceContext, CardPlay)`、`AfterCardPlayedLate`、`AfterApplied(Creature, CardModel)`、
  `AfterRemoved(Creature)`、`AfterCloned()`。**A**（前三个的签名逐字确认）
- 教程的回合结束钩子 `AfterTurnEnd(PlayerChoiceContext, CombatSide)` → **C：不存在**。
  0.115.0 实为 `AfterSideTurnEnd(PlayerChoiceContext, CombatSide, IEnumerable<Creature>)`（另有 `BeforeSideTurnEndVeryEarly/Early/BeforeSideTurnEnd`、`AfterSideTurnEndLate`）。**A**
- 常用命令：`PowerCmd.Decrement(PowerModel)` 减一层；`CreatureCmd.GainBlock(Creature, decimal, ValueProp, …)` 给格挡。**A**
- 本地化 `powers.json`：`<ID>.title`、`<ID>.description`、**`<ID>.smartDescription`**（带动态变量的那条，
  对应 `PowerModel.SmartDescription` / `HasSmartDescription` 属性）。**A**（属性）/ **B**（键名格式）
- 图标两层：小图 `images/atlases/power_atlas.sprites/<snake>.tres`、大图 `images/powers/<snake>.png`（教程建议 256×256）。**A**（路径）/ **B**（尺寸）
- 控制台：`power <能力ID> <层数> <目标>`，单人时目标 `0` = 玩家。**B**

### 1.8 教程 08 · 自定义角色（最重的一篇）

一个可玩角色要同时新增 **4 个 Model** 并逐个挂进 `ModelDb` 的硬编码集合：
`CardPoolModel`、`RelicPoolModel`、`PotionPoolModel`、`CharacterModel`，
分别 patch `ModelDb.AllCardPools` / `AllRelicPools` / `AllPotionPools` / `AllCharacters` 的 **Getter**。**A**（四个属性都在 `ModelDb` 上）

- `CardPoolModel`：`Title`（决定卡图目录名）、`EnergyColorName`、`CardFrameMaterialPath`、`DeckEntryCardColor`、
  `EnergyOutlineColor`、`IsColorless`、`GenerateAllCards() -> CardModel[]`。**A**（全部存在，含 `IsColorless`）
- 卡池配套资源：能量图标 `images/atlases/ui_atlas.sprites/card/energy_<EnergyColorName>.tres`、
  富文本能量小图 `images/packed/sprite_fonts/<EnergyColorName>_energy_icon.png`、
  卡框材质 `materials/cards/frames/<CardFrameMaterialPath>_mat.tres`（HSV 偏移着色器；原版模板 `scenes/cards/card.tscn`）。**A**（目录与 `card_frame_*.tres` 存在）/ **B**（拼路径规则）
- `RelicPoolModel`：`EnergyColorName`、`LabOutlineColor`、`GenerateAllRelics()`；
  `PotionPoolModel` 同构（`GenerateAllPotions()`）。**A**
- `CharacterModel` 必填面（**全部 A**）：`Gender`（`CharacterGender`：`Neutral/Feminine/Masculine`）、`UnlocksAfterRunAs`、
  `NameColor`、`StartingHp`、`StartingGold`、`CardPool`/`PotionPool`/`RelicPool`、`StartingDeck`/`StartingRelics`（另有 `StartingPotions`）、
  `AttackAnimDelay`/`CastAnimDelay`、`EnergyLabelOutlineColor`、`DialogueColor`、`MapDrawingColor`、
  `RemoteTargetingLineColor`/`RemoteTargetingLineOutline`、`GetArchitectAttackVfx()`、`CharacterSelectSfx`/`CharacterTransitionSfx`。
- 资源清单（`<snake>` = 角色 ID 小写；**A** 实测存在）：
  `scenes/creature_visuals/<snake>.tscn`、`scenes/ui/character_icons/<snake>_icon.tscn`、
  `scenes/combat/energy_counters/<snake>_energy_counter.tscn`、`scenes/merchant/characters/`、`scenes/rest_site/characters/`、
  `scenes/vfx/card_trail_<snake>.tscn`、`images/ui/top_panel/character_icon_<snake>.png`（+`_outline`）、
  `scenes/screens/char_select/char_select_bg_<snake>.tscn`、`images/packed/character_select/char_select_<snake>.png`（+`_locked`）、
  `images/packed/map/icons/map_marker_<snake>.png`、
  `images/ui/hands/multiplayer_hand_<snake>_{point,rock,paper,scissors}.png`、`materials/transitions/<snake>_transition_mat.tres`。
- 音效（FMOD）：`event:/sfx/characters/<snake>/<snake>_{attack,cast,die}`；缺失时可覆写
  `CharacterSelectSfx`/`CharacterTransitionSfx` 借原版。**B**
- 场景结构是硬约束：`NCreatureVisuals`(Node2D) 根 + `%Visuals`/`%Bounds`/`%IntentPos`/`%CenterPos`；
  `NEnergyCounter`(Control) 根 + `%BurstBack`/`%Layers`/`%RotationLayers`/`%BurstFront`/`Label(MegaLabel)`；
  `NCardTrailVfx` 根 + `NCardTrail`(Line2D)。**A**（基类实测：`NCreatureVisuals : Godot.Node2D`、`NEnergyCounter : Godot.Control`、
  `NCardTrail : Godot.Line2D`、`NCardTrailVfx : Godot.Node2D`、`MegaLabel : Godot.Label` 位于 `MegaCrit.Sts2.addons.mega_text`）
  - **修正**：教程把 `NCardTrailVfx` 画成 `Control`，实际基类是 **`Node2D`**。**C**
- MegaLabel 两种接法：自建 `partial class CustomMegaLabel : MegaLabel` 当占位（简单）；或把原版 `res://addons/mega_text/`
  复制进项目 `addons/` 并在项目设置启用插件（导出时要忽略 `addons/*`，否则重复定义）。**B**
- **决定性坑**：本体用 `AssemblyLoadContext.LoadFromAssemblyPath` 加载 mod 程序集，绕过 Godot 的脚本检索，
  带脚本的场景实例化时会找不到程序集。修法——在 Initializer 里调：
  `Godot.Bridge.ScriptManagerBridge.LookupScriptsInAssembly(Assembly.GetExecutingAssembly());`
  **A**（`GodotSharp.dll` 元数据确认 `LookupScriptsInAssembly(Assembly) -> void` 存在；它在 GodotSharp 而非 sts2）
- Spine：Godot 不识别 Spine，需在 mod 根建 `bin/` 放 Godot-Spine 的 GDExtension，重启编辑器生效；JSON 素材后缀改成 `.spine-json`。**B**
- 本地化 `characters.json`：`<ID>.title/.description/.titleObject/.pronounObject/.possessiveAdjective/.pronounPossessive/.pronounSubject/.cardsModifierTitle/.cardsModifierDescription/.eventDeathPrevention/.unlockText/.banter.*`。**B**

### 1.9 教程 09 · 自定义敌怪与遭遇

- 一个「能遇到」的敌怪 = `MonsterModel` 子类 + `EncounterModel` 子类。**A**
- `MonsterModel`：`MinInitialHp`/`MaxInitialHp`、`GenerateMoveStateMachine() -> MonsterMoveStateMachine`、
  `BeforeRemovedFromRoom()`、`Creature`。**A**
- 状态机类型都在 `MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine`（**命名空间与最外层类型同名**）：
  `MonsterMoveStateMachine(List<MonsterState>, 初始 MonsterState)`、`MoveState(stateId, onPerform, params AbstractIntent[])`、
  `MonsterState.FollowUpState`、`RandomBranchState` + `AddBranch(state, cooldown, MoveRepeatType, weight)`、
  `ConditionalBranchState` + `AddState(state, Func<bool>)`。**A**（类型/方法存在；`MoveRepeatType` 四个值
  `CanRepeatForever/CanRepeatXTimes/CannotRepeat/UseOnlyOnce` 逐字一致）
- 意图（`Core.MonsterMoves.Intents`）：`SingleAttackIntent`、`MultiAttackIntent`（两者都继承 `AttackIntent`）、
  `DefendIntent`、`BuffIntent`、`DebuffIntent`、`StatusIntent`、`HealIntent`、`SummonIntent`、`EscapeIntent`、`StunIntent`、`UnknownIntent`。**A**（前 5 个实测）/ **B**（其余）
- 攻击：`DamageCmd.Attack(decimal).FromMonster(this).WithAttackerAnim("Attack", 0.2f).WithHitFx(…).Execute(null)`。**B**（`Attack` 签名 **A**；链式方法名 B）
- `EncounterModel`：`RoomType`（`Unassigned/Monster/Elite/Boss/Treasure/Shop/Event/RestSite/Map`，命名空间 `Core.Rooms`）、
  `IsWeak`、`AllPossibleMonsters`、`GenerateMonsters()`（返回 `(MonsterModel, 槽位名)` 列表；另有 `GenerateMonstersWithSlots(IRunState)`）。**A**
- 注册：patch 对应 `ActModel` 的 **`GenerateAllEncounters` 方法**（普通方法 Postfix，不是 Getter），如 `Overgrowth.GenerateAllEncounters`。**A**
- 站位：`scenes/encounters/<snake>.tscn` 里的 `Marker2D` 节点名即槽位 ID；`GenerateMonsters` 第二元素填它，`null` = 默认站位。**B**
- 本地化：`monsters.json` 用 `<ID>.name`、`<ID>.moves.<状态ID>.title`；`encounters.json` 用 `<ID>.title`、`<ID>.loss`。**B**
- 音效：`event:/sfx/enemy/enemy_attacks/<snake>/<snake>_{attack,cast,die}`。**B**
- 控制台：`fight <遭遇ID>`。**B**

---

## 2. 与 0.115.0 的破坏性差异（照抄必炸）

| # | 教程写法 | 0.115.0 实际 | 处理 |
|---|---|---|---|
| 1 | `AfterSideTurnStart(CombatSide, CombatState)`，用 `combatState.RoundNumber` | `AfterSideTurnStart(CombatSide, IReadOnlyList<…>)`；另有 `AfterSideTurnStartLate` | 按新签名重写，回合状态另取（**A**） |
| 2 | `PowerCmd.Apply<T>(target, amt, src, card)`（4 参） | `Apply<T>(PlayerChoiceContext, Creature\|IEnumerable<Creature>, decimal, Creature, CardModel, bool)`（6 参，**首参 ctx**） | 补 `ctx`（**A**） |
| 3 | `AfterTurnEnd(PlayerChoiceContext, CombatSide)`（07 的能力钩子） | 不存在；实为 `AfterSideTurnEnd(ctx, CombatSide, IEnumerable<Creature>)` | 改名加参（**A**） |
| 4 | `PowerModel.IsInstanced`（07） | 不存在（43 个属性中无） | 换实现方式（**A**） |
| 5 | 枚举都在 `MegaCrit.Sts2.Core.Models` 下 | `CardType/CardRarity/TargetType/CardTag/CardKeyword` → `Core.Entities.Cards`；`RelicRarity` → `Core.Entities.Relics`；`PowerType/PowerStackType` → `Core.Entities.Powers`；`PotionRarity/PotionUsage` → `Core.Entities.Potions`；`RoomType` → `Core.Rooms` | 逐个加 using（**A**） |
| 6 | 药水大图 `images/potions/<id>.png` | `images/potions/large/<id>.png` | 见 §3（**A**） |
| 7 | `CreatureCmd.Damage(ctx, creature, amt, props, source, null)`（04/05） | 存在重载为 `(ctx, Creature, decimal, ValueProp, CardModel, CardPlay)`；教程第 5 参传的是 `Creature` | 按重载改实参（**A**） |
| 8 | `NCardTrailVfx : Control`（08 场景树） | `NCardTrailVfx : Godot.Node2D` | 场景根节点类型改 Node2D（**A**） |
| 9 | ~~`AddModelToPool(typeof,typeof)` 已删除~~ | **两个重载都在**（`<TModel,TPool>()` 与 `(Type,Type)`） | 第一版结论有误，已改（**A**） |
| 10 | ~~`EnchantmentModel.RecalculateValues` 可能改名~~ | **存在**：`RecalculateValues() -> void` | 第一版结论有误，已改（**A**） |

> 结论：**教程的「概念模型」（Model 树、Hook 覆写、池注册、动态变量、本地化键、atlas 两层贴图）至今成立；
> 具体签名以 `.tools/apidump` 的元数据导出为准（次要来源 `sts2.xml`），不要照抄教程代码。**

---

## 3. 与 `docs/00-facts.md` 的冲突（以 pck 实测为准）

实测方式：`scripts/extract-game-file.ps1 -List <pattern>`（只读目录索引，不展开 2.16 GB）。

> ✅ **状态：这 5 条已在 `00-facts.md` §6 按实测改写**（原「路径」小节换成「原版路径 / mod 工程路径」两栏 + 贴图格式说明）。
> 下表保留为**修正依据**，不是待办。

| 条目 | 旧说法 | pck 实测（0.115.0） | 结论 |
|---|---|---|---|
| 卡图 | `images/card_portraits/big/<snake>.png` | **`images/card_portraits/` 整个目录不存在**；原版在 `images/packed/card_portraits/<pool>/<snake>.png` | 旧说法把 **mod 工程侧路径**当成了原版路径（`SlardarMod/SlardarMod/images/card_portraits/card.png`） |
| 遗物图 | `images/relics/<name>.png`（94×94）+ `images/relics/big/<name>.png`（256×256） | `images/relics/<name>.png` 存在；**`images/relics/big/` 不存在** | 原版大图 = `images/relics/<name>.png`，小图标走 atlas（与教程一致） |
| 药水图 | `images/potions/<name>.png` + `images/potions/outline/<name>.png` | 只有 `images/potions/large/<name>.png`、`images/potions/potion_pop_up/`、`images/potions/missing_potion.png`；**无 `outline/`** | 原版是 `large/`，`outline/` 属 mod 侧约定 |
| 侧车文件 | 「Godot 4 要求图片旁有 `*.import`（**必须提交**）」 | 源码树里**没有**任何 `.import`，而构建出的 `SlardarMod.pck` 内既有 `*.png.import` 也有 `.godot/imported/*.ctex` | 分流程：PckPacker 流程不需要手工提交（打包时生成）；MegaDot 编辑器流程会生成 `*.import`/`*.uid` 且应入库 |
| 贴图格式 | （未记） | 本体 pck **不含裸 PNG**，只有 `*.png.import` + `.godot/imported/<name>.png-<md5>.ctex` | 新增贴图必须经导入（生成 ctex）；「往 pck 里塞 PNG」不等于可用 |
| 能力图 | `images/powers/<name>.png` + `images/powers/big/` | `images/powers/<name>.png` 存在，`images/powers/big/` 不存在 | 同上，`big/` 是 mod 侧约定 |
| 档案路径 | `res://localization/<lang>/<表>.json` | 未复核 | 与教程的 `res://<mod_id>/localization/…` 可能是「本体 vs mod」两套；仍待验证 |

---

## 4. 对本仓库（SlardarMod）的直接动作

1. **池注册**：`AddModelToPool` 两种重载都能用，不必强制改泛型（第一版说的「只能泛型」是错的）。
2. **能力施加**（`PowerCmd.Apply<T>`）必须补 `PlayerChoiceContext`；**能力/遗物的回合钩子**用
   `AfterSideTurnEnd(ctx, side, IEnumerable<Creature>)`，`PowerModel` 上不要写 `AfterTurnEnd`/`IsInstanced`。
3. **角色线（若要做 Slardar 角色）**先补 `CharacterModel` + 三个池 + 四类 patch，并在 Initializer 里加
   `ScriptManagerBridge.LookupScriptsInAssembly(...)`——否则带脚本的场景一律实例化失败。
4. **新增贴图**：确认 PckPacker 会为其生成 `.import` + `.ctex`；不要假设「放 PNG 就生效」，验收标准是游戏内实际显示。
5. **路径命名**保持 mod 侧现有约定（`images/relics/`、`images/potions/`、`images/potions/outline/`、`images/powers/`、
   `images/card_portraits/`、`images/charui/`），**不要**照搬原版 `packed/` 与 `large/` 结构——除非实测证明游戏按原版路径查找 mod 资源。
6. 事件/先古之民/遭遇注册走 Harmony patch（`AllEvents`/`AllAncients`/`GenerateAllEncounters`）——与本仓库「禁 `Assembly.LoadFrom`、允许 Harmony」的红线不冲突。

## 5. 待确认清单

已完成（本轮）：

- [x] 用元数据导出核实 API 面 —— 新增 `.tools/apidump`（不入库），导出 `sts2-api.txt`（10867 类型 / 12.6 万成员）
      与 `godotsharp-api.txt`；据此**修正了第一版的两条错误结论**（`AddModelToPool(Type,Type)` 存在、
      `EnchantmentModel.RecalculateValues` 存在）。
- [x] 列出 `PowerModel` / `CharacterModel` / `CardPoolModel` / `RelicPoolModel` / `PotionPoolModel` / `MonsterModel` /
      `EncounterModel` 的实际成员与签名。

仍未做：

- [ ] 元数据导出里少数签名显示 `unparsed/0x1f`（`cmod_reqd`/泛型 TypeSpec 未解），需补解码器才能覆盖 `AfterSideTurnStart`、
      `CreatureCmd.Damage` 等；目前这些以 `sts2.xml` 交叉确认。
- [ ] 实测：mod pck 内贴图放在**原版路径**（`images/potions/large/`、`images/packed/card_portraits/<pool>/`）能否被游戏读取。
- [ ] 实测：mod 侧 `localization/<lang>/` 与本体 `localization/<lang>/` 的合并优先级。
- [ ] 补记 `CardPlay`、`DynamicVarSet` 的实际成员，供动态变量命名使用。
- [ ] `PowerModel` 的单/多实例语义（原 `IsInstanced` 的替代物）究竟由什么控制。

---

## 附：重新抓取这些文章的命令

B 站 opus 页面直接抓会撞验证码，需走 WBI 签名的官方 API
（`/x/polymer/web-dynamic/v1/opus/detail`，`w_rid` = md5(query + mixin_key)）。
临时脚本放在 `.tools/tmp/`（`.tools/` 已被 `.gitignore` 排除），流程：取 `finger/spi` 拿 buvid → 取 `nav` 的 `wbi_img`
导出 `img_key`/`sub_key` → 拼 `id`、`timezone_offset=-480`、`wts` 签名 → 取 JSON →
解析 `modules[MODULE_TYPE_CONTENT].module_content.paragraphs[]`（正文节点类型是 `TEXT_NODE_TYPE_WORD`，文字在 `node.word.words`）。
注意：B 站 API 走 Python 的 `urllib` + `ssl` 需 `check_hostname=False/verify_mode=CERT_NONE`（本机无根证书库）。

| 篇 | opus id |
|---|---|
| 01 环境搭建 | 1179300682687053826 |
| 02 自定义遗物 | 1179604439936270359 |
| 03 自定义卡牌 | 1179979923167641608 |
| 04 自定义药水 | 1180032536494997541 |
| 05 自定义附魔 | 1180713881530531843 |
| 06 自定义事件 | 1180714323922649110 |
| 07 自定义能力 | 1181126133981118470 |
| 08 自定义角色 | 1182961747166756931 |
| 09 自定义敌怪/遭遇 | 1183380755590414377 |
