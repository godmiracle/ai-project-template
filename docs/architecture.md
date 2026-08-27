# Architecture

## Overview

这是一个以文档为核心的 AI Native 项目模板。Agent 负责理解上下文、验证改动并形成受控 Git commit；移动端交付由统一的 GitHub Actions 工作流负责检测平台、调用构建脚本、校验产物并在 `v*` Tag 上发布 Release。

```txt
Developer / Agent
  ↓
Docs + source changes
  ↓
scripts/commit.sh → Git commit
  ↓ optional push
GitHub Actions: detect → build adapter → checksum
  ├── branch → Actions Artifact
  └── v* tag → GitHub Release
```

## Modules

| Module | Responsibility | Notes |
|---|---|---|
| `AGENTS.md` | Agent 行为契约 | 定义先读文档、验证、自动 commit 和 Release 边界 |
| `docs/` | 项目上下文与交付说明 | `release.md` 记录 Variables、签名和验收约定 |
| `scripts/commit.sh` | 受控 Git 提交入口 | 只暂存调用方明确指定的路径 |
| `scripts/ci/` | 移动端构建适配器 | 读取真实产物版本、签名状态和 SHA-256 |
| `.github/workflows/mobile-release.yml` | CI/CD 编排 | 普通分支产出 Artifact，`v*` Tag 发布 Release |
| `src/` | 具体项目源码 | 模板复制后由实际项目填充 |

## Data Flow

1. Agent 读取 `README.md`、上下文、决策和待办，完成限定范围内的修改。
2. Agent 执行检查后通过 `scripts/commit.sh` 只提交本次任务路径；需要远程交付时再 push。
3. GitHub Actions 的 `detect` Job 判断是否存在 `gradlew`、`.xcodeproj` 或 `.xcworkspace`。
4. 平台 Job 调用对应构建脚本，生成版本化 APK/IPA、`BUILD_INFO.txt` 和 `SHA256SUMS`。
5. `v*` Tag 且所有启用平台构建成功时，`publish-release` 下载 Artifact、重新校验并创建/更新 GitHub Release。

## External Dependencies

| Dependency | Usage | Risk |
|---|---|---|
| GitHub Actions | 托管构建、Artifact 和 Release | Runner/Xcode 镜像会变化，需要通过 Variables 固定适配 |
| Gradle / Xcode | 由具体项目提供构建入口 | 模块、Scheme、签名和产物路径不能由模板臆测 |
| GitHub `GITHUB_TOKEN` | 仅 Release Job 写入 Contents | 仓库/组织权限设置可能阻止发布 |

## Security & Privacy

- 是否处理用户隐私数据：模板不处理；具体项目自行声明。
- 是否需要系统权限：模板不需要；构建的 App 由具体项目决定。
- 是否需要网络传输：GitHub Actions 会访问依赖源和 GitHub API。
- 是否需要加密/脱敏：签名材料只允许放 GitHub Secrets；Keystore、证书、Profile、`.env` 和本地配置被忽略。
- Release 权限：全局 `contents: read`，只有 `publish-release` Job 使用 `contents: write`。

## Future Architecture Ideas

- [ ] 为具体 Android/iOS 项目增加项目级 signing hook 示例。
- [ ] 增加 workflow YAML 的 actionlint 校验到模板自检流程。
