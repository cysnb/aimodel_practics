#!/usr/bin/env python3
"""评估 OBB 模型：mAP 与按阈值统计计数误差（MAE / 完全正确率）。"""

import argparse
from pathlib import Path

import yaml
from ultralytics import YOLO


IMG_EXTS = {".jpg", ".jpeg", ".png", ".bmp", ".webp"}


def load_val_sources(data_path: Path):
    data = yaml.safe_load(data_path.read_text(encoding="utf-8"))
    root = Path(data.get("path", data_path.parent))
    if not root.is_absolute():
        root = (data_path.parent / root).resolve()
    split = "val"
    img_dir = root / data[split]
    lbl_dir = root / "labels" / split
    images = sorted(
        p for p in img_dir.iterdir() if p.is_file() and p.suffix.lower() in IMG_EXTS
    )
    gt_counts = []
    for img in images:
        lbl = lbl_dir / f"{img.stem}.txt"
        count = 0
        if lbl.is_file():
            count = len(
                [
                    ln
                    for ln in lbl.read_text(encoding="utf-8").splitlines()
                    if ln.strip()
                ]
            )
        gt_counts.append(count)
    return images, gt_counts


def main():
    parser = argparse.ArgumentParser(description="评估签子计数模型")
    parser.add_argument("--model", default="models/skewers-obb.pt")
    parser.add_argument("--data", default="data/skewers/data.yaml")
    parser.add_argument("--imgsz", type=int, default=1024)
    parser.add_argument("--device", default="0")
    parser.add_argument("--conf", type=float, default=0.25)
    parser.add_argument(
        "--skip-map", action="store_true", help="跳过 mAP 计算，只统计计数误差"
    )
    args = parser.parse_args()

    model_path = Path(args.model)
    data_path = Path(args.data)
    if not model_path.is_file():
        raise SystemExit(f"错误：模型文件不存在：{model_path}（请先执行 make train）")
    if not data_path.is_file():
        raise SystemExit(f"错误：未找到 {data_path}（请先执行 make dataset-prepare）")

    images, gt_counts = load_val_sources(data_path)
    if not images:
        raise SystemExit("错误：验证集为空，无法评估")

    model = YOLO(str(model_path))
    device = args.device

    all_confs = []
    for res in model.predict(
        sources=[str(p) for p in images],
        conf=0.05,
        imgsz=args.imgsz,
        device=device,
        stream=True,
        verbose=False,
    ):
        if res.obb is not None and res.obb.conf is not None:
            all_confs.append(res.obb.conf.cpu().numpy().tolist())
        else:
            all_confs.append([])

    thresholds = [0.10, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40, 0.50]
    if args.conf not in thresholds:
        thresholds.append(args.conf)
        thresholds.sort()

    print("== 计数误差统计（验证集） ==")
    print(f"模型：{model_path}")
    print(f"验证图片：{len(images)} 张，真实框总数：{sum(gt_counts)}")
    print(f"{'阈值':>8} {'预测总数':>8} {'MAE':>8} {'完全正确率':>10} {'最大误差':>8}")
    best_thr = thresholds[0]
    best_mae = float("inf")
    for thr in thresholds:
        pred_counts = [sum(1 for c in confs if c >= thr) for confs in all_confs]
        errors = [abs(p - g) for p, g in zip(pred_counts, gt_counts)]
        mae = sum(errors) / len(errors)
        exact = sum(1 for e in errors if e == 0) / len(errors)
        print(
            f"{thr:>8.2f} {sum(pred_counts):>8d} {mae:>8.3f} {exact * 100:>9.1f}% {max(errors):>8d}"
        )
        if mae < best_mae:
            best_mae = mae
            best_thr = thr
    print(
        f"建议置信度阈值：{best_thr:.2f}（MAE={best_mae:.3f}），启动服务时通过 CONF_THRESHOLD={best_thr:.2f} 传入"
    )

    if not args.skip_map:
        try:
            metrics = model.val(
                data=str(data_path),
                imgsz=args.imgsz,
                device=device,
                split="val",
                verbose=False,
            )
            box = metrics.box
            print("== 检测指标（mAP） ==")
            print(f"mAP50：{float(box.map50):.4f}")
            print(f"mAP50-95：{float(box.map):.4f}")
            print(f"Precision：{float(box.mp):.4f}  Recall：{float(box.mr):.4f}")
        except Exception as exc:
            print(f"提示：mAP 计算失败（不影响计数评估）：{exc}")


if __name__ == "__main__":
    main()
