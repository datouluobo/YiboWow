# Wago 自动上传准备与人工核对

当前状态：GitHub Actions 已具备候选核对和真实上传流程；Mists 1.27.0 已通过 Actions 上传。正式发布使用 `wago-production` 环境密钥 `WAGO_API_TOKEN`。跨运行防重引用由发布 job 的 Actions `GITHUB_TOKEN` 创建，并通过同一 ref 的原子冲突防止重复发布。


## 2026-12-20 起的规则（用户拍板，优先于下文旧流程）

- **不再二次确认。** 用户承诺不在 Wago 网页手动上传，发现有就立即处理掉，不会卡住自动上传。发布工作流 `wago-release-publish.yml` 默认就上传；`review_json` 留空时，由 `New-WagoStandingReview`（`Tools/WagoReleaseGuard.ps1`）按本次的项目、目标、版本、包和说明哈希生成核对记录。公开版本查重、GitHub 原子占位、哈希校验照旧。
- **不再需要 GitHub 批准。** `wago-production` 环境已去掉 required reviewers，只保留“仅 main 分支”的部署限制。
- **更新说明改用玩家版。** prepare 与 CurseForge preflight 都改由 `Tools/Get-ChannelReleaseNotes.ps1` 从 `ReleaseNotes.yaml` 生成（英文在前、中文在后，只含本目标本版本），不再读开发用的 `CHANGELOG.md`。
- 顺带修复：`Test-WagoManualReview` 在非 UTC 机器上把 `reviewedAtUTC` 当本地时间读，导致判为“未来时间”；现按 UTC 解析。
- 发布步骤：`gh workflow run wago-release-prepare.yml -f addon=<插件> -f target=<目标> -f stability=stable`，成功后 `gh workflow run wago-release-publish.yml -f prepare_run_id=<run id>`。
1. 固定已通过发行验收的提交、插件、目标、版本、玩家 ZIP、SHA-256 和更新说明。运行 `Tools/Publish-WagoPackage.ps1` 的默认检查，查看公开版本匹配和 `reviewTemplate`。本机运行时模板的 commit 需填将用于 Actions 的完整提交 SHA；工作流中来自 `GITHUB_SHA`。更新说明哈希对 UTF-8 解码后的文字重新编码计算。
2. 在 Wago 作者后台核查对应项目的所有目标、Stable／Beta／Alpha，以及后台可见的审核中、隐藏、未处理和已上传记录。按版本与实际文件核查，而非只看显示名；存在相同版本或无法确定时停止。公开页面可能缺少非公开文件或使用不可解析的自定义名称，脚本不能证明不存在。
3. 约定整个发布期间不使用 Wago 网页、其他脚本或其他管理者并行上传。手工确认是操作约束，不是平台锁；外部操作仍可能绕过 GitHub 占位。
4. 对照预检输出填写 JSON 模板：项目 ID、目标、版本、包哈希、更新说明哈希和完整提交 SHA 均不修改；填核对人 `reviewedBy`、UTC 核对时间 `reviewedAtUTC`、可追踪的后台核对证据描述 `evidence`；确认无重复后才将 `publicAndPrivateChecked`、`noConcurrentManualUpload` 设为 true、`duplicateFound` 设为 false。不得记录凭据或用户私密数据。模板是自述，不是后台核查的机器证明；仅在 30 分钟内有效。
5. 发布使用准备阶段生成的同一 ZIP、更新说明和核对记录，不得重新打包后沿用旧哈希。仅在明确选择发布时传入 `-Upload`、已核对包哈希、核对记录、环境级 `WAGO_API_TOKEN` 及 Actions `GITHUB_TOKEN`（`contents:write`）。公开版本在占位前后分别查询；占位失败、查询异常、结果不明均停止。任何已建引用保留，不自动重试、不自动删除。检查结果并登记证据后再决定后续处理。
6. HTTP 201 只证明接口接受请求；核对后台状态、实际文件、支持目标、Wago App 安装与更新，并记录项目／文件 ID、SHA-256 和证据。不得把离线检查等同实机或发布通过。

