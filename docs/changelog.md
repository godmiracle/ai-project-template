# Changelog

遵循简化版 Keep a Changelog。

## Unreleased

### Added

- 初始化 AI Native 项目模板结构。
- 增加 `AGENTS.md`。
- 增加 `docs/context.md`、`docs/architecture.md`、`docs/decisions.md`、`docs/todo.md`。
- 增加受控 Git commit 脚本 `scripts/commit.sh`。
- 增加 Android/iOS 构建脚本和 `.github/workflows/mobile-release.yml`。
- 增加移动端 Variables、签名、Tag Release 和验收说明 `docs/release.md`。

### Changed

- Agent 完成验证后默认创建 Git commit；移动端正式发布改为由 `v*` Tag 触发。
- 增加 `.gitignore`，忽略本地配置、签名材料和构建产物。

### Fixed

- 暂无。
