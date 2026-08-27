# TODO

## High Priority

- [ ] 填写项目背景：`docs/context.md`
- [ ] 填写架构说明：`docs/architecture.md`
- [ ] 确认技术栈
- [ ] 初始化源码目录
- [x] 增加受控 Git commit 入口：`scripts/commit.sh`

## Medium Priority

- [ ] 补充 `.env.example`
- [ ] 补充开发启动脚本
- [ ] 补充测试方案
- [ ] 补充 CI 配置
  - 状态：已修改，等待复制到包含真实 Android/iOS 工程的项目后执行 GitHub Actions 验证
  - 验收标准：分支 Artifact、`v*` Tag Release、签名校验、版本校验和 `SHA256SUMS` 均实际通过

## Low Priority

- [ ] 增加贡献说明
- [ ] 增加发布流程
  - 状态：已修改，等待真实项目完成 Tag-triggered Release 验证
  - 验收标准：`publish-release` Job 成功，Release 页面存在 APK/IPA 与 `SHA256SUMS`
- [ ] 增加截图或演示文档

## Backlog

- [ ] 待填写


## Review Issues

Review 发现的问题按以下格式追加。只有满足验收标准并完成验证后，才允许从 `[ ]` 自动更新为 `[x]`。

```md
- [ ] R-001 问题标题
  - 优先级：高 / 中 / 低
  - 涉及文件：
  - 状态：待处理 / 已修改，等待验证 / 等待人工验证
  - 验收标准：
    - ...
```
