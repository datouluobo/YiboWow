# `_NonRelease` 内容索引

这里存放不进入玩家包的探针源码、验证材料、开发诊断和阶段性构建证据。目录名可能代表当前工作、历史快照或离线用例；不得仅凭名字判断是否可删除。

2026-12-24：已完成用途的发布快照、事故调查、旧客户端探针和 Core R1–R5 等阶段性证据移入 [`_Archive/`](./_Archive/README.md)，内容原样保留。仍被代码、测试、工具或 CI 引用的目录（如 `BusinessReleaseHarness-20261122/`、`YiboQuestBlockerRelease-20261122/`、`CoreLocaleContractsR1/` 等）留在原位。

## 分类导航

- **游戏内探针总索引**：查阅 [`Docs/非发布探针索引.md`](../Docs/非发布探针索引.md)。创建、复用或部署探针前先检索该页；本机 Mists、Retail、Forever 客户端探针 Junction 已于 2026-11-25 断开，源码保留在 `_NonRelease/`。

- **可加载客户端探针**：源码、用途和复用关系以[非发布探针索引](../Docs/非发布探针索引.md)为准；命名与加载规则见[非发布探针命名与组织规范](../Docs/非发布探针命名与组织规范.md)。不要根据历史记录推断客户端当前仍有 Junction。
- **客户端/系统诊断**：`CalendarAnchor/`、`MailPerformance20261029/` 等。包含原始追踪、样本和分析文件，可能体积大且不一定可再生。`ClientUpdateDiagnosis/` 已归档。
- **离线测试与契约夹具**：`Core*R*`、`CurrencyMigration/`、`TaskGoalIntegration/`、`MatrixBudget/` 等。由代码或文档引用，不能与游戏探针混为一类。`CoreConsumerR3/`、`MailReturn/` 等已归档。
- **构建与发布快照**：`Packaging/`、`CurrentReleaseReplay/`、`BusinessReleaseHarness-20261122/` 等。2026-11-22 批次、`VaultReleaseCheck-*/`、`Mounts-*/` 等历史快照已归档。
- **报告/资源/恢复记录**：`Localization/`、`SuiteGallery/` 等。`LogoOrganization-*/`、`SourceJunctionRestore-*/`、`Recovery-*/` 已归档。
- **归档**：[`_Archive/`](./_Archive/README.md)。

## 维护边界

- 只有确认没有有效引用、没有证据价值且可重建的内容才列为清理候选；追踪日志、玩家数据副本、发布包及历史证据不因“旧”自动删除。
- 归档或移动目录前，检查文档、脚本、构建配置、测试和客户端 Junction，并同步有效引用。
- Forever 客户端目前不可用且已卸载。Forever 探针保留在源码区；待新正式版可安装后，重新核验目标身份及加载规则，再建立同名链接。
