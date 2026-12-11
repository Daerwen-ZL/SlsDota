# 兼容性矩阵

> EA 期游戏更新频繁（主分支约月更，beta 分支约每周），每次更新都可能破坏 BaseLib 或 mod。
> 每次升级都必须在此登记一行，并在 `docs/00-facts.md` 同步版本。

| 游戏版本 | 发布日期 | MegaDot | BaseLib | SlardarMod | 状态 | 备注 |
|---|---|---|---|---|---|---|
| v0.115.0 | 2026-12-10 | 4.5.1-m.14 | 3.4.9 | v0.1.0 | 🚧 开发基线 | 初始开发目标版本 |

图例：✅ 正常 / ⚠️ 可用但有已知问题 / ❌ 不可用 / 🚧 开发中

## 已知破坏性变更记录

| 游戏版本 | 变更 | 对本 mod 的影响 | 处理 |
|---|---|---|---|
| （待填） | | | |

## 版本约束落点

- `SlardarMod.json` → `min_game_version`
- `SlardarMod.json` → `dependencies[0].min_version`（BaseLib）
- `Directory.Build.props` → `GodotPath`（MegaDot 路径）
- `docs/00-facts.md` → 全量基线
