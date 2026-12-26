# aimodel_practics

在临时采购的 GPU 云服务器上，通过 `make` 快速搭建 AI 模型测试环境。

## 快速开始

```bash
make init
```

`make init` 依次完成：

1. 安装 nvm
2. 通过 nvm 安装 Node.js 26
3. 安装 pyenv
4. 安装 Python 3.13

## 约定

- 环境安装与操作统一通过 `make <target>` 执行，不直接调用底层脚本。
- 每个安装步骤开始前输出「将要做什么」，结束后输出成功/失败状态与耗时。
- 任一步骤失败即中止并返回非零退出码。
- 版本锁定：Node.js 26、Python 3.13，不使用系统默认版本。

## 环境要求

- macOS / Linux（bash 环境）
- 已安装 `make` 与基础构建工具

## 协作者说明

开发/Agent 协作规范见 [AGENTS.md](AGENTS.md)。
