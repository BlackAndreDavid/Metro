"""Export layered PSD assets and exact 3840x2160 layout coordinates from pasocol-fin.psd."""
import json
from pathlib import Path
import time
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


def collect_subtree_ids(psd, targets):
    keep = set()
    for t in targets:
        keep.add(id(t))
        if t.is_group():
            for d in t.descendants():
                keep.add(id(d))
        p = t.parent
        while p is not None and p != psd:
            keep.add(id(p))
            p = p.parent
    return keep


def main():
    t0 = time.time()
    repo_root = Path(__file__).resolve().parents[2]
    psd_path = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs\UIs\pasocol\pasocol-UI\pasocol-fin.psd")
    out_dir = repo_root / "Game/assets/textures/ui_pasocol"
    out_dir.mkdir(parents=True, exist_ok=True)
    layout_path = repo_root / "Game/content/pasocol_psd_layout.json"

    limits = ParseLimits(max_objects=50_000_000, max_nesting_depth=256)
    psd = PSDImage.open(psd_path, parse_limits=limits)
    print(f"Opened {psd_path.name} ({psd.width}x{psd.height}) in {time.time() - t0:.1f}s", flush=True)

    # 1. Desktop background (line + deco + grid + dark_angle + kodomo) with exact PSD backdrop
    t = time.time()
    uis_grp = find_layer(psd, "UIs")
    sf = find_layer(psd, "screen-frame")
    orig_uis_vis = uis_grp.visible
    orig_sf_vis = sf.visible
    uis_grp.visible = False
    sf.visible = False
    bg_img = psd.composite(viewport=(0, 0, psd.width, psd.height))
    uis_grp.visible = orig_uis_vis
    sf.visible = orig_sf_vis
    bg_img.save(out_dir / "desktop_bg.png")
    print(f"[1/6] desktop_bg.png in {time.time() - t:.1f}s", flush=True)

    # 2. Screen frame
    t = time.time()
    sf = find_layer(psd, "screen-frame")
    keep_sf = collect_subtree_ids(psd, [sf])
    sf_img = psd.composite(viewport=(0, 0, psd.width, psd.height), layer_filter=lambda l: id(l) in keep_sf)
    sf_img.save(out_dir / "screen_frame.png")
    print(f"[2/6] screen_frame.png in {time.time() - t:.1f}s", flush=True)

    # 3. 3 desktop icons (icos[0]=map, icos[1]=contact, icos[2]=todo) + emoji bar
    t = time.time()
    icos = find_layer(psd, "icos")
    ico_children = list(icos)
    ico_map_spec = [
        ("ico_map", ico_children[0]),
        ("ico_contact", ico_children[1]),
        ("ico_todo", ico_children[2]),
    ]
    ico_rects = {}
    for key, layer in ico_map_spec:
        keep_i = collect_subtree_ids(psd, [layer])
        im = psd.composite(viewport=layer.bbox, layer_filter=lambda l, k=keep_i: id(l) in k)
        im.save(out_dir / f"{key}.png")
        ico_rects[key] = [layer.left, layer.top, layer.width, layer.height]

    emoji_grp = find_layer(psd, "emoji")
    emoji_rect_layer = list(emoji_grp)[0]
    keep_em = collect_subtree_ids(psd, [emoji_rect_layer])
    em_im = psd.composite(viewport=emoji_rect_layer.bbox, layer_filter=lambda l: id(l) in keep_em)
    em_im.save(out_dir / "emoji_bar.png")
    print(f"[3/6] icons + emoji_bar in {time.time() - t:.1f}s", flush=True)

    # 4. Todo panel background + checkboxes
    t = time.time()
    todo_grp = find_layer(psd, "todo")
    todo_children = list(todo_grp)
    keep_todo = collect_subtree_ids(psd, [todo_children[0], todo_children[1]])
    todo_bbox = todo_grp.bbox
    todo_im = psd.composite(viewport=todo_bbox, layer_filter=lambda l: id(l) in keep_todo)
    todo_im.save(out_dir / "todo_panel.png")

    cb_layer = todo_children[7]
    cb_im = cb_layer.topil()
    top_cb = cb_im.crop((0, 0, cb_im.width, 50))
    top_nz = top_cb.getbbox()
    checked_im = top_cb.crop(top_nz)
    checked_im.save(out_dir / "checkbox_checked.png")

    bot_cb = cb_im.crop((0, cb_im.height - 50, cb_im.width, cb_im.height))
    bot_nz = bot_cb.getbbox()
    unchecked_im = bot_cb.crop(bot_nz)
    unchecked_im.save(out_dir / "checkbox_unchecked.png")
    print(f"[4/6] todo_panel + checkboxes in {time.time() - t:.1f}s", flush=True)

    # 5. Map mini-widget frame & header
    t = time.time()
    map_grp = find_layer(psd, "map")
    map_children = list(map_grp)
    # map[0] is the stroked outer box (include 8px pad for stroke)
    pad = 8
    mb = (map_children[0].left - pad, map_children[0].top - pad, map_children[0].right + pad, map_children[0].bottom + pad)
    keep_mb = collect_subtree_ids(psd, [map_children[0]])
    mb_im = psd.composite(viewport=mb, layer_filter=lambda l: id(l) in keep_mb)
    mb_nz = mb_im.getbbox()
    mb_trimmed = mb_im.crop(mb_nz)
    mb_trimmed.save(out_dir / "map_frame.png")
    map_frame_rect = [mb[0] + mb_nz[0], mb[1] + mb_nz[1], mb_trimmed.width, mb_trimmed.height]

    mh = map_children[2]
    keep_mh = collect_subtree_ids(psd, [mh])
    mh_im = psd.composite(viewport=mh.bbox, layer_filter=lambda l: id(l) in keep_mh)
    mh_im.save(out_dir / "map_header.png")
    print(f"[5/6] map_frame + map_header in {time.time() - t:.1f}s", flush=True)

    # 6. Contact panel + 3 row templates + unread dot
    t = time.time()
    contact_grp = find_layer(psd, "contact")
    c_children = list(contact_grp)
    contact_bg_targets = [c_children[0], c_children[1], c_children[2], c_children[3]]
    c_bbox = (2496, 180, 3264, 1980)
    keep_c = collect_subtree_ids(psd, contact_bg_targets)
    c_im = psd.composite(viewport=c_bbox, layer_filter=lambda l: id(l) in keep_c)
    c_im.save(out_dir / "contact_panel.png")

    row_rects = []
    for idx, cb_idx in enumerate((4, 5, 6)):
        blk = c_children[cb_idx]
        blk_children = list(blk)
        keep_blk = collect_subtree_ids(psd, [blk_children[0], blk_children[1]])
        blk_im = psd.composite(viewport=blk.bbox, layer_filter=lambda l: id(l) in keep_blk)
        blk_im.save(out_dir / f"contact_row_{idx}.png")
        row_rects.append([blk.left, blk.top, blk.width, blk.height])

    dot_layer = c_children[9]
    dot_im = dot_layer.topil()
    top_dot = dot_im.crop((0, 0, dot_im.width, 40))
    dot_nz = top_dot.getbbox()
    dot_trimmed = top_dot.crop(dot_nz)
    dot_trimmed.save(out_dir / "unread_dot.png")
    print(f"[6/6] contact_panel + rows + unread_dot in {time.time() - t:.1f}s", flush=True)

    layout = {
        "version": 1,
        "psd_canvas": [psd.width, psd.height],
        "rects": {
            "ico_todo": ico_rects["ico_todo"],
            "ico_contact": ico_rects["ico_contact"],
            "ico_map": ico_rects["ico_map"],
            "emoji_bar": [emoji_rect_layer.left, emoji_rect_layer.top, emoji_rect_layer.width, emoji_rect_layer.height],
            "todo_panel": [todo_bbox[0], todo_bbox[1], todo_bbox[2] - todo_bbox[0], todo_bbox[3] - todo_bbox[1]],
            "checkbox_checked_size": [checked_im.width, checked_im.height],
            "map_inner": [map_children[0].left, map_children[0].top, map_children[0].width, map_children[0].height],
            "map_frame": map_frame_rect,
            "map_header": [mh.left, mh.top, mh.width, mh.height],
            "contact_panel": [c_bbox[0], c_bbox[1], c_bbox[2] - c_bbox[0], c_bbox[3] - c_bbox[1]],
            "contact_rows": row_rects,
            "unread_dot_size": [dot_trimmed.width, dot_trimmed.height],
        },
        "typography": {
            "panel_title": {"font": "Bold", "size": 48, "tracking": 100, "color": "ced4d5"},
            "item_title": {"font": "Medium", "size": 36, "tracking": 100, "color": "342743"},
            "app_label": {"font": "Regular", "size": 24, "tracking": 50, "color": "ffffff"},
            "unread_label": {"font": "Medium", "size": 24, "tracking": 100, "color": "ced4d5"},
            "item_sub": {"font": "Regular", "size": 18, "tracking": 50, "color": "342743"},
        },
    }
    layout_path.write_text(json.dumps(layout, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Pasocol PSD export complete in {time.time() - t0:.1f}s!", flush=True)


if __name__ == "__main__":
    main()
