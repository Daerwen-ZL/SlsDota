# 文本与本地化规范

> 本文只讲键格式与语言规则。键内容本体在 `SlardarMod/SlardarMod/localization/<lang>/*.json`。
> 设计总览 → [`README.md`](README.md)

| 要求 | 说明 |
|---|---|
| 键格式 | `<MODEL_ID>.<field>`，如 `ABRASIVE.description` |
| 动态变量 | `{Damage:diff()}`、`{Energy:energyIcons()}`、`[gold]…[/gold]` |
| 角色必需键 | 含 `shortTitle`（beta 113 起）与 `aromaPrinciple` |
| 语言 | 中文为第一语言，英文同步产出并人工润色 |
| 古代对话 | MVP：Architect 1 段 + Neow 1 段；其余 7 位 M6 补 |
