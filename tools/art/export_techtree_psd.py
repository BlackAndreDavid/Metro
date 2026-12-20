"""Export layered PSD assets and exact 3840x2160 layout coordinates from techtree.psd."""
import json
import time
from pathlib import Path
from PIL import Image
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


def save_full_alpha_layer(layer, canvas_size, out_path):
    """Export a full-canvas layer with raw un-multiplied alpha (opacity applied by shader)."""
    im = layer.topil().convert("RGBA")
    if im.size == canvas_size and layer.left == 0 and layer.top == 0:
        im.save(out_path)
    else:
        canvas = Image.new("RGBA", canvas_size, (0, 0, 0, 0))
        canvas.paste(im, (layer.left, layer.top))
        canvas.save(out_path)


def export_group_subset(psd, targets, viewport, out_path):
    keep = collect_subtree_ids(psd, targets)
    # Temporarily ensure targets and ancestors are visible for composite
    saved_vis = []
    for t in targets:
        node = t
        while node is not None and node != psd:
            saved_vis.append((node, node.visible))
            node.visible = True
            node = node.parent
    try:
        im = psd.composite(
            viewport=viewport,
            force=True,
            layer_filter=lambda l, k=keep: id(l) in k,
        )
    finally:
        for node, vis in reversed(saved_vis):
            node.visible = vis
    im.save(out_path)
    return im


