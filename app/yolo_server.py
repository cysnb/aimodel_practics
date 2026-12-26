"""签子计数 HTTP 推理服务（FastAPI + Uvicorn 多 worker）。"""

import base64
import hmac
import io
import logging
import os
import threading
import time
from contextlib import asynccontextmanager
from typing import Any

import cv2
import numpy as np
from anyio import to_thread
from fastapi import FastAPI, File, Header, HTTPException, Query, UploadFile
from PIL import Image, UnidentifiedImageError
from ultralytics import YOLO

MODEL_PATH = os.getenv("MODEL_PATH", "models/skewers-obb.pt")
CONF_THRESHOLD = float(os.getenv("CONF_THRESHOLD", "0.25"))
IMGSZ = int(os.getenv("IMGSZ", "1024"))
DEVICE = os.getenv("DEVICE", "0")
API_KEY = os.getenv("API_KEY", "")
MAX_UPLOAD_MB = float(os.getenv("MAX_UPLOAD_MB", "10"))
MAX_UPLOAD_BYTES = int(MAX_UPLOAD_MB * 1024 * 1024)

logger = logging.getLogger("yolo_server")
_state: dict[str, Any] = {"model": None}
_infer_lock = threading.Lock()


@asynccontextmanager
async def lifespan(app: FastAPI):
    if not os.path.isfile(MODEL_PATH):
        raise RuntimeError(f"模型文件不存在：{MODEL_PATH}")
    _state["model"] = YOLO(MODEL_PATH)
    logger.info(
        "模型已加载 pid=%s model=%s device=%s conf=%s imgsz=%s",
        os.getpid(),
        MODEL_PATH,
        DEVICE,
        CONF_THRESHOLD,
        IMGSZ,
    )
    yield
    _state["model"] = None


app = FastAPI(title="Skewer Counting Service", version="1.0.0", lifespan=lifespan)


def _check_api_key(x_api_key: str | None) -> None:
    if API_KEY and (not x_api_key or not hmac.compare_digest(x_api_key, API_KEY)):
        raise HTTPException(status_code=401, detail="API Key 无效")


def _run_inference(
    image: Image.Image, threshold: float, return_image: bool
) -> dict[str, Any]:
    model = _state.get("model")
    if model is None:
        raise HTTPException(status_code=503, detail="模型尚未加载完成")
    started = time.perf_counter()
    array = np.asarray(image)
    with _infer_lock:
        results = model.predict(
            source=array,
            conf=threshold,
            imgsz=IMGSZ,
            device=DEVICE,
            verbose=False,
        )
    elapsed_ms = (time.perf_counter() - started) * 1000
    result = results[0]

    detections = []
    obb = result.obb
    if obb is not None and obb.xyxyxyxy is not None and len(obb.xyxyxyxy) > 0:
        points_list = obb.xyxyxyxy.cpu().numpy().tolist()
        confs = obb.conf.cpu().numpy().tolist()
        classes = obb.cls.cpu().numpy().astype(int).tolist()
        names = result.names or {}
        items = sorted(zip(points_list, confs, classes), key=lambda item: -item[1])
        for pts, conf, cls_id in items:
            detections.append(
                {
                    "confidence": round(float(conf), 4),
                    "class_id": int(cls_id),
                    "class_name": str(names.get(cls_id, cls_id)),
                    "points": [
                        [round(float(x), 2), round(float(y), 2)] for x, y in pts
                    ],
                }
            )

    payload: dict[str, Any] = {
        "count": len(detections),
        "threshold": threshold,
        "image": {"width": image.width, "height": image.height},
        "elapsed_ms": round(elapsed_ms, 2),
        "detections": detections,
    }

    if return_image:
        annotated = result.plot()
        if annotated is not None:
            ok, buffer = cv2.imencode(".jpg", annotated)
            if ok:
                payload["annotated_image_base64"] = base64.b64encode(
                    buffer.tobytes()
                ).decode("ascii")

    return payload


@app.get("/health")
def health() -> dict[str, Any]:
    model = _state.get("model")
    names = getattr(model, "names", {}) if model is not None else {}
    return {
        "status": "ok" if model is not None else "starting",
        "pid": os.getpid(),
        "model": MODEL_PATH,
        "default_threshold": CONF_THRESHOLD,
        "imgsz": IMGSZ,
        "device": DEVICE,
        "classes": {str(k): v for k, v in names.items()},
    }


@app.post("/predict")
async def predict(
    file: UploadFile = File(...),
    threshold: float | None = Query(default=None, ge=0.0, le=1.0),
    return_image: bool = Query(default=False),
    x_api_key: str | None = Header(default=None),
) -> dict[str, Any]:
    _check_api_key(x_api_key)

    content = await file.read(MAX_UPLOAD_BYTES + 1)
    if not content:
        raise HTTPException(status_code=400, detail="上传文件为空")
    if len(content) > MAX_UPLOAD_BYTES:
        raise HTTPException(
            status_code=413, detail=f"图片超过大小限制 {MAX_UPLOAD_MB:g} MB"
        )

    try:
        with Image.open(io.BytesIO(content)) as raw_image:
            image = raw_image.convert("RGB")
    except (UnidentifiedImageError, OSError, ValueError):
        raise HTTPException(
            status_code=400, detail="无法解析图片，请上传 jpg/png/webp 等格式"
        )

    if image.width > 12000 or image.height > 12000:
        raise HTTPException(status_code=400, detail="图片尺寸过大")

    effective_threshold = CONF_THRESHOLD if threshold is None else threshold
    try:
        result = await to_thread.run_sync(
            _run_inference, image, effective_threshold, return_image
        )
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("推理失败")
        raise HTTPException(status_code=500, detail=f"推理失败：{exc}")

    result["filename"] = file.filename
    return result
