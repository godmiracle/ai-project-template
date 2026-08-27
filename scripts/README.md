# Scripts

这里放项目辅助脚本，例如：

- 初始化脚本
- 构建脚本
- 发布脚本
- 文档生成脚本
- 数据迁移脚本

当前模板提供：

- `commit.sh`：只暂存明确传入的路径并创建 Git commit，避免误提交用户已有改动。
- `ci/build-android.sh`：构建、读取 APK 元数据、检查签名并生成校验文件。
- `ci/build-ios.sh`：Archive、读取 iOS 版本、生成 IPA 并生成校验文件。

移动端脚本由 `.github/workflows/mobile-release.yml` 调用；项目复制模板后，按 `docs/release.md` 配置仓库 Variables、签名和必要的项目 hook。
