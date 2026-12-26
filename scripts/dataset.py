#!/usr/bin/env python3
"""签子数据集工具：prepare 将标注转换为 YOLO-OBB 并划分 train/val，check 校验数据集。"""

import argparse
import json
import random
import shutil
import sys
from pathlib import Path

import yaml
from PIL import Image

IMG_EXTS = {".jpg", ".jpeg", ".png", ".bmp", ".webp"}
CLASS_NAME = "skewer"


def is_number(token: str) -> bool:
    try:
        float(token)
        return True
    except ValueError:
        return False


def parse_label_line(line: str, width: int, height: int):
    """解析单行标注，兼容 DOTA 与 YOLO-OBB，返回 (class_id, 8 个归一化坐标, 原始类别字段)。"""
    tokens = line.split()
    if not tokens:
        return None
    if len(tokens) not in (9, 10):
        raise ValueError(f"期望 9 或 10 个字段，实际 {len(tokens)}")

    class_token = None
    coord_tokens = None

    if len(tokens) == 10:
        if is_number(tokens[0]) and is_number(tokens[-1]):
            coord_tokens = tokens[0:8]
            class_token = tokens[8]
        else:
            raise ValueError(
                "10 字段仅支持 DOTA 格式：x1 y1 x2 y2 x3 y3 x4 y4 class difficult"
            )
    else:
        first_num = is_number(tokens[0])
        last_num = is_number(tokens[-1])
        if not first_num:
            class_token = tokens[0]
            coord_tokens = tokens[1:9]
        elif not last_num:
            coord_tokens = tokens[0:8]
            class_token = tokens[8]
        else:
            rest_norm = all(0.0 <= float(v) <= 1.0 + 1e-6 for v in tokens[1:9])
            first_int = float(tokens[0]).is_integer()
            if rest_norm and first_int:
                class_token = tokens[0]
                coord_tokens = tokens[1:9]
            else:
                coord_tokens = tokens[0:8]
                class_token = tokens[8]

    if not all(is_number(v) for v in coord_tokens):
        raise ValueError(f"坐标字段不是数字：{' '.join(coord_tokens)}")

    if is_number(class_token):
        class_id = int(float(class_token))
        if class_id != 0:
            raise ValueError(f"仅支持单类别（编号 0），实际编号 {class_token}")
    else:
        class_id = 0

    values = [float(v) for v in coord_tokens]
    if max(abs(v) for v in values) > 1.5:
        if width <= 0 or height <= 0:
            raise ValueError("图片尺寸无效，无法把像素坐标归一化")
        values = [
            values[i] / width if i % 2 == 0 else values[i] / height for i in range(8)
        ]

    if any(v < -0.01 or v > 1.01 for v in values):
        raise ValueError("归一化坐标超出 [0, 1] 范围")
    values = [min(1.0, max(0.0, v)) for v in values]

    xs = values[0::2]
    ys = values[1::2]
    area = 0.0
    for i in range(4):
        j = (i + 1) % 4
        area += xs[i] * ys[j] - xs[j] * ys[i]
    if abs(area) / 2.0 < 1e-6:
        raise ValueError("旋转框面积过小或四个点重合")

    return class_id, values, class_token


def format_label_line(class_id: int, values) -> str:
    coords = " ".join(f"{v:.6f}" for v in values)
    return f"{class_id} {coords}"


def find_annotation(ann_dir: Path, stem: str):
    candidates = sorted(ann_dir.glob(f"{stem}.txt"))
    if candidates:
        return candidates[0]
    lower = stem.lower()
    for path in sorted(ann_dir.glob("*.txt")):
        if path.stem.lower() == lower:
            return path
    return None


