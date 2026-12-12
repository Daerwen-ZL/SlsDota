# 开发计划（总体）· 斯拉达（深渊守卫）

> 本文只写**总体**进度、任务、阻塞、验收。各 Milestone 的细化计划各自成文，见 §1「计划」列。
> 命名规则：Milestone 计划文档为 `m<N>-<主题>.md`，与本文同目录。
> 内容设计 → [`../design/README.md`](../design/README.md) ｜ 环境事实 → [`../00-facts.md`](../00-facts.md)
> 操作手册 → [`../runbook.md`](../runbook.md) ｜ 已验证知识 → [`../../kb/README.md`](../../kb/README.md)

## 1. 进度

| 里程碑 | 内容 | 计划文档 | 状态 | 验收证据 |
|---|---|---|---|---|
| M0 | 工具链、Git 流程、可构建可部署的工程 | —（已完成，不建文档） | ✅ 2026-12-12 | 标签 `v0.1.0-m0`：3 mod 全部加载；角色可选、可开局、进战斗；日志 `Preloading characters=SLARDARMOD-SLARDAR_MOD` |
| M1 | 机制骨架（破甲/重击/疾行） | [`m1-mechanics.md`](m1-mechanics.md) | ⏸ 暂缓 | 见该文档 |
| M2 | 起始牌组 + 20 普通牌 | [`m2-start-deck-and-commons.md`](m2-start-deck-and-commons.md) | ⬜ 未开工 | S1 |
| M3 | 罕见 25 + 稀有 15 + 古代牌 2 | [`m3-rare-and-ancient-cards.md`](m3-rare-and-ancient-cards.md) | ⬜ 未开工 | S2 |
| M4 | 遗物 9 / 药水 3 / 双语文本 / 视觉占位 | [`m4-relics-potions-l10n.md`](m4-relics-potions-l10n.md) | ⬜ 未开工 | S5 |
| M5 | 平衡与测试 | [`m5-balance-and-testing.md`](m5-balance-and-testing.md) | ⬜ 未开工 | S3 / S4 |
| M6 | 美术替换 + Workshop 发布 | [`m6-art-and-release.md`](m6-art-and-release.md) | ⬜ 未开工 | S6 |

## 2. 当前任务

| 优先级 | 任务 | 状态 |
|---|---|---|
| P0 | M1：细化计划见 [`m1-mechanics.md`](m1-mechanics.md)；细化与确认改在单独会话进行，暂缓开工 | ⏸ 暂缓 |

## 3. 阻塞项

| 阻塞 | 影响 | 绕行方式 |
|---|---|---|
| 脚本通道（node/curl）被拦 | 下载类动作失败 | 用 `git` 或人工浏览器（见 00-facts §8.1） |
| GitHub 连接时通时断 | push 偶发失败 | 带退避重试，通常数次内成功 |
| `SendInput` 注入无效 | 无法自动点 UI | 用 `scripts/click-post.ps1`（PostMessage） |

## 4. 验收判据

| # | 判据 | 验证方式 |
|---|---|---|
| S1 | 角色可选，起始牌组/遗物/HP 与设计一致 | 新开一局逐项核对 |
| S2 | 图鉴 60 张牌文本与数值全部正确 | 逐页翻查，无"牌堆左上角" |
| S3 | 完整通关一次 A0（至少到第三幕 Boss） | 实录一次 run |
| S4 | 连续 3 局无本 mod 的 ERROR | `scripts/verify.ps1` |
| S5 | 中英双语零缺失 | 日志无缺本地化告警 |
| S6 | Workshop approved | `ModUploader.exe status` |
| S7 | 历史可审计：里程碑有附注标签，每张牌独立提交含证据 | `git log --decorate` |
| S8 | 干净克隆可复现 | 临时目录跑 `clone → bootstrap → publish` |

**步骤级验收证据**（适用所有 Milestone）：dev console 可复现步骤写入 `runbook.md` + 提交体附关键日志行 + 游戏内截图存 `.tools/shots/`（不入库，提交体注明文件名）。

## 5. 里程碑 DoD

| 里程碑 | 完成定义 |
|---|---|
| M1 | 三机制各有一条 dev console 复现步骤写入 runbook，各一个提交，`verify.ps1` 退出码 0 |
| M2 | S1 达成；30 张牌图鉴无误；A0 打到第一幕 Boss |
| M3 | 60 张牌池齐；S2；A0 通关一次 |
| M4 | S5；每件遗物实战触发一次并记录 |
| M5 | S3、S4 |
| M6 | S6 |

## 6. 技术债（占位项，按里程碑偿还）

| 项 | 现状 | 偿还于 |
|---|---|---|
| 起始牌组 | 铁甲战士 5 打击 + 4 防御 | M2 |
| 起始遗物 | 燃烧之血 | M4 |
| 生命上限 | 70（模板默认，设计值 80） | M2 |
| 角色视觉 | 复用铁甲战士 | M6 |
| 中文文本 | 仅英文，zhs 回落 eng | M4 |
| 待设计牌 | 罕见 15 + 稀有 7 只有占位行 | M3 |

## 7. 偏差记录

| 偏差 | 原因 |
|---|---|
| 打包改为 MegaDot `--export-pack` 为主，PckPacker 降为 `-Quick` | MegaDot 已装好，导出更贴近游戏 |
| 工具链放 `.tools/` 而非 `C:\Tools` | 沙箱只许写工作区，且工程自包含 |
| `BaseLibCompatibilityHelper` 由人工浏览器下载 | 脚本通道被拦（00-facts §8.2） |
| UI 自动化改用 `PostMessage` | `SendInput` 被游戏忽略 |
