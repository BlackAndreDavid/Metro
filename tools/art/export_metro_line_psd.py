"""Export layered PSD assets and exact station layout metadata from metro_line.psd."""
import json
from pathlib import Path
import time
import numpy as np
from PIL import Image, ImageFilter
from psd_tools import PSDImage
from psd_tools.psd.parse_limits import ParseLimits


TILE_MAX = 4096
PAD = 16

LINE_KEY_MAP = {
    "line-1": "1", "line-2": "2", "line-3": "3", "line-4": "4",
    "line-5": "5", "line-6": "6", "line-7": "7", "line-8": "8",
    "line-9": "9", "line-10": "10", "line-11": "11", "line-12": "12",
    "line-13": "13", "line-14": "14", "line-15": "15", "line-16": "16",
    "line-17": "17", "line-18": "18",
    "pujiang-line": "pujiang",
    "jinshan-railway": "jinshan",
    "airport-link-line": "airport",
    "maglev-line": "maglev",
}


def find_layer(layers, name):
    for layer in layers:
        if layer.name == name:
            return layer
        if layer.is_group():
            found = find_layer(layer, name)
            if found is not None:
                return found
    return None


def ancestors_and_subtree(psd, target):
    keep = {id(target)} | {id(d) for d in target.descendants()}
    parent = target.parent
    while parent is not None and parent != psd:
        keep.add(id(parent))
        parent = parent.parent
    return keep


def apply_line_highlight_fx(base_img: Image.Image) -> Image.Image:
    """Apply line-highlight's exact PS OuterGlow (white, blur=6, range=50%) + Stroke (2px #191e26)."""
    alpha = base_img.getchannel("A")

    # 2px dark stroke (#191e26) outside the line
    stroke_alpha = alpha.filter(ImageFilter.MaxFilter(5))
    stroke_arr = np.array(stroke_alpha, dtype=np.uint8)
    stroke_rgba = np.zeros((base_img.height, base_img.width, 4), dtype=np.uint8)
    stroke_rgba[..., 0] = 25
    stroke_rgba[..., 1] = 30
    stroke_rgba[..., 2] = 38
    stroke_rgba[..., 3] = stroke_arr
    stroke_img = Image.fromarray(stroke_rgba, mode="RGBA")

    # White outer glow (spread ~3%, size=6px, range=50%)
    glow_src = stroke_alpha.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(radius=3.5))
    glow_arr = np.clip(np.array(glow_src, dtype=np.float32) * 1.35, 0, 255).astype(np.uint8)
    glow_rgba = np.full((base_img.height, base_img.width, 4), 255, dtype=np.uint8)
    glow_rgba[..., 3] = glow_arr
    out = Image.fromarray(glow_rgba, mode="RGBA")
    out.alpha_composite(stroke_img)
    out.alpha_composite(base_img)
    return out


def save_image_tiles(image: Image.Image, origin_x: int, origin_y: int, prefix: str, out_dir: Path, tile_size: int = TILE_MAX):
    w, h = image.size
    tiles = []
    row = 0
    for y0 in range(0, h, tile_size):
        y1 = min(h, y0 + tile_size)
        col = 0
        for x0 in range(0, w, tile_size):
            x1 = min(w, x0 + tile_size)
            tile = image.crop((x0, y0, x1, y1))
            bbox = tile.getbbox()
            if bbox is None:
                col += 1
                continue
            trimmed = tile.crop(bbox)
            fname = f"{prefix}_r{row}_c{col}.png"
            trimmed.save(out_dir / fname, optimize=False)
            tiles.append({
                "texture": f"res://assets/textures/ui_metro_map/{fname}",
                "rect": [origin_x + x0 + bbox[0], origin_y + y0 + bbox[1], trimmed.width, trimmed.height],
            })
            col += 1
        row += 1
    return tiles