def main():
    t0 = time.time()
    repo_root = Path(__file__).resolve().parents[2]
    psd_path = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs\UIs\techtree\techtree.psd")
    out_dir = repo_root / "Game/assets/textures/ui_techtree"
    out_dir.mkdir(parents=True, exist_ok=True)
    layout_path = repo_root / "Game/content/techtree_psd_layout.json"

    limits = ParseLimits(max_objects=50_000_000, max_nesting_depth=256)
    psd = PSDImage.open(psd_path, parse_limits=limits)
    canvas = (psd.width, psd.height)
    print(f"Opened {psd_path.name} ({psd.width}x{psd.height}) in {time.time() - t0:.1f}s", flush=True)

    # 1. Background + title louver strip + title translucent rect (preserves exact MULTIPLY blend)
    bg_grp = find_layer(psd, "background")
    louver = find_layer(psd, "metal_vent_louver_strip")
    title_rect = find_layer(psd, "矩形 1379")
    export_group_subset(psd, [bg_grp, louver, title_rect], (0, 0, psd.width, psd.height), out_dir / "bg.png")
    print("[1/6] bg.png", flush=True)

    # 2. Dark angle SoftLight layers (raw opacity=153 -> 0.6 in shader)
    da_grp = find_layer(psd, "dark_angle")
    da_children = list(da_grp)
    save_full_alpha_layer(da_children[0], canvas, out_dir / "dark_angle_0.png")
    save_full_alpha_layer(da_children[1], canvas, out_dir / "dark_angle_1.png")
    da_opacities = [round(c.opacity / 255.0, 4) for c in da_children[:2]]
    print(f"[2/6] dark_angle_0/1.png (opacities={da_opacities})", flush=True)

    # 3. Three perspective background wheels (export at full opacity so Godot controls active vs locked alpha)
    wheel_bg_rects = {}
    for idx, name in enumerate(("wheel-perspective 拷贝", "wheel-perspective 拷贝 2", "wheel-perspective 拷贝 3")):
        w = find_layer(psd, name)
        im = w.topil().convert("RGBA")
        im.save(out_dir / f"wheel_bg_{idx}.png")
        wheel_bg_rects[str(idx + 1)] = [w.left, w.top, w.width, w.height]
    print("[3/6] wheel_bg_0..2.png", flush=True)

    # 4. Left-side dynamic wheels & axle connectors (visible + hidden wheel-invisible)
    wheel_vis_grp = find_layer(psd, "wheel")
    wheel_inv_grp = find_layer(psd, "wheel-invisible")
    w_l1 = find_child(wheel_vis_grp, "wheel-l1")
    w_l2 = find_child(wheel_inv_grp, "wheel-l2")
    w_l3 = find_child(wheel_inv_grp, "wheel-l3")
    c_12 = find_child(wheel_vis_grp, "metro_wheel_connect")
    c_23 = find_child(wheel_inv_grp, "metro_wheel_connect 拷贝")

    left_wheels = {}
    for key, layer in [("l1", w_l1), ("l2", w_l2), ("l3", w_l3)]:
        im = layer.topil().convert("RGBA")
        im.save(out_dir / f"wheel_{key}.png")
        left_wheels[key] = [layer.left, layer.top, layer.width, layer.height]

    connectors = {}
    for key, layer in [("12", c_12), ("23", c_23)]:
        im = layer.topil().convert("RGBA")
        im.save(out_dir / f"wheel_connect_{key}.png")
        connectors[key] = [layer.left, layer.top, layer.width, layer.height]
    print("[4/6] wheel_l1..3 + wheel_connect_12/23", flush=True)

    # 5. Course cards (text-free, padded for DropShadow) + action circle + thumb icon + return button
    text_grp = find_layer(psd, "text")
    l1_grp = find_child(text_grp, "l1")
    l2_grp = find_child(text_grp, "l2")
    l3_grp = find_child(text_grp, "l3")
    ret_grp = find_child(text_grp, "return")

    # Active/learned card shapes from l2 (textbox + both nameboxes)
    l2_tb = find_child(l2_grp, "textbox")
    l2_nbs = [c for c in l2_grp if c.name == "namebox"]
    pad = 24
    l2_card_vp = (
        min(l2_tb.left, *(n.left for n in l2_nbs)) - pad,
        min(l2_tb.top, *(n.top for n in l2_nbs)) - pad,
        max(l2_tb.right, *(n.right for n in l2_nbs)) + pad,
        max(l2_tb.bottom, *(n.bottom for n in l2_nbs)) + pad,
    )
    export_group_subset(psd, [l2_tb, *l2_nbs], l2_card_vp, out_dir / "card_active.png")

    # Locked card shapes from l3 (textbox op=77 + both nameboxes shifted left)
    l3_tb = find_child(l3_grp, "textbox")
    l3_nbs = [c for c in l3_grp if c.name == "namebox"]
    l3_card_vp = (
        min(l3_tb.left, *(n.left for n in l3_nbs)) - pad,
        min(l3_tb.top, *(n.top for n in l3_nbs)) - pad,
        max(l3_tb.right, *(n.right for n in l3_nbs)) + pad,
        max(l3_tb.bottom, *(n.bottom for n in l3_nbs)) + pad,
    )
    export_group_subset(psd, [l3_tb, *l3_nbs], l3_card_vp, out_dir / "card_locked.png")

    # Action circle (椭圆) from l2
    circle_layer = find_child(l2_grp, "<椭圆>")
    circle_vp = (circle_layer.left - pad, circle_layer.top - pad, circle_layer.right + pad, circle_layer.bottom + pad)
    export_group_subset(psd, [circle_layer], circle_vp, out_dir / "action_circle.png")

    # Thumb icon from l1 (<路径> + <编组>)
    thumb_a = find_child(l1_grp, "<路径>")
    thumb_b = find_child(l1_grp, "<编组>")
    thumb_vp = (
        min(thumb_a.left, thumb_b.left) - 4,
        min(thumb_a.top, thumb_b.top) - 4,
        max(thumb_a.right, thumb_b.right) + 4,
        max(thumb_a.bottom, thumb_b.bottom) + 4,
    )
    export_group_subset(psd, [thumb_a, thumb_b], thumb_vp, out_dir / "thumb_icon.png")

    # Return button background (<矩形>) with drop shadow
    ret_rect = find_child(ret_grp, "<矩形>")
    ret_vp = (ret_rect.left - pad, ret_rect.top - pad, ret_rect.right + pad, ret_rect.bottom + pad)
    export_group_subset(psd, [ret_rect], ret_vp, out_dir / "return_btn.png")
    print("[5/6] card_active/locked, action_circle, thumb_icon, return_btn", flush=True)

    # 6. Collect exact layout rects (convert viewport bbox [x0,y0,x1,y1] -> [x,y,w,h])
    def to_xywh(b):
        return [int(b[0]), int(b[1]), int(b[2] - b[0]), int(b[3] - b[1])]

    l1_tb = find_child(l1_grp, "textbox")
    l1_nbs = sorted([c for c in l1_grp if c.name == "namebox"], key=lambda c: c.left)
    l2_nbs_sorted = sorted(l2_nbs, key=lambda c: c.left)
    l3_nbs_sorted = sorted(l3_nbs, key=lambda c: c.left)
    l1_circle = find_child(l1_grp, "<椭圆>")

    def layer_xywh(l):
        return [l.left, l.top, l.width, l.height]

    layout = {
        "version": 1,
        "psd_canvas": [psd.width, psd.height],
        "dark_angle_opacities": da_opacities,
        "rects": {
            "title_text": [456, 326, 649, 61],
            "skill_heading": [3382, 179, 238, 114],
            "return_btn": to_xywh(ret_vp),
            "return_text": layer_xywh(find_child(ret_grp, "返回")),
            "card_active_size": [l2_card_vp[2] - l2_card_vp[0], l2_card_vp[3] - l2_card_vp[1]],
            "card_locked_size": [l3_card_vp[2] - l3_card_vp[0], l3_card_vp[3] - l3_card_vp[1]],
            "action_circle_size": [circle_vp[2] - circle_vp[0], circle_vp[3] - circle_vp[1]],
            "thumb_icon_offset_in_circle": [thumb_vp[0] - (l1_circle.left - pad), thumb_vp[1] - (l1_circle.top - pad), thumb_vp[2] - thumb_vp[0], thumb_vp[3] - thumb_vp[1]],
            "wheel_bg": wheel_bg_rects,
            "left_wheels": left_wheels,
            "wheel_connectors": connectors,
            "levels": {
                "1": {
                    "card_active_pos": [l2_card_vp[0], l1_tb.top - (l2_tb.top - l2_card_vp[1])],
                    "card_locked_pos": [l3_card_vp[0], l1_tb.top - (l3_tb.top - l3_card_vp[1])],
                    "namebox_main": layer_xywh(l1_nbs[0]),
                    "namebox_badge": layer_xywh(l1_nbs[1]),
                    "circle_pos": [l1_circle.left - pad, l1_circle.top - pad],
                    "circle_rect": layer_xywh(l1_circle),
                    "parts_header_pos": [578, 1776],
                    "parts_list_pos": [535, 1839],
                    "wheel_bg_rect": wheel_bg_rects["1"],
                },
                "2": {
                    "card_active_pos": [l2_card_vp[0], l2_card_vp[1]],
                    "card_locked_pos": [l3_card_vp[0], l2_tb.top - (l3_tb.top - l3_card_vp[1])],
                    "namebox_main": layer_xywh(l2_nbs_sorted[0]),
                    "namebox_badge": layer_xywh(l2_nbs_sorted[1]),
                    "circle_pos": [circle_vp[0], circle_vp[1]],
                    "circle_rect": layer_xywh(circle_layer),
                    "parts_header_pos": [576, 1235],
                    "parts_list_pos": [540, 1298],
                    "wheel_bg_rect": wheel_bg_rects["2"],
                },
                "3": {
                    "card_active_pos": [l2_card_vp[0], l3_tb.top - (l2_tb.top - l2_card_vp[1])],
                    "card_locked_pos": [l3_card_vp[0], l3_card_vp[1]],
                    "namebox_main": layer_xywh(l3_nbs_sorted[0]),
                    "namebox_badge": layer_xywh(l3_nbs_sorted[1]),
                    "circle_pos": [circle_vp[0], l3_tb.top - (l2_tb.top - circle_vp[1])],
                    "circle_rect": [circle_layer.left, l3_tb.top - (l2_tb.top - circle_layer.top), circle_layer.width, circle_layer.height],
                    "parts_header_pos": [576, 694],
                    "parts_list_pos": [542, 757],
                    "wheel_bg_rect": wheel_bg_rects["3"],
                },
            },
        },
        "typography": {
            "title": {"font": "Bold", "size": 60, "tracking": 100, "color": "f15a24", "inner_color": "f7931e"},
            "skill_heading": {"font": "Bold", "size": 120, "tracking": 25, "color": "d1d5d6"},
            "course_title": {"font": "Medium", "size": 48, "tracking": 25, "color": "d1d5d6"},
            "badge": {"font": "Medium", "size": 36, "tracking": 25, "color": "d1d5d6"},
            "body": {"font": "Regular", "size": 36, "tracking": 100, "color": "342743"},
            "cta": {"font": "Bold", "size": 48, "tracking": 25, "color": "d1d5d6"},
            "return": {"font": "Medium", "size": 48, "tracking": 25, "color": "cccccc"},
        },
    }
    layout_path.write_text(json.dumps(layout, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"[6/6] Techtree PSD export complete in {time.time() - t0:.1f}s!", flush=True)


if __name__ == "__main__":
    main()
