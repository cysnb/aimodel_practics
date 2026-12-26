# AGENTS.md

本仓库用于在临时采购的 GPU 云服务器上，通过 `make` 快速搭建 AI 模型测试所需环境。仓库当前为空，入口统一为 Makefile 目标。

## 文档

- [README.md](README.md)：项目说明、快速开始与使用约定。用户或协作者了解项目时优先阅读 README。
- 本文件（AGENTS.md）：AI Agent 与开发者的协作规范。修改 README 或 Makefile 约定时需同步更新本文件与 README，保持两者一致。

## 约定

- 所有环境安装/操作通过 `make <target>` 完成，不要直接调用底层脚本或手工安装。
- 第一步固定为 `make init`，依次：安装 nvm → 通过 nvm 安装 Node.js 26 → 安装 pyenv → 安装 Python 3.13。
- 每个安装步骤开始前，必须先明确输出「将要做什么」。
- 每个安装步骤结束后，必须输出：成功/失败状态 + 耗时。
- 失败即中止并返回非零退出码，不要静默跳过。
- 后续流程（安装依赖、运行测试等）需提供清晰的核心指令（Makefile 目标）。

## 环境要求

- 面向 macOS/Linux 云服务器（bash 环境）。
- 版本锁定：Node.js 26、Python 3.13，不要使用系统默认版本。