def main():
    t_start = time.time()
    repo_root = Path(__file__).resolve().parents[2]
    psd_path = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs\UIs\metro_line\metro_line.psd")
    official_json = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs\UIs\metro_line\分层组件\站点与线路_官网数据.json")
    network_json = repo_root / "Game/content/network_map.json"
    out_tex_dir = repo_root / "Game/assets/textures/ui_metro_map"
    out_tex_dir.mkdir(parents=True, exist_ok=True)
    out_layout_path = repo_root / "Game/content/metro_psd_layout.json"

    print(f"Opening PSD: {psd_path}", flush=True)
    limits = ParseLimits(max_objects=50_000_000, max_nesting_depth=256)
    psd = PSDImage.open(psd_path, parse_limits=limits)
    print(f"Opened in {time.time() - t_start:.1f}s ({psd.width}x{psd.height})", flush=True)

    # 1. Fixed background (background + posterize 7)
    t = time.time()
    bg_group = find_layer(psd, "background")
    pz_layer = find_layer(psd, "色调分离 1372")
    line_group = find_layer(psd, "line")
    keep_bg = {id(bg_group)} | {id(d) for d in bg_group.descendants()} | {id(line_group), id(pz_layer)}
    screen_bg = psd.composite(viewport=(0, 0, psd.width, psd.height), layer_filter=lambda l: id(l) in keep_bg)
    screen_bg.save(out_tex_dir / "screen_bg.png")
    print(f"[1/9] screen_bg.png in {time.time() - t:.1f}s", flush=True)

    # 2. Grid overlay
    t = time.time()
    grid_layer = find_layer(psd, "grid")
    grid_img = psd.composite(viewport=(0, 0, psd.width, psd.height), layer_filter=lambda l: l == grid_layer)
    grid_img.save(out_tex_dir / "grid.png")
    print(f"[2/9] grid.png in {time.time() - t:.1f}s", flush=True)

    # 3. Dark angle SoftLight maps & screen-frame
    t = time.time()
    da_group = find_layer(psd, "dark_angle")
    for idx, child in enumerate(da_group):
        child.topil().save(out_tex_dir / f"dark_angle_{idx}.png")
    sf_group = find_layer(psd, "screen-frame")
    keep_sf = ancestors_and_subtree(psd, sf_group)
    sf_img = psd.composite(viewport=(0, 0, psd.width, psd.height), layer_filter=lambda l: id(l) in keep_sf)
    sf_img.save(out_tex_dir / "screen_frame.png")
    print(f"[3/9] dark_angle + screen_frame in {time.time() - t:.1f}s", flush=True)

    # 4. Selected highlight badge
    badge_layer = find_layer(psd, "badge_tag_terracotta")
    badge_img = badge_layer.topil()
    badge_img.save(out_tex_dir / "selected_badge.png")
    print(f"[4/9] selected_badge.png ({badge_img.size})", flush=True)

    # 5. Right info-board panel (excluding static connector line and static sample text)
    t = time.time()
    info_group = find_layer(psd, "info")
    sg_group = find_layer(psd, "站内收购")
    info_board_layer = find_layer(info_group, "info-board")
    vent_layer = find_layer(info_group, "metal_vent_louver_strip")
    title_bg_layer = find_layer(info_group, "矩形 1379")
    keep_info = {id(info_group), id(info_board_layer), id(vent_layer), id(title_bg_layer)}
    panel_bbox = (
        info_board_layer.left - PAD,
        info_board_layer.top - PAD,
        info_board_layer.right + PAD,
        info_board_layer.bottom + PAD,
    )
    panel_img = psd.composite(viewport=panel_bbox, layer_filter=lambda l: id(l) in keep_info)

    sg_children = list(sg_group)
    bar_trade = sg_children[0]
    panel_img.alpha_composite(bar_trade.topil(), (bar_trade.left - panel_bbox[0], bar_trade.top - panel_bbox[1]))

    bar_dual = sg_children[2]
    bar_dual_im = bar_dual.topil()
    panel_img.alpha_composite(bar_dual_im.crop((0, 0, bar_dual_im.width, 82)), (bar_dual.left - panel_bbox[0], bar_dual.top - panel_bbox[1]))
    panel_img.alpha_composite(bar_dual_im.crop((0, bar_dual_im.height - 82, bar_dual_im.width, bar_dual_im.height)), (bar_dual.left - panel_bbox[0], bar_dual.bottom - 82 - panel_bbox[1]))

    panel_nz = panel_img.getbbox()
    panel_trimmed = panel_img.crop(panel_nz)
    panel_trimmed.save(out_tex_dir / "info_board.png")
    info_board_rect = [
        panel_bbox[0] + panel_nz[0],
        panel_bbox[1] + panel_nz[1],
        panel_trimmed.width,
        panel_trimmed.height,
    ]

    sg_icons = sg_children[26]
    sg_icons_im = sg_icons.topil()
    w_i, h_i = sg_icons_im.size
    top_part = sg_icons_im.crop((0, 0, w_i, 250))
    tb = top_part.getbbox()
    lightning_im = top_part.crop(tb)
    lightning_im.save(out_tex_dir / "lightning_icon.png")
    lightning_rect = [sg_icons.left + tb[0], sg_icons.top + tb[1], lightning_im.width, lightning_im.height]

    bot_part = sg_icons_im.crop((0, h_i - 250, w_i, h_i))
    bb = bot_part.getbbox()
    move_btn_im = bot_part.crop(bb)
    move_btn_im.save(out_tex_dir / "move_button.png")
    move_btn_rect = [sg_icons.left + bb[0], sg_icons.top + (h_i - 250) + bb[1], move_btn_im.width, move_btn_im.height]

    arrow_layer = find_layer(sg_group, "route_arrow_dir")
    arrow_im = arrow_layer.topil()
    arrow_im.save(out_tex_dir / "route_arrow_dir.png")
    arrow_rect = [arrow_layer.left, arrow_layer.top, arrow_im.width, arrow_im.height]
    print(f"[5/9] info_board & icons in {time.time() - t:.1f}s", flush=True)

    # 6. line-grey (tiled <= 4096)
    t = time.time()
    lg_layer = find_layer(psd, "line-grey")
    line_grey_tiles = save_image_tiles(lg_layer.topil(), lg_layer.left, lg_layer.top, "line_grey", out_tex_dir, TILE_MAX)
    print(f"[6/9] line_grey ({len(line_grey_tiles)} tiles) in {time.time() - t:.1f}s", flush=True)

    # 7. 04 站名 (tiled <= 4096)
    t = time.time()
    nm_layer = find_layer(psd, "04 站名")
    station_name_tiles = save_image_tiles(nm_layer.topil(), nm_layer.left, nm_layer.top, "station_names", out_tex_dir, TILE_MAX)
    print(f"[7/9] station_names ({len(station_name_tiles)} tiles) in {time.time() - t:.1f}s", flush=True)

    # 8. 03 站点符号 (composite 425 station groups -> tiled <= 4096)
    t = time.time()
    st_layer = find_layer(psd, "03 站点符号")
    ng = find_layer(st_layer, "normal-stations")
    tg = find_layer(st_layer, "transfer-stations")
    sx0, sy0, sx1, sy1 = st_layer.bbox
    st_canvas = Image.new("RGBA", (sx1 - sx0, sy1 - sy0), (0, 0, 0, 0))
    for grp in (ng, tg):
        for s in grp:
            if not s.visible or s.width <= 0 or s.height <= 0:
                continue
            sim = s.composite()
            if sim is not None:
                st_canvas.alpha_composite(sim, (s.left - sx0, s.top - sy0))
    station_symbol_tiles = save_image_tiles(st_canvas, sx0, sy0, "station_symbols", out_tex_dir, TILE_MAX)
    print(f"[8/9] station_symbols ({len(station_symbol_tiles)} tiles) in {time.time() - t:.1f}s", flush=True)

    # 9. All 22 highlight lines via fast shape.topil() + PS Stroke & OuterGlow fx
    t = time.time()
    lh_group = find_layer(psd, "line-highlight")
    highlight_lines = {}
    for c in lh_group:
        if not c.is_group():
            continue
        key = LINE_KEY_MAP.get(c.name, c.name)
        children = [d for d in c.descendants() if not d.is_group() and d.width > 0 and d.height > 0]
        if not children:
            continue
        lx0 = min(d.left for d in children) - PAD
        ly0 = min(d.top for d in children) - PAD
        lx1 = max(d.right for d in children) + PAD
        ly1 = max(d.bottom for d in children) + PAD
        canvas = Image.new("RGBA", (lx1 - lx0, ly1 - ly0), (0, 0, 0, 0))
        for d in children:
            dim = d.topil()
            if dim is not None:
                canvas.alpha_composite(dim, (d.left - lx0, d.top - ly0))
        styled = apply_line_highlight_fx(canvas)
        tiles = save_image_tiles(styled, lx0, ly0, f"line_hi_{key}", out_tex_dir, TILE_MAX)
        highlight_lines[key] = tiles
        print(f"  [9/9] {c.name} -> {key}: {len(tiles)} tile(s)", flush=True)
    print(f"[9/9] All 22 highlight lines exported in {time.time() - t:.1f}s", flush=True)

    # Build station layout lookup for 74 Demo stations
    official = json.loads(official_json.read_text(encoding="utf-8"))
    slug_info = {s["slug"]: s for s in official.get("stations", [])}
    demo_net = json.loads(network_json.read_text(encoding="utf-8"))
    demo_names = set(demo_net["stations"].keys())

    stations_meta = {}
    for gname in ("normal-stations", "transfer-stations"):
        grp = find_layer(psd, gname)
        is_transfer = (gname == "transfer-stations")
        for s_layer in grp:
            slug = s_layer.name.replace("station-", "", 1)
            info = slug_info.get(slug, {})
            cn_name = info.get("name", slug)
            if cn_name not in demo_names:
                continue
            cx = round((s_layer.left + s_layer.right) * 0.5, 2)
            cy = round((s_layer.top + s_layer.bottom) * 0.5, 2)
            stations_meta[cn_name] = {
                "slug": slug,
                "en_name": info.get("secondaryName", ""),
                "center": [cx, cy],
                "bbox": [s_layer.left, s_layer.top, s_layer.right, s_layer.bottom],
                "is_transfer": is_transfer,
            }

    layout = {
        "version": 1,
        "psd_canvas": [psd.width, psd.height],
        "logic_viewport": [1280, 720],
        "psd_to_logic_scale": 1.0 / 3.0,
        "map_viewport_psd_rect": [24, 13, 2610, 2134],
        "map_viewport_psd_center": [1329.0, 1080.0],
        "connector_target_psd": [2701.0, 200.0],
        "ui_rects_psd": {
            "info_board": info_board_rect,
            "lightning_icon": lightning_rect,
            "move_button": move_btn_rect,
            "route_arrow": arrow_rect,
            "selected_badge_size": [badge_img.width, badge_img.height],
        },
        "layers": {
            "line_grey": line_grey_tiles,
            "station_symbols": station_symbol_tiles,
            "station_names": station_name_tiles,
            "highlight_lines": highlight_lines,
        },
        "interactive_stations": ["四平路", "抚顺路", "江浦路", "同济大学", "国权路", "江湾体育场", "复旦大学", "五角场"],
        "stations": stations_meta,
    }
    out_layout_path.write_text(json.dumps(layout, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Export complete! Stations matched: {len(stations_meta)}/{len(demo_names)}. Total time: {time.time() - t_start:.1f}s", flush=True)


if __name__ == "__main__":
    main()