限制：Wago 公共版本页是未经承诺的内部结构，页面变更会使检查失败；分页变动和数量不一致时停止。隐藏版本不能通过该页自动识别；网页操作和 API 上传之间不存在原子锁，因此只能通过操作协调降低冲突，不能保证全平台幂等。Wago 版本查询与上传之间的外部并发无法原子阻止。`wago-reservations/*` 的单次创建冲突用于跨 Actions 运行防重，不依赖 tag ruleset；仓库所有者仍可通过 GitHub 管理权限修改或删除引用。稳定版与其他渠道共用同一目标 ZIP 和哈希。

## 正式工作流候选与模拟验收

推荐将来采用两阶段，同一运行内先用统一构建器为固定 commit 生成目标 ZIP、更新说明和 SHA-256；保留这份 ZIP 作为运行内唯一制品供核对后使用，不在上传阶段重建。人工核对须包含后台的隐藏／审核中版本，记录绑定 commit、ZIP 和更新说明哈希及核对时间，并明确无并发手工上传。需要 GitHub 的受保护环境／工作流保护和 `contents:write` 才能持久占位，Wago 发布密钥仅交给发布步骤；环境和 tag 保护的存在及具体配置须先核实，不能只写环境名称就视为保护已启用。

`Invoke-WagoReleaseTransaction` 是上传和模拟共享的顺序：核对记录 → 公开版本检查 → GitHub 原子占位 → 再次检查公开版本 → 再验核对记录 → 发送。任一步失败停止；占位后失败或传输结果不明均保留占位，人工核对后台与运行日志，不自动重试。对未知上传状态不得自动删除或重建占位。正式发布脚本还须验证同一 ZIP 的哈希、所选游戏版本及令牌。

`.github/workflows/wago-release-rehearsal.yml` 是仅手动触发的只读模拟，不接收 Wago 密钥，不调用实际上传。`.github/workflows/wago-release-prepare.yml` 只接受已登记项目和客户端，构建固定玩家 ZIP、检查 Wago 公开目标/版本数据，并保存 ZIP、哈希、版本信息和人工核对模板；无 Wago 密钥、无上传步骤。更新说明按包内目标版本从插件 `CHANGELOG.md` 提取对应章节，不使用可能滞后的 `CHANGELOG-Recent.md`。`.github/workflows/wago-release-publish.yml` 默认只验证准备运行、同一候选制品、清单与 SHA-256；只有显式选择上传、传入绑定候选的完整人工核对 JSON 并通过 `wago-production` 环境审核后才进入真实上传步骤。使用默认“仅验证”不会使用 Wago 密钥或执行上传。模拟事务包含成功、核对失效、已有版本、占位冲突、占位后出现版本、超时和 HTTP 500；guard 使用模拟返回值，不能替代真实发布验证。现有跨 runner 实际原子冲突测试单独记录于多平台任务清单。

Wago 发布不需要额外的 GitHub PAT；环境 Secrets 中的 `GH_RESERVATION_TOKEN` 不再被工作流使用。Wago 官方 API 文档未提供只读认证检查端点；验证 API key 是否有效只能依赖会创建版本的上传接口。

补充验证：multipart 构造已抽为与真实上传共用的 `New-WagoMultipartContent`，本地内存检查确认请求体含 metadata、file、游戏版本和文件内容；该检查不经过 HTTP 服务器，也不证明 Wago 接收成功。模拟工作流已在 GitHub runner 通过（run `50351043970`）：同一 ZIP 跨 job 传递、SHA-256 校验及本机 HTTP 假服务 multipart 检查均通过。测试产生的临时夹具保留，不能当作玩家发行包。

