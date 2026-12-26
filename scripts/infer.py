#!/usr/bin/env python3
"""离线单图/目录推理，输出签子数量与旋转框坐标，可选保存标注图。"""

import argparse
import json
from pathlib import Path

from ultralytics import YOLO


def main():
    parser = argparse.ArgumentParser(description="签子计数离线推理")
    parser.add_argument("--model", default="models/skewers-obb.pt")
    parser.add_argument("--source", required=True, help="图片路径或目录")
    parser.add_argument("--conf", type=float, default=0.25)
    parser.add_argument("--imgsz", type=int, default=1024)
    parser.add_argument("--device", default="0")
    parser.add_argument("--save", default="", help="标注结果图片保存路径或目录")
    args = parser.parse_args()

    model_path = Path(args.model)
    if not model_path.is_file():
        raise SystemExit(f"错误：模型文件不存在：{model_path}（请先执行 make train）")

    source = Path(args.source)
    if not source.exists():
        raise SystemExit(f"错误：输入路径不存在：{source}")

    model = YOLO(str(model_path))
    results = model.predict(
        source=str(source),
        conf=args.conf,
        imgsz=args.imgsz,
        device=args.device,
        verbose=False,
    )

    output = []
    for res in results:
        obb = res.obb
        detections = []
        if obb is not None and obb.xyxyxyxy is not None:
            points = obb.xyxyxyxy.cpu().numpy().tolist()
            confs = obb.conf.cpu().numpy().tolist()
            for pts, c in sorted(zip(points, confs), key=lambda item: -item[1]):
                detections.append(
                    {
                        "confidence": round(float(c), 4),
                        "points": [
                            [round(float(x), 2), round(float(y), 2)] for x, y in pts
                        ],
                    }
                )
        saved_to = None
        if args.save:
            save_path = Path(args.save)
            if save_path.is_dir():
                save_path = save_path / f"{Path(res.path).stem}_annotated.jpg"
            save_path.parent.mkdir(parents=True, exist_ok=True)
            res.save(filename=str(save_path))
            saved_to = str(save_path)
        output.append(
            {
                "image": str(res.path),
                "count": len(detections),
                "threshold": args.conf,
                "detections": detections,
                "saved_to": saved_to,
            }
        )

    print(
        json.dumps(
            output if len(output) > 1 else output[0], ensure_ascii=False, indent=2
        )
    )


if __name__ == "__main__":
    main()
