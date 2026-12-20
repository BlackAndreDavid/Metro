"""Export layered PSD assets from updated carriage-only.psd (5080x2160) & carriage-fin.psd (3840x2160)."""
import json
import time
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from psd_tools import PSDImage
from psd_tools.constants import Tag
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


def collect_subtree_ids(psd, targets, exclude=None):
    exclude = exclude or set()
    keep = set()
    for t in targets:
        if t is None or id(t) in exclude:
            continue
        keep.add(id(t))
        if t.is_group():
            for d in t.descendants():
                if id(d) not in exclude:
                    keep.add(id(d))
        p = t.parent
        while p is not None and p != psd:
            keep.add(id(p))
            p = p.parent
    return keep


def collect_subtree_all(target):
    s = {id(target)}
    if target.is_group():
        for d in target.descendants():
            s.add(id(d))
    return s


def build_gradient_lut(gm_layer) -> np.ndarray:
    gd = gm_layer.tagged_blocks.get(Tag.GRADIENT_MAP).data
    stops = sorted(
        [(s.location / 4096.0, tuple(min(255.0, c / 257.0) for c in s.color[:3])) for s in gd.color_stops],
        key=lambda x: x[0],
    )
    dedup = {}
    for loc, col in stops:
        dedup[round(loc, 6)] = col
    pts = sorted(dedup.items(), key=lambda x: x[0])
    xs = np.array([p[0] for p in pts], dtype=np.float32)
    ys = np.array([p[1] for p in pts], dtype=np.float32)
    t = np.linspace(0.0, 1.0, 256, dtype=np.float32)
    lut = np.zeros((256, 3), dtype=np.uint8)
    for ch in range(3):
        lut[:, ch] = np.clip(np.interp(t, xs, ys[:, ch]).round(), 0, 255).astype(np.uint8)
    return lut


def apply_gradient_map(img: Image.Image, lut: np.ndarray) -> Image.Image:
    arr = np.asarray(img.convert("RGBA"))
    lum = np.clip(
        (0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]).round(),
        0,
        255,
    ).astype(np.uint8)
    out = arr.copy()
    out[..., :3] = lut[lum]
    return Image.fromarray(out, mode="RGBA")


def add_outer_stroke(img: Image.Image, px: int = 6, color=(20, 24, 30, 204)) -> Image.Image:
    arr = np.asarray(img.convert("RGBA"))
    alpha = Image.fromarray(arr[..., 3], mode="L")
    dilated = np.asarray(alpha.filter(ImageFilter.MaxFilter(px * 2 + 1)), dtype=np.uint8)
    stroke_rgba = np.zeros_like(arr)
    stroke_rgba[..., 0], stroke_rgba[..., 1], stroke_rgba[..., 2] = color[0], color[1], color[2]
    stroke_rgba[..., 3] = (dilated.astype(np.float32) * (color[3] / 255.0)).round().astype(np.uint8)
    out = Image.fromarray(stroke_rgba, mode="RGBA")
    out.alpha_composite(img.convert("RGBA"))
    return out


def make_stroke_only(alpha_img: Image.Image, px: int = 6, color=(20, 24, 30, 204)) -> Image.Image:
    a = np.asarray(alpha_img.convert("L"), dtype=np.uint8)
    dilated = np.asarray(Image.fromarray(a, mode="L").filter(ImageFilter.MaxFilter(px * 2 + 1)), dtype=np.uint8)
    ring = np.clip(dilated.astype(np.int16) - a.astype(np.int16), 0, 255).astype(np.uint8)
    rgba = np.zeros((a.shape[0], a.shape[1], 4), dtype=np.uint8)
    rgba[..., 0], rgba[..., 1], rgba[..., 2] = color[0], color[1], color[2]
    rgba[..., 3] = (ring.astype(np.float32) * (color[3] / 255.0)).round().astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def save_full_alpha_layer(layer, canvas_size, out_path):
    im = layer.topil().convert("RGBA")
    if im.size == canvas_size and layer.left == 0 and layer.top == 0:
        im.save(out_path)
    else:
        canvas = Image.new("RGBA", canvas_size, (0, 0, 0, 0))
        canvas.paste(im, (layer.left, layer.top))
        canvas.save(out_path)


def non_zero_bbox(im: Image.Image, fallback=(0, 0, 0, 0)):
    b = im.getbbox()
    return b if b is not None else fallback


