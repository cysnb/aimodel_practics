# aimodel_practics

在临时采购的 GPU 云服务器上，通过 `make` 快速搭建 AI 模型测试环境。包含：

1. 基础环境初始化（nvm、Node.js、pyenv、Python）
2. vLLM 模型部署（默认 `Qwen/Qwen3-4B-AWQ`，OpenAI 兼容接口）
3. 签子计数流程：YOLO-OBB 训练烤串/串串签子检测模型，并提供多并发 HTTP 识别服务

## 快速开始

```bash
make init
```

`make init` 依次完成：

1. 安装 nvm
2. 通过 nvm 安装 Node.js 26
3. 安装 pyenv
4. 安装 Python 3.13

## 常用目标

```bash
make init        # 依次安装 nvm、Node.js 26、pyenv、Python 3.13
make init-nvm    # 仅安装 nvm
make init-node   # 仅安装 Node.js 26
make init-pyenv  # 仅安装 pyenv 与编译依赖
make init-python # 仅安装 Python 3.13
make status      # 检查环境状态（同 make doctor）
make clean       # 清理 nvm / pyenv 环境（FORCE=1 跳过确认）
make help        # 查看全部目标
```

## vLLM 模型部署

```bash
make install-vllm   # 创建 ~/.venvs/vllm（Python 3.12）并安装 vLLM 与 modelscope
make serve-vllm     # 后台启动 vLLM，默认 Qwen/Qwen3-4B-AWQ，端口 8000
make status-vllm    # 查看进程与 /v1/models 接口
make stop-vllm      # 停止 vLLM
```

- 提供 OpenAI 兼容接口：`http://<服务器IP>:8000/v1`，默认模型名 `qwen3-4b-awq`
- 密钥通过环境变量 `VLLM_API_KEY` 传入，未设置时无鉴权启动（公网部署建议设置）
- 可用变量：`MODEL`、`SERVED_MODEL_NAME`、`VLLM_PORT`、`VLLM_HOST`、`MAX_MODEL_LEN`、`GPU_MEMORY_UTILIZATION`
- `install-vllm` 内置 GPU 检查（依赖 `compute capability >= 7.5` 才支持 AWQ），与 `make check-gpu` 共用 `scripts/gpu-common.sh`
- vLLM 使用独立虚拟环境 `~/.venvs/vllm`，不覆盖项目锁定的 Python 3.13；端口 8000 与签子识别服务（8001）互不冲突

## 签子计数流程

场景：统计烤串/串串吃完后剩下的竹签或金属签根数，用于计费。模型使用 YOLO11-OBB（旋转框检测），检测框数量即签子数量。

### 1. 检查 GPU 与安装 YOLO 环境

```bash
make check-gpu   # 查看 GPU 型号、驱动与支持的 CUDA 版本
make setup-yolo  # 创建 ~/.venvs/yolo（Python 3.12）并按 CUDA 版本安装 torch/ultralytics/FastAPI
```

- `setup-yolo` 根据 `nvidia-smi` 报告的 CUDA 版本自动选择 PyTorch 源（cu128/cu126/cu124/cu121/cu118，无 GPU 则 CPU 版）。
- Python 3.12 通过 pyenv 安装（使用与 `make init` 相同的国内镜像），不会改动项目锁定的 Python 3.13。
- 可用环境变量覆盖：`TORCH_INDEX_URL`（自定义 PyTorch 源）、`PIP_INDEX_URL`。

### 2. 收集图片并上传到服务器

把待训练的图片放入 `data/skewers/raw/`：

```bash
# 从本机上传图片（示例）
scp -r ./my_skewer_images/* user@146.56.222.138:/path/to/aimodel_practics/data/skewers/raw/
```

图片要求：

- 尽量覆盖实际计费场景：不同摆放方式、角度、重叠、光照、桌面背景、签子数量（建议单图 5~50 根）。
- 建议至少 300~500 张；验证集占比默认 20%。
- 支持 jpg / jpeg / png / bmp / webp。

### 3. 标注（本机人工操作，X-AnyLabeling）

标注只能用旋转矩形框，每根签子一个框；重叠处也要逐根标注。单类别统一命名为 `skewer`。

