# Git、移动端构建与 Release

本模板把交付拆成四层，避免把“代码已改完”误认为“应用已发布”：

1. Agent 完成验证后创建 Git commit。
2. 分支 push 触发 GitHub Actions 构建，并上传短期 Actions Artifact。
3. `v*` Tag push 触发同一套构建；只有构建成功后，`publish-release` 才创建 GitHub Release。
4. Release job 重新校验 APK/IPA 的 SHA-256，并上传合并后的 `SHA256SUMS`。

## 工作流触发规则

工作流文件：`.github/workflows/mobile-release.yml`。

| 触发方式 | 行为 | 是否创建 GitHub Release |
|---|---|---|
| 任意分支 push | 构建已检测到的 Android/iOS 工程，上传 Actions Artifact | 否 |
| `v1.2.3` 等 Tag push | 构建、签名/版本校验、校验和校验 | 是 |
| 手动 `workflow_dispatch` | 按当前 ref 构建并上传 Artifact | 只有手动运行 Tag ref 才会发布 |

模板仓库自身没有 Android/iOS 工程，因此两个平台 Job 会被检测步骤跳过。复制模板后，只要仓库中存在 `gradlew` 或 Xcode 工程，对应 Job 才会启用。

## 必要的仓库 Variables

在 GitHub 仓库的 Settings → Secrets and variables → Actions → Variables 中配置。敏感值放 Secrets，不要放 Variables 或代码。

### Android

| Variable | 默认值 | 说明 |
|---|---|---|
| `ANDROID_GRADLEW` | `./gradlew` | Gradle wrapper 路径 |
| `ANDROID_BUILD_TASK` | `assembleRelease` | 只填写一个 Gradle task，例如 `:app:assembleRelease` |
| `ANDROID_APK_PATH` | 自动发现 | 多个 APK 时填写最终 APK 的路径 |
| `ANDROID_ARTIFACT_NAME` | 仓库名 | Release 文件名前缀 |
| `JAVA_VERSION` | `21` | `actions/setup-java` 使用的 JDK 版本 |
| `REQUIRE_SIGNED_RELEASE` | `true` | Tag 发布时是否必须通过 APK 签名验证 |
| `REQUIRE_TAG_VERSION_MATCH` | `true` | Tag 是否必须等于 APK/iOS 的应用版本 |

Android 工程必须自行完成 Release signing 配置。可执行的 `scripts/ci/prepare-android-signing.sh` hook 会继承 `ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS` 和 `ANDROID_KEY_PASSWORD` Secrets；hook 负责把临时 Keystore 接入项目。Keystore 不得提交到仓库。分支构建没有签名时会产生带 `_unsigned` 后缀的 Artifact；Tag 构建默认会失败，不会把未签名包伪装成正式 Release。

### iOS

| Variable | 默认值 | 说明 |
|---|---|---|
| `IOS_RUNNER` | `macos-26` | GitHub macOS runner；需要特定 Xcode 时显式设置，例如 `xcode-27` |
| `IOS_WORKSPACE` | 自动发现 | `.xcworkspace` 路径，与 `IOS_PROJECT` 二选一 |
| `IOS_PROJECT` | 自动发现 | `.xcodeproj` 路径，与 `IOS_WORKSPACE` 二选一 |
| `IOS_SCHEME` | 无 | 必填，Xcode Scheme 名称 |
| `IOS_CONFIGURATION` | `Release` | Archive 配置 |
| `IOS_SIGNING_MODE` | `unsigned` | `unsigned` 或 `signed` |
| `IOS_ARTIFACT_NAME` | 仓库名 | Release 文件名前缀 |
| `REQUIRE_SIGNED_RELEASE` | `true` | Tag 发布时是否必须通过 iOS 签名验证 |
| `REQUIRE_TAG_VERSION_MATCH` | `true` | Tag 是否必须等于应用版本 |

`IOS_SIGNING_MODE=signed` 时，需要提供可执行的 `scripts/ci/prepare-ios-signing.sh`，负责从 `APPLE_CERTIFICATE_BASE64`、`APPLE_CERTIFICATE_PASSWORD`、`APPLE_PROVISIONING_PROFILE_BASE64`、`APPLE_PROVISIONING_PROFILE_NAME` 和 `KEYCHAIN_PASSWORD` Secrets 准备证书、Profile 和临时 Keychain；随后脚本会执行 `codesign --verify --deep --strict`。默认的未签名 Archive 只适合构建诊断，Tag 发布在 `REQUIRE_SIGNED_RELEASE=true` 时会失败，不会被称为可安装 IPA。

## 发布步骤

用户明确要求发布时，Agent 应从应用配置读取版本，先提交代码，再创建并推送 annotated Tag：

```bash
./scripts/commit.sh "feat: prepare release" path/to/changed-file
git tag -a v1.2.3 -m "Release v1.2.3"
git push origin HEAD
git push origin v1.2.3
```

`v1.2.3` 必须和构建产物的应用版本一致。不要只 push 分支后声称已发布；分支运行成功只代表 Artifact 成功。

## 验收清单

- Actions 中 Android/iOS 构建 Job 成功；
- Tag 运行中的 `publish-release` Job 成功；
- Release 页面存在预期的 `.apk` / `.ipa` 与 `SHA256SUMS`；
- 下载资产后使用 `sha256sum -c SHA256SUMS` 校验；
- Android 另行使用 `apksigner verify`，iOS 另行确认签名和安装能力；
- 未签名包只能按 `_unsigned` 文件名和限制说明交付。

GitHub Actions 的 `GITHUB_TOKEN` 只在 `publish-release` Job 获取 `contents: write`；如果仓库或组织设置禁止 Workflow 写入 Contents，需要在 Settings → Actions 中调整 Workflow permissions，或由管理员提供合适的发布凭据。

## 常见失败

- **没有构建 Job**：仓库没有 `gradlew` 或 Xcode 工程，属于模板安全跳过；复制真实项目后重跑。
- **找不到 APK**：存在多个 Release APK，设置 `ANDROID_APK_PATH`，不要让脚本猜选。
- **找不到 iOS Scheme**：设置 `IOS_SCHEME`，必要时同时设置 `IOS_WORKSPACE` 或 `IOS_PROJECT`。
- **Tag 构建因签名失败**：配置真实的 Android/iOS 发布签名；只有明确接受不可安装的未签名交付时，才将 `REQUIRE_SIGNED_RELEASE` 设置为 `false`。
- **有 Artifact 没有 Release**：检查触发 ref 是否为 `refs/tags/v*`，以及 `publish-release` 是否被跳过；普通分支 Artifact 不是 Release。
