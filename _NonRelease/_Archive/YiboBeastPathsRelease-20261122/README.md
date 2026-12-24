# YiboBeastPaths 1.10.0 发布包回放

`PackagedReplay.lua` 是 [YiboBeastPaths 1.10.0 发布记录](../../../Docs/Publishing/YiboBeastPaths-1.10.0-20261122.md)「打包回放」一栏的证据脚本。它在离线环境中加载实际发布的 ZIP 内容，检查以下几项：旧档升级、干净安装、覆盖安装、错装目标，以及 API13 Core 的拒绝行为。在仓库根目录运行：

```
lua _NonRelease/YiboBeastPathsRelease-20261122/PackagedReplay.lua
```

预期输出：`PASS ... 132 checks (previous=4, init=76, saved=16, wrong=16, api13=20)`。

## 冻结夹具

六个夹具目录不是源码，而是把 `Builds/Archive/` 中已发布的 ZIP 原样解压得到的。解压前已核对 SHA256：

| 目录 | 来源 ZIP | SHA256 | 核对依据 |
| --- | --- | --- | --- |
| `Core-Mists` | `YiboCore/YiboCore-mists-v1.13.0-api14-curseforge.zip` | `F3D90A0930F7DF92D19E19B85F949E831AE604DF10696202480E73655BD5265A` | Core 1.13.0 发布记录 |
| `Core-Retail` | `YiboCore/YiboCore-retail-v0.2.0-api14-curseforge.zip` | `6532FC74B2742F86C40E21B9E019B02D12F1AC98ADBD5D77D9F20A36C6D41C10` | Core 1.13.0 发布记录 |
| `Core13-Mists` | `YiboCore/YiboCore-mists-v1.12.14-api13-curseforge.zip` | `A53D36CDE5A909C5B18AF9C06BFE0F730D37150BBA771C3157D64881CDC04FDF` | 发布记录未登记哈希。包内 TOC 为 `## Version: 1.12.14`、Interface 50504；它是 1.13.0 构建时自动归档的上一版（见 Core 1.13.0 发布记录） |
| `Old-Universal` | `YiboBeastPaths/YiboBeastPaths-universal-v1.9.1-curseforge.zip` | `237E538D10E78E101751651A65A1215D69DC22B1EA5A7352539E63F77062EF7C` | BeastPaths 1.10.0 发布记录 |
| `Clean-Universal` | `YiboBeastPaths/YiboBeastPaths-universal-v1.10.0-curseforge.zip` | `634097B8FF1E8CA1124E3E160C85C41349202BE8DC9793E13605ED8960715E70` | BeastPaths 1.10.0 发布记录 |
| `Overlay-Universal` | 先解压 1.9.1，再把 1.10.0 解压覆盖上去（保留旧文件） | 同上 | 同上 |

2026-12-10 状态：这些目录曾只剩空目录骨架（文件已不在，原因没有记录），回放因此找不到 `Core13-Mists/YiboCore/YiboCore.toc` 而失败。已按上表从归档 ZIP 重新解压，回放结果为 132 项通过，与发布记录一致。没有使用当前 Core 源码代替冻结版本。

需要重建时，按上表顺序对每个 ZIP 执行 `Expand-Archive -Path <ZIP> -DestinationPath <目录> -Force` 即可。Overlay 目录必须先解压 1.9.1、再解压 1.10.0。

**2026-12-10 用户决定：本目录改为历史证据，不再运行。** 不再维护按旧版本冻结的回放（见 `HISTORICAL.md`）。上面 6 个解压目录（576 个文件）随时可由归档 ZIP 重建，已列入待删范围，等待用户确认。当前版本的覆盖升级回放改用 [`_NonRelease/CurrentReleaseReplay`](../../CurrentReleaseReplay/README.md)。客户端桩 `Native.lua` 已迁到该处 `Fixtures/YiboBeastPaths.lua`。