1. 在本机安装 [X-AnyLabeling](https://github.com/CVHub520/X-AnyLabeling)（下载对应平台的 Release 即可）。
2. 打开 X-AnyLabeling → 打开图片目录（本机的原始图片）。
3. 选择「旋转框 / Rotated Box」工具，类别输入 `skewer`，逐根框选签子。
4. 导出：
   - 菜单「导出 → DOTA」：每张图片生成一个 `.txt`，内容格式类似 `x1 y1 x2 y2 x3 y3 x4 y4 skewer difficult`。
   - 或「导出 → YOLO-OBB」：格式为 `0 x1 y1 x2 y2 x3 y3 x4 y4`（归一化坐标）。
   - 两种格式 `make dataset-prepare` 均自动识别。
5. 把导出的所有 `.txt` 上传到服务器 `data/skewers/annotations/`：

```bash
scp ./dota_labels/*.txt user@146.56.222.138:/path/to/aimodel_practics/data/skewers/annotations/
```

提示：

- 标注文件名需与原始图片文件名（不含扩展名）对应，例如 `IMG_001.jpg` 对应 `IMG_001.txt`。
- 未标注的图片会在 `make dataset-prepare` 时被跳过并提示。
- 想提高标注效率，可先用 X-AnyLabeling 的 AI 辅助（任意检测模型/分割模型预标注），再人工修正成旋转框。

### 4. 生成数据集与训练

```bash
make dataset-prepare   # 转换为 YOLO-OBB 格式，划分 train/val，生成 data/skewers/data.yaml
make dataset-check     # 校验图片与标签配对、格式与数量
make train             # 训练并导出 models/skewers-obb.pt，同时评估 mAP 与计数误差
```

常用变量（可组合覆盖）：

```bash
make train EPOCHS=120 IMGSZ=1280 BATCH=8 DEVICE=0
make train BASE_MODEL=yolo11s-obb.pt EPOCHS=150   # 数据量较大时可换更大模型
```

训练完成后输出：

- `runs/obb/skewers-obb/`：训练日志、曲线与 `weights/best.pt`
- `models/skewers-obb.pt`：最终模型文件（自动从 best.pt 复制）
- 评估表：不同置信度阈值下的计数 MAE、完全正确率，以及 mAP50 / mAP50-95

根据评估表建议的阈值，启动服务时用 `CONF_THRESHOLD=0.3` 一类参数传入。

离线快速验证：

```bash
make predict IMG=data/skewers/images/val/xxx.jpg
make predict IMG=data/skewers/images/val SAVE=out/pred   # 目录批量 + 保存标注图
```

### 5. 启动 HTTP 识别服务

```bash
make serve              # 后台启动，默认 0.0.0.0:8001，2 个 worker
make status-server      # 查看进程与健康检查
make stop-server        # 停止服务
```

常用变量：

```bash
make serve WORKERS=4 PORT=8001 CONF_THRESHOLD=0.3 API_KEY=your-secret
```

接口说明（`http://<服务器IP>:8001`）：

- `GET /health`：服务状态与模型信息
- `POST /predict`：`multipart/form-data`，字段名 `file`（图片）
  - 可选 query：`threshold`（0~1，覆盖默认阈值）、`return_image=true`（返回标注图 base64）
  - 返回：签子数量 `count`、每个旋转框 `detections`（四点像素坐标、置信度、类别）、耗时等
  - 若设置了 `API_KEY`，请求头需携带 `X-API-Key: <key>`

```bash
curl -F "file=@test.jpg" http://127.0.0.1:8001/predict
curl -F "file=@test.jpg" "http://127.0.0.1:8001/predict?threshold=0.3&return_image=true" \
  -H "X-API-Key: your-secret"
```

并发说明：

- 通过 Uvicorn 多 worker + FastAPI 线程池支持并发；每个 worker 独立加载模型，显存占用随 `WORKERS` 增加。
- 单张图片建议不超过 10MB（可通过 `MAX_UPLOAD_MB` 调整）。
- 并发测试：

```bash
make test-api IMG=test.jpg N=8
```

服务环境变量一览：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `MODEL` / `MODEL_PATH` | `models/skewers-obb.pt` | 模型文件 |
| `HOST` | `0.0.0.0` | 监听地址 |
| `PORT` | `8001` | 监听端口（vLLM 默认占用 8000） |
| `WORKERS` | `2` | Uvicorn worker 数 |
| `CONF_THRESHOLD` | `0.25` | 默认置信度阈值 |
| `IMGSZ` | `1024` | 推理输入尺寸（与训练保持一致效果更佳） |
| `DEVICE` | `0` | 推理设备（`0` 为 GPU，`cpu` 为 CPU） |
| `API_KEY` | 空 | 非空时启用 `X-API-Key` 鉴权，禁止明文硬编码在仓库中 |
| `MAX_UPLOAD_MB` | `10` | 单图上传大小上限 |

日志位于 `logs/server.log`（`make serve` 追加写入）。

## 约定

- 环境安装与操作统一通过 `make <target>` 执行，不直接调用底层脚本。
- 每个安装步骤开始前输出「将要做什么」，随后输出「现在开始：…」与「执行命令：…」，结束后输出成功/失败状态与耗时。
- 任一步骤失败即中止并返回非零退出码；重复执行幂等跳过已安装项。
- 版本锁定：Node.js 26、Python 3.13 为项目基础环境，不使用系统默认版本；YOLO 使用独立 `~/.venvs/yolo`（Python 3.12）。
- 数据集与模型产物不入库（见 `.gitignore`）；密钥通过环境变量传入，禁止硬编码。

## 环境要求

- 支持环境：Linux（bash 环境，Debian 12 验证通过；测试验收环境 `146.56.222.138`）
- 已安装 `make` 与基础构建工具
- 签子训练建议 NVIDIA GPU（已装驱动，CUDA 版本通过 `make check-gpu` 确认）

## 协作者说明

开发/Agent 协作规范见 [AGENTS.md](AGENTS.md)。
