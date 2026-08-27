# AI Project Template

一个面向 Codex / ChatGPT / Claude Code / Gemini CLI 的 AI Native 项目模板。

## 目标

- 统一多设备开发上下文
- 保留 AI 沟通细节和技术决策
- 让 Coding Agent 每次进入项目时先读文档再动代码
- 提供中文化、可追踪、可自动更新待办的 Review 流程
- 让完成验证的开发任务自动形成可追踪 Git commit
- 为 Android APK / iOS IPA 提供可配置的 GitHub Actions Tag Release 基线
- 支持个人长期维护多个项目

## 推荐使用方式

1. 复制本模板作为新项目起点。
2. 修改 `docs/context.md` 里的项目背景。
3. 修改 `AGENTS.md` 里的技术栈和项目规则。
4. 每次开发结束后更新：
   - `docs/decisions.md`
   - `docs/todo.md`
   - `docs/sessions/YYYY-MM-DD.md`
5. 实际修改任务完成验证后，使用 `scripts/commit.sh` 只提交本次任务涉及的路径。
6. 需要发布移动端包时，按 `docs/release.md` 配置并推送 `v*` Tag。

## 目录结构

```txt
.
├── AGENTS.md
├── README.md
├── .gitignore
├── .github/
│   └── workflows/
│       └── mobile-release.yml
├── docs/
│   ├── architecture.md
│   ├── changelog.md
│   ├── context.md
│   ├── decisions.md
│   ├── release.md
│   ├── prompts.md
│   ├── review.md
│   ├── todo.md
│   └── sessions/
├── scripts/
│   ├── ci/
│   │   ├── build-android.sh
│   │   └── build-ios.sh
│   └── commit.sh
└── src/
```

## Git 与移动端交付

模板默认区分 Git commit、Actions Artifact 和 GitHub Release：

- Agent 完成验证后自动创建本地 commit，只暂存明确路径；不会把用户已有改动混入提交。
- 分支 push 触发移动端构建并上传 Actions Artifact。
- 只有 `v*` Tag push 才创建 GitHub Release，并在发布前校验 APK/IPA 的版本与 `SHA256SUMS`。
- Tag Release 默认要求可验证签名；未签名包必须显式允许，并使用 `_unsigned` 后缀。

详细的仓库 Variables、签名 hook、Tag 发布和验收步骤见 [`docs/release.md`](docs/release.md)。模板仓库没有具体 App 工程，因此没有 Android/iOS 项目时对应 Job 会安全跳过。


## AI Review 使用方式

执行代码审查时，先让 Agent 阅读 `docs/review.md`。Review 结果应使用中文输出，并把可执行问题同步到 `docs/todo.md`。只有修改完成且通过对应验收后，才允许把待办自动勾选。

推荐提示词：

```txt
请先阅读 README.md、AGENTS.md、docs/context.md、docs/architecture.md、docs/decisions.md、docs/todo.md 和 docs/review.md，
按 docs/review.md 对当前改动进行 Review。所有输出使用中文；每个问题给出编号、优先级、可信度、证据和验收标准；
将可执行事项同步到 docs/todo.md，只有完成并验证通过后才能自动勾选。
```

## 给 Codex 的常用提示

```txt
请先阅读 README.md、AGENTS.md、docs/context.md、docs/architecture.md、docs/decisions.md、docs/todo.md，
理解项目后再开始修改代码。完成后请更新 docs/decisions.md、docs/todo.md，如有必要新增 docs/sessions/YYYY-MM-DD.md。
```
