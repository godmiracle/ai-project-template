# Decision Log

记录重要技术决策，避免以后忘记“为什么这么做”。

## Template

```md
## YYYY-MM-DD - Decision Title

### Decision

做了什么决定？

### Reason

为什么这么决定？

### Alternatives Considered

- 方案 A：
- 方案 B：

### Impact

影响范围是什么？

### Follow-up

后续需要注意什么？
```

---

## 2026-06-26 - Initialize AI Native Project Template

### Decision

采用 `README.md + AGENTS.md + docs/` 的结构管理项目上下文、AI 指令、技术决策和待办事项。

### Reason

多设备开发和 AI 辅助开发容易丢失上下文，需要把关键沟通和决策沉淀到仓库中。

### Alternatives Considered

- 只依赖 Codex 聊天记录：跨设备和长期维护不稳定。
- 只写 README：无法保留细节决策和开发会话。

### Impact

后续所有项目都可以从该模板初始化。

### Follow-up

实际项目创建后，需要及时填写 `docs/context.md` 和 `docs/architecture.md`。

---

## 2026-08-27 - Git 提交与移动端 Tag Release 基线

### Decision

将开发交付拆为受控 Git commit、分支 Actions Artifact 和 `v*` Tag GitHub Release 三层，并在模板中加入：

- `scripts/commit.sh`：只暂存调用方明确指定的路径；
- `scripts/ci/build-android.sh` 与 `scripts/ci/build-ios.sh`：从真实构建产物读取版本、检查签名并生成 `SHA256SUMS`；
- `.github/workflows/mobile-release.yml`：检测平台，构建 APK/IPA，Tag 运行成功后发布 Release。

### Reason

模板原先只要求“给出 commit message”，没有要求 Agent 实际创建 commit；同时没有统一的移动端构建、版本、签名、校验和和 Release 触发契约，容易把普通 Artifact、本地产物或未签名包误认为正式 Release。

### Alternatives Considered

- 每个具体项目各自编写 workflow：项目差异大，容易重复遗漏 Tag、权限和校验逻辑。
- 每次分支 push 自动创建 Release：没有明确版本门槛，可能重复覆盖版本或发布未验证提交。
- 直接把 Debug/未签名包当正式 Release：不可安装或无法证明分发能力，风险不可接受。

### Impact

普通分支 push 只上传 Actions Artifact；只有 `v*` Tag 且启用平台全部构建成功时才运行 `publish-release`。Tag 版本默认必须等于 Android `versionName` 或 iOS `CFBundleShortVersionString`，正式 Tag Release 默认要求签名可验证。模板不持有证书或 Keystore，具体项目通过 GitHub Secrets 和 signing hook 接入。

### Follow-up

- 复制模板后按 `docs/release.md` 配置 Android Gradle task/APK 路径、iOS Scheme/工程和签名。
- 在真实项目中推送一个测试 Tag，验证 Actions 的构建 Job、Release Job、资产和 `SHA256SUMS`；当前模板本身没有 App 工程，无法在本地完成远程构建验收。
