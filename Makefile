SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

NODE_VERSION ?= 26
PYTHON_VERSION ?= 3.13
export NODE_VERSION PYTHON_VERSION

.PHONY: help init init-nvm init-node init-pyenv init-python status doctor clean

help:
	@printf '%s\n' \
	  '可用目标：' \
	  '  make init        依次安装 nvm、Node.js $(NODE_VERSION)（npm 淘宝源）、pyenv（国内下载源）、Python $(PYTHON_VERSION)（pip 国内源）' \
	  '  make init-nvm    仅安装 nvm' \
	  '  make init-node   仅安装 Node.js $(NODE_VERSION) 并配置 npm 淘宝源' \
	  '  make init-pyenv  仅安装 pyenv 与编译依赖并配置国内下载源' \
	  '  make init-python 仅安装 Python $(PYTHON_VERSION) 并配置 pip 国内源' \
	  '  make status      检查环境状态' \
	  '  make doctor      同 make status' \
	  '  make clean       清理 nvm / pyenv 环境（FORCE=1 跳过确认）'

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
