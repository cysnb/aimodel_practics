# AGENTS.md

本仓库用于在临时采购的 GPU 云服务器上，通过 `make` 快速搭建 AI 模型测试所需环境。入口统一为 Makefile 目标，当前包含基础环境初始化、vLLM 部署与签子计数（YOLO-OBB 训练 + HTTP 推理服务）。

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
- 模型部署统一通过 `make install-vllm` / `make serve-vllm` / `make stop-vllm` / `make status-vllm` 完成，默认部署 `Qwen/Qwen3-4B-AWQ` 并提供 OpenAI 兼容接口（`/v1/*`，默认端口 8000）。
- vLLM 使用独立 Python 3.12 虚拟环境（`~/.venvs/vllm`），不覆盖项目锁定的 Python 3.13；密钥通过 `VLLM_API_KEY` 环境变量传入，禁止硬编码。
- 签子计数流程统一通过 `make check-gpu` / `make setup-yolo` / `make dataset-prepare` / `make dataset-check` / `make train` / `make predict` / `make serve` / `make stop-server` / `make status-server` / `make test-api` 完成。
- YOLO 使用独立 Python 3.12 虚拟环境（`~/.venvs/yolo`），不覆盖项目锁定的 Python 3.13；按 `nvidia-smi` 报告的 CUDA 版本选择 PyTorch 安装源（可用 `TORCH_INDEX_URL` 覆盖）。
- 数据约定：原始图片放 `data/skewers/raw/`，标注放 `data/skewers/annotations/`（DOTA 或 YOLO-OBB 的逐图 `.txt`），生成 `data/skewers/images|labels/{train,val}` 与 `data/skewers/data.yaml`；数据与模型产物不入库。
- 签子识别服务默认端口 `8001`（避开 vLLM 的 8000），FastAPI + Uvicorn 多 worker；接口 `GET /health`、`POST /predict`（multipart 字段 `file`）；密钥通过 `API_KEY` 环境变量传入，禁止硬编码。

## 环境要求

- 面向 Linux 云服务器（bash 环境），验收环境 `146.56.222.138`（Debian 12）。
- 版本锁定：Node.js 26、Python 3.13，不要使用系统默认版本；签子识别流程建议使用独立 `~/.venvs/yolo`（Python 3.12）。
- 签子训练建议 NVIDIA GPU，先执行 `make check-gpu` 确认驱动与 CUDA 版本。