def load_records(raw_dir: Path, ann_dir: Path):
    images = sorted(
        p for p in raw_dir.iterdir() if p.is_file() and p.suffix.lower() in IMG_EXTS
    )
    if not images:
        print(f"错误：原始图片目录为空：{raw_dir}", file=sys.stderr)
        sys.exit(1)

    stems = {}
    for img in images:
        if img.stem in stems:
            print(
                f"错误：存在同名不同扩展名的图片：{stems[img.stem]} 与 {img}",
                file=sys.stderr,
            )
            sys.exit(1)
        stems[img.stem] = img

    records = []
    missing = []
    raw_classes = set()
    for img in images:
        ann = find_annotation(ann_dir, img.stem)
        if ann is None:
            missing.append(img.name)
            continue
        with Image.open(img) as pil_img:
            width, height = pil_img.size
        lines = []
        for lineno, line in enumerate(
            ann.read_text(encoding="utf-8").splitlines(), start=1
        ):
            if not line.strip():
                continue
            try:
                parsed = parse_label_line(line, width, height)
            except ValueError as exc:
                print(f"错误：{ann}:{lineno} {exc}", file=sys.stderr)
                sys.exit(1)
            if parsed is None:
                continue
            class_id, values, class_token = parsed
            raw_classes.add(class_token)
            lines.append(format_label_line(class_id, values))
        records.append({"image": img, "lines": lines})

    if missing:
        preview = ", ".join(missing[:5])
        suffix = " ..." if len(missing) > 5 else ""
        print(f"提示：{len(missing)} 张图片缺少标注文件，已跳过：{preview}{suffix}")

    if not records:
        print(
            "错误：没有可用的「图片 + 标注」配对，请检查 raw/ 与 annotations/ 目录",
            file=sys.stderr,
        )
        sys.exit(1)

    return records, missing, raw_classes


def cmd_prepare(args):
    raw_dir = Path(args.raw).resolve()
    ann_dir = Path(args.annotations).resolve()
    out_dir = Path(args.out).resolve()

    if not raw_dir.is_dir():
        print(f"错误：原始图片目录不存在：{raw_dir}", file=sys.stderr)
        sys.exit(1)
    if not ann_dir.is_dir():
        print(f"错误：标注目录不存在：{ann_dir}", file=sys.stderr)
        sys.exit(1)

    records, missing, raw_classes = load_records(raw_dir, ann_dir)

    rng = random.Random(args.seed)
    indices = list(range(len(records)))
    rng.shuffle(indices)
    if len(records) >= 2 and args.val_ratio > 0:
        val_count = max(1, round(len(records) * args.val_ratio))
        val_count = min(val_count, len(records) - 1)
    else:
        val_count = 0
    val_indices = set(indices[:val_count])

    if args.clean:
        for sub in ("images", "labels"):
            target = out_dir / sub
            if target.exists():
                shutil.rmtree(target)

    splits = {"train": [], "val": []}
    for idx, record in enumerate(records):
        split = "val" if idx in val_indices else "train"
        img_dst_dir = out_dir / "images" / split
        lbl_dst_dir = out_dir / "labels" / split
        img_dst_dir.mkdir(parents=True, exist_ok=True)
        lbl_dst_dir.mkdir(parents=True, exist_ok=True)
        img_dst = img_dst_dir / record["image"].name
        shutil.copy2(record["image"], img_dst)
        (lbl_dst_dir / f"{record['image'].stem}.txt").write_text(
            "\n".join(record["lines"]) + ("\n" if record["lines"] else ""),
            encoding="utf-8",
        )
        splits[split].append(record)

    data_yaml = {
        "path": str(out_dir),
        "train": "images/train",
        "val": "images/val",
        "names": {0: CLASS_NAME},
    }
    (out_dir / "data.yaml").write_text(
        yaml.safe_dump(data_yaml, allow_unicode=True, sort_keys=False),
        encoding="utf-8",
    )

    total_boxes = sum(len(r["lines"]) for r in records)
    print("== 数据集准备完成 ==")
    print(f"输出目录：{out_dir}")
    print(f"data.yaml：{out_dir / 'data.yaml'}")
    print(f"标注类别原始名称：{sorted(raw_classes) or ['(默认)']}")
    print(f"总图片：{len(records)}（跳过未标注 {len(missing)} 张）")
    print(f"train：{len(splits['train'])} 张；val：{len(splits['val'])} 张")
    print(f"标注框总数：{total_boxes}")
    if len(records) < 50:
        print("提示：样本量较少，建议至少准备数百张不同摆放、光照、遮挡情况的图片")


