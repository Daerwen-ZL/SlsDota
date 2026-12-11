# 兼容性矩阵

> EA 期游戏更新频繁（主分支约月更，beta 分支约每周），每次更新都可能破坏 BaseLib 或 mod。
> 每次升级都必须在此登记一行，并在 `docs/00-facts.md` 同步版本。

| 游戏版本 | 发布日期 | 引擎 | BaseLib | SlardarMod | 状态 | 备注 |
|---|---|---|---|---|---|---|
| v0.115.0 | 2026-12-10 | MegaDot 4.5.1-m.14 | 3.4.9 | v0.1.0 | 🚧 开发基线 | 缺 `BaseLibCompatibilityHelper`，mod 暂不能加载（见 00-facts §8.2） |

图例：✅ 正常 / ⚠️ 可用但有已知问题 / ❌ 不可用 / 🚧 开发中

## 已知破坏性变更记录

| 游戏版本 | 变更 | 对本 mod 的影响 | 处理 |
|---|---|---|---|
| （待填） | | | |

## 版本约束落点

- `SlardarMod.json` → `min_game_version`（= 0.115.0）
- `SlardarMod.json` → `dependencies[0].min_version`（BaseLib；构建时由 `UpdateDependencyVersions` 目标自动写入）
- `SlardarMod/SlardarMod.csproj` → `Godot.NET.Sdk/4.5.1`、`Alchyr.Sts2.BaseLib`（`*`，随 NuGet 缓存解析）
- `SlardarMod/Directory.Build.props` → `GodotPath`（指向 `.tools\MegaDot`，当前仅未来需要时使用）
- `docs/00-facts.md` → 全量基线

## 外部依赖清单（版本必须与上表一致）

| 依赖 | 版本 | 来源 | 落地位置 |
|---|---|---|---|
| .NET SDK | 9.0.321 | builds.dotnet.microsoft.com | `.tools\dotnet` |
| NuGet 包 | 见 `project.assets.json` | nuget.org | `.tools\nuget-packages` |
| BaseLib（编译期） | 3.4.9 | NuGet `Alchyr.Sts2.BaseLib` | 同上 |
| BaseLib（运行期） | 3.4.9 | 同上 `Content/` | `<游戏>\mods\BaseLib` |
| BaseLibCompatibilityHelper | — | GitHub release（当前不可达） | ❌ 缺失 |
| PckPacker | 0.1.1 | NuGet `BSchneppe.StS2.PckPacker` | 同上 |
