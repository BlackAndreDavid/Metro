"""Export updated shop.psd (12/19 23:45) assets including locker-name badge and drag-hint badge."""
import json
import time
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from psd_tools import PSDImage
from psd_tools.psd.parse_limits import ParseLimits


def find_layer(layers, name):
    for layer in layers:
        if layer.name == name:
            return layer
        if layer.is_group():
            found = find_layer(layer, name)
            if found is not None:
                return found
    return None


def find_child(group, name):
    for child in group:
        if child.name == name:
            return child
    return None


def collect_subtree_ids(psd, targets):
    keep = set()
    for t in targets:
        if t is None:
            continue
        keep.add(id(t))
        if t.is_group():
            for d in t.descendants():
                keep.add(id(d))
        p = t.parent
        while p is not None and p != psd:
            keep.add(id(p))
            p = p.parent
    return keep


def export_subset(psd, targets, viewport, out_path):
    keep = collect_subtree_ids(psd, targets)
    im = psd.composite(viewport=viewport, force=True, layer_filter=lambda l, k=keep: id(l) in k)
    im.save(out_path)
    return im


def main():
    t0 = time.time()
    repo_root = Path(__file__).resolve().parents[2]
    psd_path = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs\UIs\shop\shop.psd")
    out_dir = repo_root / "Game/assets/textures/ui_shop"
    out_dir.mkdir(parents=True, exist_ok=True)
    layout_path = repo_root / "Game/content/shop_psd_layout.json"

    limits = ParseLimits(max_objects=50_000_000, max_nesting_depth=256)
    psd = PSDImage.open(psd_path, parse_limits=limits)
    pad = 24

    # Re-export updated counter_table (updated Metal038 texture), locker_bottom (without old 矩形 3),
    # mainchr (with OuterGlow), locker_name_badge, and drag_hint_badge!
    table_grp = find_layer(psd, "table")
    export_subset(psd, [table_grp], (150, 0, 3690, 1300), out_dir / "counter_table.png")

    lb_grp = find_layer(psd, "locker-bottom")
    lb_vp = (lb_grp.left - pad, lb_grp.top - pad, lb_grp.right + pad, lb_grp.bottom + pad)
    export_subset(psd, [lb_grp], lb_vp, out_dir / "locker_bottom.png")

    mainchr = find_layer(psd, "mainchr.png")
    mc_vp = (0, mainchr.top, mainchr.right + 16, psd.height)
    export_subset(psd, [mainchr], mc_vp, out_dir / "mainchr.png")

    # locker-name badge (图层 23 without static text)
    ln_grp = find_layer(psd, "locker-name")
    ln_bg = find_child(ln_grp, "图层 23")
    ln_vp = (ln_bg.left - 16, ln_bg.top - 16, ln_bg.right + 16, ln_bg.bottom + 16)
    export_subset(psd, [ln_bg], ln_vp, out_dir / "locker_name_badge.png")

    # 一键整理 / drag hint badge (图层 5 拷贝 3 + 拷贝 4 without static text)
    hint_grp = find_layer(psd, "一键整理")
    h1 = find_child(hint_grp, "图层 5 拷贝 3")
    h2 = find_child(hint_grp, "图层 5 拷贝 4")
    h_vp = (
        min(h1.left, h2.left) - 8,
        min(h1.top, h2.top) - 8,
        max(h1.right, h2.right) + 8,
        max(h1.bottom, h2.bottom) + 8,
    )
    export_subset(psd, [h1, h2], h_vp, out_dir / "drag_hint_badge.png")

    # Update layout JSON with new badge rects while preserving everything else
    layout = json.loads(layout_path.read_text(encoding="utf-8"))
    layout["rects"]["locker_bottom"] = [lb_vp[0], lb_vp[1], lb_vp[2] - lb_vp[0], lb_vp[3] - lb_vp[1]]
    layout["rects"]["mainchr"] = [mc_vp[0], mc_vp[1], mc_vp[2] - mc_vp[0], mc_vp[3] - mc_vp[1]]
    layout["rects"]["locker_name_badge"] = [ln_vp[0], ln_vp[1], ln_vp[2] - ln_vp[0], ln_vp[3] - ln_vp[1]]
    layout["rects"]["drag_hint_badge"] = [h_vp[0], h_vp[1], h_vp[2] - h_vp[0], h_vp[3] - h_vp[1]]
    layout["rects"]["drag_hint_text"] = [3077, 1415, 287, 24]
    layout["rects"]["locker_title"] = [517, 1411, 189, 58]
    layout["typography"]["drag_hint"] = {"font": "Medium", "size": 24, "tracking": 100, "color": "ffffff"}
    layout["typography"]["locker_title_v2"] = {"font": "Medium", "size": 60, "tracking": 100, "color": "cccccc"}
    layout_path.write_text(json.dumps(layout, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Updated shop PSD export complete in {time.time() - t0:.1f}s!", flush=True)


if __name__ == "__main__":
    main()