def main():
    t0 = time.time()
    repo_root = Path(__file__).resolve().parents[2]
    only_path = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs\UIs\carriage\carriage-only.psd")
    fin_path = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs\UIs\carriage\carriage-fin.psd")
    out_dir = repo_root / "Game/assets/textures/ui_carriage"
    out_dir.mkdir(parents=True, exist_ok=True)
    layout_path = repo_root / "Game/content/carriage_psd_layout.json"

    limits = ParseLimits(max_objects=50_000_000, max_nesting_depth=256)

    # Part A: carriage-fin.psd (outer background, settings, dark_angle)
    fin_psd = PSDImage.open(fin_path, parse_limits=limits)
    bg_grp = find_layer(fin_psd, "background")
    bg_pixel = find_layer(fin_psd, "背景")
    keep_bg = collect_subtree_ids(fin_psd, [bg_pixel, bg_grp])
    bg_im = fin_psd.composite(
        viewport=(0, 0, 4200, fin_psd.height),
        force=True,
        layer_filter=lambda l, k=keep_bg: id(l) in k,
    )
    bg_im.save(out_dir / "bg_outer.png")

    settings_grp = find_layer(fin_psd, "settings")
    tb03 = find_child(settings_grp, "textbox-03")
    tb03.topil().convert("RGBA").save(out_dir / "settings_btn.png")
    settings_rect = [tb03.left, tb03.top, tb03.width, tb03.height]

    da_grp = find_layer(fin_psd, "dark_angle")
    da_children = list(da_grp)
    save_full_alpha_layer(da_children[0], (fin_psd.width, fin_psd.height), out_dir / "dark_angle_0.png")
    save_full_alpha_layer(da_children[1], (fin_psd.width, fin_psd.height), out_dir / "dark_angle_1.png")
    da_ops = [round(da_children[0].opacity / 255.0, 4), round(da_children[1].opacity / 255.0, 4)]
    del fin_psd
    print(f"[1/6] carriage-fin layers exported in {time.time() - t0:.1f}s", flush=True)

    # Part B: updated carriage-only.psd (5080x2160)
    psd = PSDImage.open(only_path, parse_limits=limits)
    gm_layer = find_layer(psd, "渐变映射 1")
    lut = build_gradient_lut(gm_layer)
    cw, ch = psd.width, psd.height
    full_vp = (0, 0, cw, ch)

    altered_grp = find_layer(psd, "carriage-altered")
    inter_grp = find_layer(psd, "interact")
    noalter_grp = find_layer(psd, "carriage-noalter")
    front_grp = find_layer(psd, "front")
    info_grp = find_layer(psd, "info-screen")

    desk_layer = find_layer(psd, "12_桌子")
    laptop_layer = find_child(inter_grp, "06_笔记本电脑")
    screen_layer = find_child(inter_grp, "02_壁挂屏")
    door_layer = find_child(inter_grp, "main-door")
    trade_win_layer = find_child(inter_grp, "trade-window")
    charging_layer = find_child(inter_grp, "charging")
    charging_bolt = find_child(inter_grp, "形状 1")
    locker_layer = find_child(inter_grp, "04_储物柜")
    seat_layer = find_child(noalter_grp, "14_原车厢座椅")
    blanket_layer = find_child(noalter_grp, "15_座椅毯子")
    blanket_shade = find_child(noalter_grp, "图层 4")
    bed_layer = find_child(noalter_grp, "08_折叠床")
    bag_grp = find_child(noalter_grp, "bag")
    left_wire_layer = find_child(noalter_grp, "图层 5")

    # 1. carriage_base.png (NOW includes static 09_壁架与物资 inside window group!)
    exclude_base = set()
    for node in [
        desk_layer, laptop_layer, screen_layer, door_layer,
        trade_win_layer, charging_layer, charging_bolt, locker_layer,
        seat_layer, blanket_layer, blanket_shade, bed_layer, bag_grp,
    ]:
        exclude_base |= collect_subtree_all(node)

    keep_base = collect_subtree_ids(psd, [altered_grp, left_wire_layer], exclude=exclude_base)
    base_raw = psd.composite(viewport=full_vp, force=True, layer_filter=lambda l, k=keep_base: id(l) in k)
    apply_gradient_map(base_raw, lut).save(out_dir / "carriage_base.png")
    print("[2/6] carriage_base.png (with static shelf)", flush=True)

    # 2. trade_window split: MULTIPLY glass fill + NORMAL 6px stroke so background texture shows through!
    pad = 16
    tw_vp = (trade_win_layer.left - pad, trade_win_layer.top - pad, trade_win_layer.right + pad, trade_win_layer.bottom + pad)
    tw_canvas = Image.new("RGBA", (tw_vp[2] - tw_vp[0], tw_vp[3] - tw_vp[1]), (0, 0, 0, 0))
    tw_raw = trade_win_layer.topil().convert("RGBA")
    tw_canvas.paste(tw_raw, (pad, pad))
    # Save fill with gradient map applied so it multiplies cleanly over carriage_base wall texture
    tw_fill = apply_gradient_map(tw_canvas, lut)
    tw_fill.save(out_dir / "trade_window_fill.png")
    tw_stroke = make_stroke_only(tw_canvas.getchannel("A"), px=6, color=(20, 24, 30, 204))
    tw_stroke.save(out_dir / "trade_window_stroke.png")
    # Also save plain combined preview if referenced
    print("[3/6] trade_window_fill.png (MULTIPLY) + trade_window_stroke.png (NORMAL)", flush=True)

    # 3. Seat group
    seat_vp = (
        min(seat_layer.left, blanket_layer.left, blanket_shade.left) - pad,
        min(seat_layer.top, blanket_layer.top, blanket_shade.top) - pad,
        max(seat_layer.right, blanket_layer.right, blanket_shade.right) + pad,
        max(seat_layer.bottom, blanket_layer.bottom, blanket_shade.bottom) + pad,
    )
    keep_seat = collect_subtree_ids(psd, [seat_layer, blanket_layer, blanket_shade])
    psd.composite(viewport=seat_vp, force=True, layer_filter=lambda l, k=keep_seat: id(l) in k).save(out_dir / "seat_group.png")

    # 4. Interactive furniture slices (note: laptop & wall_screen in updated PSD have canvas-sized bbox; detect actual pixel bbox!)
    def export_item(targets, out_name, apply_gm=True, extra_stroke=False, glow_pad=34, known_rect=None):
        if known_rect is not None:
            lx0, ly0, lx1, ly1 = known_rect
        else:
            lx0 = min(t.left for t in targets)
            ly0 = min(t.top for t in targets)
            lx1 = max(t.right for t in targets)
            ly1 = max(t.bottom for t in targets)
        x0 = max(0, lx0 - glow_pad)
        y0 = max(0, ly0 - glow_pad)
        x1 = min(cw, lx1 + glow_pad)
        y1 = min(ch, ly1 + glow_pad)
        vp = (x0, y0, x1, y1)
        keep = collect_subtree_ids(psd, targets)
        im = psd.composite(viewport=vp, force=True, layer_filter=lambda l, k=keep: id(l) in k)
        if extra_stroke:
            im = add_outer_stroke(im, px=6, color=(20, 24, 30, 204))
        if apply_gm:
            im = apply_gradient_map(im, lut)
        # Trim empty transparent edges accurately while preserving coordinates
        nz = im.getbbox()
        if nz is not None:
            im = im.crop(nz)
            x0, y0 = x0 + nz[0], y0 + nz[1]
            x1, y1 = x0 + im.width, y0 + im.height
        im.save(out_dir / out_name)
        return [x0, y0, x1 - x0, y1 - y0]

    rects = {}
    rects["trade_window"] = [tw_vp[0], tw_vp[1], tw_vp[2] - tw_vp[0], tw_vp[3] - tw_vp[1]]
    rects["seat_group"] = [seat_vp[0], seat_vp[1], seat_vp[2] - seat_vp[0], seat_vp[3] - seat_vp[1]]
    # Note updated PSD smartobject bboxes for wall_screen & laptop expanded to 5080x2160; clip to known regions!
    rects["wall_screen"] = export_item([screen_layer], "wall_screen.png", apply_gm=True, glow_pad=24, known_rect=(1360, 728, 1604, 956))
    rects["laptop"] = export_item([laptop_layer], "laptop.png", apply_gm=True, glow_pad=40, known_rect=(1160, 1080, 1570, 1340))
    rects["main_door"] = export_item([door_layer], "main_door.png", apply_gm=True, glow_pad=16)
    rects["locker"] = export_item([locker_layer], "locker.png", apply_gm=True, glow_pad=34)
    rects["charging"] = export_item([charging_layer, charging_bolt], "charging.png", apply_gm=True, glow_pad=16)
    rects["desk"] = export_item([desk_layer], "desk.png", apply_gm=True, extra_stroke=True, glow_pad=16)
    rects["bag"] = export_item([bag_grp], "bag.png", apply_gm=False, glow_pad=12)
    rects["bed"] = export_item([bed_layer], "bed.png", apply_gm=False, glow_pad=16)
    print("[4/6] exported 8 interactive furniture slices", flush=True)

    # 5. Front overlay
    keep_front = collect_subtree_ids(psd, [front_grp])
    psd.composite(viewport=full_vp, force=True, layer_filter=lambda l, k=keep_front: id(l) in k).save(out_dir / "front_overlay.png")
    print("[5/6] front_overlay.png", flush=True)

    # 6. Extract exact updated info-screen clipping rectangles (矩形 1 / 拷贝 / 拷贝 2)
    r_center = find_child(info_grp, "矩形 1")
    r_left = find_child(info_grp, "矩形 1 拷贝")
    r_right = find_child(info_grp, "矩形 1 拷贝 2")

    hover_labels = {
        "wall_screen": {"text": "技能", "rect": [1438, 706, 74, 35]},
        "laptop": {"text": "电脑", "rect": [1369, 1079, 71, 35]},
        "bag": {"text": "背包", "rect": [1665, 1349, 74, 35]},
        "main_door": {"text": "出发探索", "rect": [1927, 1252, 150, 35]},
        "bed": {"text": "休息", "rect": [3400, 1346, 75, 35]},
        "charging": {"text": "充电", "rect": [4133, 623, 74, 35]},
        "locker": {"text": "仓库", "rect": [4038, 1183, 74, 35]},
    }
    hit_rects = {
        "wall_screen": [1383, 751, 197, 182],
        "laptop": [1203, 1123, 323, 175],
        "desk": [desk_layer.left, desk_layer.top, desk_layer.width, desk_layer.height],
        "bag": [bag_grp.left, bag_grp.top, bag_grp.width, bag_grp.height],
        "main_door": [door_layer.left, door_layer.top, door_layer.width, door_layer.height],
        "trade_window": [trade_win_layer.left, trade_win_layer.top, trade_win_layer.width, trade_win_layer.height],
        "bed": [bed_layer.left, bed_layer.top, bed_layer.width, bed_layer.height],
        "charging": [charging_layer.left, charging_layer.top, charging_layer.width, charging_layer.height],
        "locker": [locker_layer.left, locker_layer.top, locker_layer.width, locker_layer.height],
    }

    layout = {
        "version": 2,
        "panorama_size": [cw, ch],
        "viewport_size": [3840, 2160],
        "max_scroll_x": cw - 3840,
        "dark_angle_opacities": da_ops,
        "rects": {
            "layers": rects,
            "hits": hit_rects,
            "settings_btn": settings_rect,
            "led_clip_left": [r_left.left, r_left.top, r_left.width, r_left.height],
            "led_clip_center": [r_center.left, r_center.top, r_center.width, r_center.height],
            "led_clip_right": [r_right.left, r_right.top, r_right.width, r_right.height],
            "desk_water": [892, 1138, 92, 152],
            "desk_ration": [1016, 1180, 146, 108],
        },
        "walk_targets": {
            "wall_screen": {"player_x": 1520, "camera_x": 0},
            "desk": {"player_x": 1160, "camera_x": 0},
            "laptop": {"player_x": 1350, "camera_x": 0},
            "bag": {"player_x": 1730, "camera_x": 0},
            "main_door": {"player_x": 2080, "camera_x": 0},
            "trade_window": {"player_x": 3170, "camera_x": 920},
            "bed": {"player_x": 3560, "camera_x": 1240},
            "charging": {"player_x": 4080, "camera_x": 1240},
            "locker": {"player_x": 4160, "camera_x": 1240},
        },
        "hover_labels": hover_labels,
        "typography": {
            "led_center": {"font": "Bold", "size": 60, "tracking": 100, "outer": "f15a24", "inner": "f7931e"},
            "led_side": {"font": "Medium", "size": 48, "tracking": 100, "color": "f7931e"},
            "hover_label": {"font": "Medium", "size": 36, "tracking": 100, "color": "342743"},
            "settings": {"font": "Bold", "size": 48, "tracking": 25, "color": "3d384c"},
        },
    }
    layout_path.write_text(json.dumps(layout, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"[6/6] Updated carriage PSD export complete in {time.time() - t0:.1f}s!", flush=True)


if __name__ == "__main__":
    main()
