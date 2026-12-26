SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

NODE_VERSION ?= 26
PYTHON_VERSION ?= 3.13
export NODE_VERSION PYTHON_VERSION

.PHONY: help init init-nvm init-node init-pyenv init-python status doctor clean \
	install-vllm serve-vllm stop-vllm status-vllm \
	check-gpu setup-yolo dataset-prepare dataset-check train predict \
	serve stop-server status-server test-api

help:
	@printf '%s\n' \
	  '环境初始化：' \
	  '  make init             依次安装 nvm、Node.js $(NODE_VERSION)（npm 淘宝源）、pyenv（国内下载源）、Python $(PYTHON_VERSION)（pip 国内源）' \
	  '  make init-nvm         仅安装 nvm' \
	  '  make init-node        仅安装 Node.js $(NODE_VERSION) 并配置 npm 淘宝源' \
	  '  make init-pyenv       仅安装 pyenv 与编译依赖并配置国内下载源' \
	  '  make init-python      仅安装 Python $(PYTHON_VERSION) 并配置 pip 国内源' \
	  '  make status           检查基础环境状态' \
	  '  make doctor           同 make status' \
	  '  make clean            清理 nvm / pyenv 环境（FORCE=1 跳过确认）' \
	  '' \
	  'vLLM 模型部署：' \
	  '  make install-vllm     创建 ~/.venvs/vllm（Python 3.12）并安装 vLLM 与 modelscope' \
	  '  make serve-vllm       后台启动 vLLM（默认 Qwen/Qwen3-4B-AWQ，端口 8000，OpenAI 兼容接口）' \
	  '  make status-vllm      查看 vLLM 运行状态与 /v1/models 接口' \
	  '  make stop-vllm        停止 vLLM 服务' \
	  '' \
	  '签子计数模型：' \
	  '  make check-gpu        检查 NVIDIA GPU、驱动、CUDA 版本与显存' \
	  '  make setup-yolo       创建独立虚拟环境 ~/.venvs/yolo（Python 3.12）并安装 torch/ultralytics/FastAPI' \
	  '  make dataset-prepare  将 data/skewers/annotations 标注转换为 YOLO-OBB 并划分 train/val' \
	  '  make dataset-check    校验数据集（图片与标签配对、标签格式、数量统计）' \
	  '  make train            训练 OBB 模型并导出 models/skewers-obb.pt，同时输出计数误差评估' \
	  '  make predict IMG=xx   使用模型离线识别单张图片或目录，打印签子数量与坐标' \
	  '  make serve            后台启动 FastAPI + Uvicorn 多 worker 识别服务（默认端口 8001）' \
	  '  make status-server    查看识别服务运行状态与健康检查' \
	  '  make stop-server      停止识别服务' \
	  '  make test-api IMG=xx N=8  并发上传图片验证接口' \
	  '' \
	  '常用变量：EPOCHS IMGSZ BATCH DEVICE WORKERS PORT CONF_THRESHOLD API_KEY MODEL'

init:
	@set -e
	@for step in init-nvm init-node init-pyenv init-python; do \
	  $(MAKE) --no-print-directory $$step || exit 1; \
	done

init-nvm:
	@bash scripts/install-nvm.sh

init-node:
	@bash scripts/install-node.sh

init-pyenv:
	@bash scripts/install-pyenv.sh

init-python:
	@bash scripts/install-python.sh

status:
	@bash scripts/status.sh

doctor: status

clean:
	@bash scripts/clean.sh

install-vllm:
	@bash scripts/install-vllm.sh

serve-vllm:
	@bash scripts/serve-vllm.sh

stop-vllm:
	@bash scripts/stop-vllm.sh

status-vllm:
	@bash scripts/status-vllm.sh

check-gpu:
	@bash scripts/check-gpu.sh

setup-yolo:
	@bash scripts/setup-yolo.sh

dataset-prepare:
	@bash scripts/dataset.sh prepare

dataset-check:
	@bash scripts/dataset.sh check

train:
	@bash scripts/train.sh

predict:
	@bash scripts/predict.sh

serve:
	@bash scripts/serve.sh

stop-server:
	@bash scripts/stop-server.sh

status-server:
	@bash scripts/status-server.sh

test-api:
	@bash scripts/test-api.sh