2026-12-18 配置与演练：`wago-production` 要求 `datouluobo` 审核，仅允许 `main`，已关闭管理员绕过；当前审核者与仓库所有者是同一账号，因此允许自审。`Protect Wago reservation tags`（ruleset ID 29925009）处于 active，对 `refs/tags/wago-reservations/*` 禁止更新和删除，不限制创建；均已通过 GitHub API 回读。`WAGO_API_TOKEN` 已从仓库级 Secret 删除，仅保留在 `wago-production` 环境级 Secret。密钥存在性检查运行 `50358480800` 经环境审核后通过，日志确认环境级密钥非空且未发起网络请求；这只验证密钥已注入 Actions，不验证 Wago 是否接受该 token。候选包准备 workflow 已通过 Actions run `50361847838`，生成 YiboCore Mists 1.27.0 ZIP 与按目标版本提取的更新说明；公开版本检查未发现匹配项。发布前核对 workflow 的默认“仅验证”运行 `50363019350` 通过了来源运行、跨运行制品、ZIP 清单及 SHA-256 校验，并生成固定制品；上传 job 按默认保护条件跳过。ZIP 哈希为 `010670f6c4687bdeb7a38299a879a0de142160c970a38e9b49ef2459bd602001`。该版本仍是候选，不据此推定插件已通过发行验收。实际上传分支与 Wago API key 有效性尚未验证；本轮未向 Wago 上传。

2026-12-19 Mists 1.27.0 CF 发布后复核：发布前核对 workflow run `50436744539` 再次成功，公开版本解析未发现 Wago 上的 `1.27.0` 匹配，上传 job 因选择“仅验证”跳过。Wago 公开 Releases 页面仍显示当前 Mists 稳定版 `1.26.6`。作者重新登录后可访问 Developer Dashboard 和项目设置页；已检查到的页面没有提供隐藏／审核中版本列表，因此这两类记录以及“无并发手工上传”声明仍待进一步人工确认，不能据公开列表推断通过。本轮未触发上传。

2026-12-19 正式上传尝试：作者确认该新 Wago 账号除已知 YiboCore 包外没有其它项目或重复版本，并授权上传候选包。运行 `50460734729` 候选核验通过；Actions token 与访问范围正确的 fine-grained PAT 均在创建防重 tag 时返回 403；PAT 的 Actions 预检确认为 `datouluobo` 且仓库 push/admin 均为 true，权限头要求 `contents=write`，已满足。未创建占位或调用 Wago 上传接口。ruleset `29925009` 现已停用；发布工作流切回 Actions `GITHUB_TOKEN`，用唯一引用原子创建实现跨运行防重；待再次运行验证。

2026-12-19 补充：后续正式运行 `50440564203`、`50440978779` 均在人工记录校验处失败。GitHub 保留内置 `GITHUB_SHA`，且发布 job 从候选源码提交检出了旧版发布脚本，因此工作流更新没有进入该 job。均未创建占位、未调用 Wago 上传接口。已改为让发布 job 从当前工作流提交检出脚本，并用独立 `CANDIDATE_COMMIT` 绑定候选 SHA；待本地验证、推送后以相同候选制品重跑。

2026-12-19 上传完成：publish workflow run `50441252572` 的候选核验与发布 job 均成功。上传接口返回 HTTP 201，GitHub 防重占位 `refs/tags/wago-reservations/d9c00706d65af35462ca2e52818307804245ab7bbd42013e3a6cc7971ee32e4e` 已创建并保留，指向候选提交 `90561758d45d55514904a0d43a8d9b79275a5d6b`。随后只读公开版本核对发现 `YiboCore-mists-v1.27.0-api16`，包 SHA-256 为 `010670f6c4687bdeb7a38299a879a0de142160c970a38e9b49ef2459bd602001`。Wago 公开版本页已列出该版本。

演练 workflow 两个 job：构建固定 Mists ZIP 与 SHA256、保存一日 artifact，另一 job 下载同一 ZIP 并校验源 job 输出的 SHA256；模拟事务使用本机 127.0.0.1 HTTP 假服务核对 multipart 元数据和原 ZIP 哈希。它不传 Wago token、不向 Wago 上传。此演练不验证真实审核配置、不等同发行验收，也不证明 Wago API 或客户端兼容。