def cmd_check(args):
    out_dir = Path(args.out).resolve()
    data_yaml_path = out_dir / "data.yaml"
    if not data_yaml_path.is_file():
        print(
            f"错误：未找到 {data_yaml_path}，请先执行 make dataset-prepare",
            file=sys.stderr,
        )
        sys.exit(1)

    data = yaml.safe_load(data_yaml_path.read_text(encoding="utf-8"))
    root = Path(data.get("path", out_dir))
    if not root.is_absolute():
        root = (data_yaml_path.parent / root).resolve()

    ok = True
    total_boxes = 0
    total_images = 0
    for split_key in ("train", "val"):
        split_value = data.get(split_key)
        if not split_value:
            print(f"警告：data.yaml 缺少 {split_key} 配置")
            continue
        img_dir = root / split_value
        lbl_dir = root / "labels" / split_key
        if not img_dir.is_dir():
            print(f"错误：图片目录不存在：{img_dir}", file=sys.stderr)
            ok = False
            continue
        images = sorted(
            p for p in img_dir.iterdir() if p.is_file() and p.suffix.lower() in IMG_EXTS
        )
        split_boxes = 0
        missing_labels = 0
        empty_labels = 0
        bad_lines = 0
        for img in images:
            total_images += 1
            lbl = lbl_dir / f"{img.stem}.txt"
            if not lbl.is_file():
                missing_labels += 1
                continue
            with Image.open(img) as pil_img:
                width, height = pil_img.size
            lines = [
                ln for ln in lbl.read_text(encoding="utf-8").splitlines() if ln.strip()
            ]
            if not lines:
                empty_labels += 1
                continue
            for lineno, line in enumerate(lines, start=1):
                try:
                    parse_label_line(line, width, height)
                except ValueError as exc:
                    print(f"错误：{lbl}:{lineno} {exc}", file=sys.stderr)
                    bad_lines += 1
            split_boxes += len(lines)

        total_boxes += split_boxes
        print(
            f"[{split_key}] 图片 {len(images)} 张，标注框 {split_boxes} 个，缺失标签 {missing_labels}，空标签 {empty_labels}，非法行 {bad_lines}"
        )
        if missing_labels or bad_lines:
            ok = False
        if split_key == "val" and len(images) == 0:
            print("警告：val 集为空，训练时无法评估")

    if total_images == 0:
        print("错误：数据集中没有图片，请先执行 make dataset-prepare", file=sys.stderr)
        ok = False

    if not ok:
        print("结果：数据集校验失败")
        sys.exit(1)
    print(f"结果：数据集校验通过（图片 {total_images} 张，标注框 {total_boxes} 个）")
    print(
        json.dumps({"images": total_images, "boxes": total_boxes}, ensure_ascii=False)
    )


def main():
    parser = argparse.ArgumentParser(description="签子 YOLO-OBB 数据集工具")
    sub = parser.add_subparsers(dest="command", required=True)

    p_prepare = sub.add_parser("prepare", help="转换标注并划分 train/val")
    p_prepare.add_argument("--raw", default="data/skewers/raw", help="原始图片目录")
    p_prepare.add_argument(
        "--annotations",
        default="data/skewers/annotations",
        help="标注文件目录（每张图一个 txt）",
    )
    p_prepare.add_argument("--out", default="data/skewers", help="数据集输出目录")
    p_prepare.add_argument("--val-ratio", type=float, default=0.2, help="验证集比例")
    p_prepare.add_argument("--seed", type=int, default=42, help="随机种子")
    p_prepare.add_argument(
        "--clean", action="store_true", help="重建前清理旧的 images/labels"
    )
    p_prepare.set_defaults(func=cmd_prepare)

    p_check = sub.add_parser("check", help="校验数据集完整性")
    p_check.add_argument("--out", default="data/skewers", help="数据集目录")
    p_check.set_defaults(func=cmd_check)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
