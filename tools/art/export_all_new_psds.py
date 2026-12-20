"""Export all 10 new 12/19-12/20 PSDs into Metro-1220/Game/assets/textures/ui_* (skipping single-carriage backgrounds)."""
import json
import time
from pathlib import Path
from PIL import Image
from psd_tools import PSDImage
from psd_tools.psd.parse_limits import ParseLimits


LIMITS = ParseLimits(max_objects=50_000_000, max_nesting_depth=256)
BASE = Path(r"E:\ShortCuts\Workshop\2026Fall\Game-Subway\Subway-AICs")


def find_layer(layers, name):
    for l in layers:
        if l.name == name:
            return l
        if l.is_group():
            r = find_layer(l, name)
            if r is not None:
                return r
    return None


def find_child(group, name):
    for c in group:
        if c.name == name:
            return c
    return None


def collect_ids(psd, targets):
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


def export_box(psd, targets, out_path, pad=16, canvas_clip=True):
    x0 = min(t.left for t in targets) - pad
    y0 = min(t.top for t in targets) - pad
    x1 = max(t.right for t in targets) + pad
    y1 = max(t.bottom for t in targets) + pad
    if canvas_clip:
        x0, y0 = max(0, x0), max(0, y0)
        x1, y1 = min(psd.width, x1), min(psd.height, y1)
    vp = (x0, y0, x1, y1)
    keep = collect_ids(psd, targets)
    im = psd.composite(viewport=vp, force=True, layer_filter=lambda l, k=keep: id(l) in k)
    im.save(out_path)
    return [x0, y0, x1 - x0, y1 - y0]


def save_raw(layer, out_path, canvas_size=None):
    im = layer.topil().convert("RGBA")
    if canvas_size and (im.size != canvas_size or layer.left != 0 or layer.top != 0):
        c = Image.new("RGBA", canvas_size, (0, 0, 0, 0))
        c.paste(im, (layer.left, layer.top))
        im = c
    im.save(out_path)


def export_start(repo):
    out = repo / "Game/assets/textures/ui_start"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\basic\start\start.psd", parse_limits=LIMITS)
    # Background + title logo decorations (everything except buttons & moji)
    targets = [c for c in psd if c.name not in ("buttons", "moji")]
    export_box(psd, targets, out / "start_bg.png", pad=0)
    btns = find_layer(psd, "buttons")
    valid_btns = [c for c in btns if c.width > 0 and c.height > 0]
    b0 = valid_btns[0]
    rect = export_box(psd, [b0], out / "menu_btn.png", pad=12)
    b_rects = [[c.left - 12, c.top - 12, c.width + 24, c.height + 24] for c in valid_btns]
    (repo / "Game/content/start_psd_layout.json").write_text(
        json.dumps({"buttons": b_rects, "btn_size": [rect[2], rect[3]]}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [1/10] ui_start", flush=True)


def export_load(repo):
    out = repo / "Game/assets/textures/ui_load"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\basic\load.psd", parse_limits=LIMITS)
    # Modal card only (overlay over start_bg)
    card = find_layer(psd, "background")
    card_rect = export_box(psd, [card], out / "panel_bg.png", pad=24)
    moji = find_layer(psd, "moji")
    g6 = find_child(moji, "组 6")
    title_rect = export_box(psd, [find_child(g6, "namebox")], out / "title_badge.png", pad=12)
    ret_g = find_child(moji, "return")
    ret_rect = export_box(psd, [ret_g], out / "close_btn.png", pad=8)
    inner_m = find_child(moji, "moji")
    g1 = find_child(inner_m, "组 1")
    g5 = find_child(inner_m, "组 5")
    export_box(psd, [find_child(g1, "<路径> 拷贝 5")], out / "small_btn.png", pad=8)
    export_box(psd, [find_child(g5, "<路径>")], out / "wide_btn.png", pad=8)
    (repo / "Game/content/load_psd_layout.json").write_text(
        json.dumps({
            "panel_bg": card_rect, "title_badge": title_rect, "close_btn": ret_rect,
            "slots_y": [663, 832, 1003],
            "back_btn": [1547, 1392, 746, 139],
            "action_btn_right_x": 2549, "action_btn_left_x": 2268,
            "action_btn_size": [253, 139],
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [2/10] ui_load", flush=True)


def export_settings(repo):
    out = repo / "Game/assets/textures/ui_settings"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\basic\settings.psd", parse_limits=LIMITS)
    # Modal content only (NO start backdrop!)
    card = find_layer(psd, "background")
    card_rect = export_box(psd, [card], out / "panel_bg.png", pad=24)
    moji = find_layer(psd, "moji")
    g6 = find_child(moji, "组 6")
    title_rect = export_box(psd, [find_child(g6, "namebox")], out / "title_badge.png", pad=12)
    ret_g = find_child(moji, "return")
    ret_rect = export_box(psd, [ret_g], out / "close_btn.png", pad=8)
    inner_m = find_child(moji, "moji")
    g5 = find_child(inner_m, "组 5")
    export_box(psd, [find_child(g5, "<路径>")], out / "wide_btn.png", pad=8)
    export_box(psd, [find_child(g5, "<路径> 拷贝")], out / "return_btn.png", pad=8)
    warn_nb = [c for c in psd if c.name == "namebox"][0]
    warn_rect = export_box(psd, [warn_nb], out / "warn_badge.png", pad=6)
    (repo / "Game/content/settings_psd_layout.json").write_text(
        json.dumps({
            "panel_bg": card_rect, "title_badge": title_rect, "close_btn": ret_rect,
            "warn_badge": warn_rect,
            "slider_rect": [1081, 733, 1592, 51],
            "return_btn": [1142, 1309, 746, 139],
            "close_footer_btn": [1912, 1308, 746, 139],
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [3/10] ui_settings", flush=True)


def export_gameover(repo):
    out = repo / "Game/assets/textures/ui_gameover"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\gameover.psd", parse_limits=LIMITS)
    tb = find_layer(psd, "textbox-03")
    nb = find_layer(psd, "namebox 拷贝")
    tb_rect = export_box(psd, [tb], out / "card_bg.png", pad=16)
    nb_rect = export_box(psd, [nb], out / "title_badge.png", pad=12)
    (repo / "Game/content/gameover_psd_layout.json").write_text(
        json.dumps({"card_bg": tb_rect, "title_badge": nb_rect}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [4/10] ui_gameover", flush=True)


def export_locker(repo):
    out = repo / "Game/assets/textures/ui_locker"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\carriage-facilities\carriage-locker\carriage-locker.psd", parse_limits=LIMITS)
    # ONLY locker group above carriage background!
    lgrp = find_layer(psd, "locker")
    lw = find_child(lgrp, "locker-window")
    lw_bg = find_child(lw, "locker")
    lw_rect = export_box(psd, [lw_bg], out / "locker_window_bg.png", pad=24)
    ln = find_child(lw, "locker-name")
    ln_bg = [c for c in ln if c.kind != "type"][0]
    ln_rect = export_box(psd, [ln_bg], out / "locker_name_badge.png", pad=12)
    sort_g = find_child(lw, "一键整理")
    sort_bg = [c for c in sort_g if c.kind != "type"][0]
    sort_rect = export_box(psd, [sort_bg], out / "sort_btn.png", pad=8)
    # Reuse 180x180 grid cell from locker/locker
    cells_g = find_child(lw, "locker")
    if cells_g is None or not cells_g.is_group():
        cells_g = [c for c in lw if c.name == "locker" and c.is_group()][0]
    list(cells_g)[0].topil().convert("RGBA").save(out / "grid_cell.png")
    (repo / "Game/content/locker_psd_layout.json").write_text(
        json.dumps({
            "window_bg": lw_rect, "name_badge": ln_rect, "sort_btn": sort_rect,
            "grid_origin": [264, 540], "cols": 12, "rows": 7, "cell_size": 180,
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [5/10] ui_locker", flush=True)


def export_bag(repo):
    out = repo / "Game/assets/textures/ui_bag"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\carriage-facilities\carriage-bag\carriage-bag.psd", parse_limits=LIMITS)
    # ONLY bag group above carriage background!
    bgrp = find_layer(psd, "bag")
    bg_shape = find_child(bgrp, "bag")
    bg_rect = export_box(psd, [bg_shape], out / "bag_window_bg.png", pad=24)
    badge = find_child(bgrp, "图层 5 拷贝")
    badge_rect = export_box(psd, [badge], out / "bag_name_badge.png", pad=12)
    locked_g = find_child(bgrp, "bag-未解锁")
    unlocked_g = [c for c in bgrp if c.name == "bag" and c.is_group()][0]
    list(unlocked_g)[0].topil().convert("RGBA").save(out / "cell_unlocked.png")
    list(locked_g)[0].topil().convert("RGBA").save(out / "cell_locked.png")
    (repo / "Game/content/bag_psd_layout.json").write_text(
        json.dumps({
            "window_bg": bg_rect, "name_badge": badge_rect,
            "grid_origin": [2196, 540], "display_cols": 6, "display_rows": 4, "cell_size": 180,
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [6/10] ui_bag", flush=True)


def export_charging(repo):
    out = repo / "Game/assets/textures/ui_charging"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\carriage-facilities\carriage-charging\carriage-charging.psd", parse_limits=LIMITS)
    # ONLY modal card + buttons (NO carriage background!)
    card = [c for c in psd if c.name == "background" and c.kind == "shape"][0]
    card_rect = export_box(psd, [card], out / "panel_bg.png", pad=24)
    moji = find_layer(psd, "moji")
    title_nb = find_child(moji, "namebox")
    title_rect = export_box(psd, [title_nb], out / "title_badge.png", pad=12)
    ret_g = find_child(moji, "return")
    ret_rect = export_box(psd, [ret_g], out / "close_btn.png", pad=8)
    btns = [c for c in moji if c.name == "<路径>" and c.height > 20]
    btn_rect = export_box(psd, [btns[0]], out / "action_btn.png", pad=8)
    warn_nb = [c for c in moji if c.name == "namebox" and c != title_nb][0]
    warn_rect = export_box(psd, [warn_nb], out / "warn_badge.png", pad=6)
    (repo / "Game/content/charging_psd_layout.json").write_text(
        json.dumps({
            "panel_bg": card_rect, "title_badge": title_rect, "close_btn": ret_rect,
            "action_btns": [[b.left - 8, b.top - 8, b.width + 16, b.height + 16] for b in btns],
            "warn_badge": warn_rect,
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [7/10] ui_charging", flush=True)


def export_rest(repo):
    out = repo / "Game/assets/textures/ui_rest"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\carriage-facilities\carriage-rest_save\carriage-rest_save.psd", parse_limits=LIMITS)
    # Keep dark overlay mask 图层 0 (user explicitly requested!) + modal card, NO carriage background!
    card = [c for c in psd if c.name == "background" and c.kind == "shape"][0]
    card_rect = export_box(psd, [card], out / "panel_bg.png", pad=24)
    moji = find_layer(psd, "moji")
    nbs = [c for c in moji if c.name == "namebox"]
    title_nb = min(nbs, key=lambda c: c.top)
    warn_nb = max(nbs, key=lambda c: c.top)
    title_rect = export_box(psd, [title_nb], out / "title_badge.png", pad=12)
    warn_rect = export_box(psd, [warn_nb], out / "warn_badge.png", pad=6)
    ret_g = find_child(moji, "return")
    ret_rect = export_box(psd, [ret_g], out / "close_btn.png", pad=8)
    sleep_bg = find_child(moji, "<路径>")
    sleep_rect = export_box(psd, [sleep_bg], out / "sleep_btn.png", pad=8)
    (repo / "Game/content/rest_psd_layout.json").write_text(
        json.dumps({
            "panel_bg": card_rect, "title_badge": title_rect, "warn_badge": warn_rect,
            "close_btn": ret_rect, "sleep_btn": sleep_rect,
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [8/10] ui_rest", flush=True)


def export_prepare(repo):
    out = repo / "Game/assets/textures/ui_prepare"
    out.mkdir(parents=True, exist_ok=True)
    psd = PSDImage.open(BASE / r"UIs\prepare-re\prepare-re.psd", parse_limits=LIMITS)
    # Full static backdrop: background + windows + door + current-location louver (without static text) + start decor (without text)
    bg_grp = find_layer(psd, "background")
    win_grp = find_layer(psd, "windows")
    door = find_layer(psd, "door")
    cur_loc = find_layer(psd, "current-location")
    louver = find_child(cur_loc, "metal_vent_louver_strip")
    export_box(psd, [bg_grp, win_grp, door, louver], out / "prepare_bg.png", pad=0)

    # Dark angle layers
    da_grp = find_layer(psd, "dark_angle")
    da_c = list(da_grp)
    save_raw(da_c[0], out / "dark_angle_0.png", (psd.width, psd.height))
    save_raw(da_c[1], out / "dark_angle_1.png", (psd.width, psd.height))
    da_ops = [round(da_c[0].opacity / 255.0, 4), round(da_c[1].opacity / 255.0, 4)]

    # Start button group (exclude static type)
    start_g = find_layer(psd, "start")
    start_targets = [c for c in start_g if c.kind != "type"]
    start_rect = export_box(psd, start_targets, out / "start_bar.png", pad=0)

    # Suit toggle buttons (defence group without static text)
    def_g = find_layer(psd, "defence")
    s0 = find_child(def_g, "namebox-02")
    s1 = find_child(def_g, "namebox-02 拷贝")
    s0_rect = export_box(psd, [s0], out / "suit_btn_normal.png", pad=8)
    s1_rect = export_box(psd, [s1], out / "suit_btn_heavy.png", pad=8)

    # Section title badges
    bag_g = find_child(psd, "bag")
    bag_badge = [c for c in bag_g if c.kind != "type"][0]
    wep_g = find_child(psd, "weapons")
    wep_badge = [c for c in wep_g if c.kind != "type"][0]
    loc_badge = find_child(psd, "图层 5")
    export_box(psd, [bag_badge], out / "badge_bag.png", pad=8)
    export_box(psd, [wep_badge], out / "badge_weapons.png", pad=8)
    export_box(psd, [loc_badge], out / "badge_locker.png", pad=8)

    # Drag hint badge ("可自由拖动查看完整范围")
    lh_g = find_child(find_child(psd, "locker"), "一键整理")
    h1 = find_child(lh_g, "图层 5 拷贝 3")
    h2 = find_child(lh_g, "图层 5 拷贝 4")
    hint_rect = export_box(psd, [h1, h2], out / "drag_hint_badge.png", pad=8)

    # Cells (reuse unlocked/locked 180x180)
    blocks = find_layer(psd, "blocks")
    list(find_child(blocks, "bag"))[0].topil().convert("RGBA").save(out / "cell_unlocked.png")
    list(find_child(blocks, "bag-未解锁"))[0].topil().convert("RGBA").save(out / "cell_locked.png")

    (repo / "Game/content/prepare_psd_layout.json").write_text(
        json.dumps({
            "dark_angle_opacities": da_ops,
            "locker_viewport": [264, 540, 1080, 1260],
            "locker_view_cols": 6, "locker_view_rows": 7, "cell_size": 180,
            "bag_origin": [2476, 540], "bag_cols": 6, "bag_rows": 4,
            "weapons_origin": [2476, 1531], "weapons_cols": 6, "weapons_rows": 1,
            "start_bar": start_rect,
            "start_hit": [1639, 1904, 580, 119],
            "suit_normal": s0_rect, "suit_heavy": s1_rect,
            "drag_hint_badge": hint_rect,
            "location_text_rect": [1542, 248, 743, 78],
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [9/10] ui_prepare", flush=True)


def export_hud(repo):
    out = repo / "Game/assets/textures/ui_hud"
    out.mkdir(parents=True, exist_ok=True)
    # Part 1: real_scene_hud_fin.psd (skip background(do not use directly)!)
    psd = PSDImage.open(BASE / r"UIs\real_scene\real_scene_hud_fin.psd", parse_limits=LIMITS)
    deco = find_layer(psd, "hud-decoration")
    deco_rect = export_box(psd, [deco], out / "hud_decoration.png", pad=8)

    map_g = find_layer(psd, "map")
    map_bg = find_child(map_g, "map-background")
    map_rect = export_box(psd, [map_bg], out / "minimap_bg.png", pad=8)

    lt_g = find_layer(psd, "left-time")
    lt_targets = [c for c in lt_g if c.kind != "type"]
    lt_rect = export_box(psd, lt_targets, out / "timer_bg.png", pad=8)

    pw_g = find_layer(psd, "power")
    pw_frame = find_child(pw_g, "图层 20")
    pw_rect = export_box(psd, [pw_frame], out / "power_frame.png", pad=8)

    bag_g = find_layer(psd, "bag")
    bag_shape = find_child(bag_g, "bag")
    bag_rect = export_box(psd, [bag_shape], out / "hud_bag_bg.png", pad=8)
    bag_badge = find_child(bag_g, "图层 5 拷贝")
    bag_b_rect = export_box(psd, [bag_badge], out / "hud_bag_badge.png", pad=6)
    key_b = find_child(bag_g, "图层 5 拷贝 3")
    key_b_rect = export_box(psd, [key_b], out / "key_badge.png", pad=6)
    bag_cells = find_child(bag_g, "bag-locker")
    list(bag_cells)[0].topil().convert("RGBA").save(out / "hud_bag_cell.png")

    pause_g = find_layer(psd, "pause")
    p_shapes = [c for c in pause_g if c.kind == "shape"]
    pause_rect = export_box(psd, p_shapes, out / "pause_icon.png", pad=6)

    # Part 2: real_scene_confirm.psd (ONLY confirm group, skip background & duplicate hud!)
    cpsd = PSDImage.open(BASE / r"UIs\exploration\real_scene_confirm.psd", parse_limits=LIMITS)
    conf_g = find_layer(cpsd, "confirm")
    c_bg = find_child(conf_g, "background")
    c_bg_rect = export_box(cpsd, [c_bg], out / "confirm_bg.png", pad=24)
    c_moji = find_child(conf_g, "moji")
    c_title_nb = find_child(find_child(c_moji, "组 1"), "namebox 拷贝")
    c_title_rect = export_box(cpsd, [c_title_nb], out / "confirm_title_badge.png", pad=12)
    c_btn_keep = find_child(c_moji, "<路径>")
    c_btn_ok = find_child(c_moji, "<路径> 拷贝")
    c_keep_rect = export_box(cpsd, [c_btn_keep], out / "confirm_btn.png", pad=8)
    c_ok_rect = export_box(cpsd, [c_btn_ok], out / "confirm_btn_ok.png", pad=8)

    (repo / "Game/content/hud_psd_layout.json").write_text(
        json.dumps({
            "hud_decoration": deco_rect,
            "minimap_bg": map_rect,
            "timer_bg": lt_rect,
            "timer_text_rect": [243, 145, 419, 68],
            "power_frame": pw_rect,
            "power_fill_rect": [187, 255, 471, 54],
            "hud_bag_bg": bag_rect,
            "hud_bag_badge": bag_b_rect,
            "hud_bag_key_badge": key_b_rect,
            "hud_bag_grid_origin": [182, 1593],
            "hud_bag_cell_size": 131,
            "pause_icon": pause_rect,
            "pause_key_badge": [3654, 181, 93, 49],
            "confirm_bg": c_bg_rect,
            "confirm_title_badge": c_title_rect,
            "confirm_btn_ok": c_ok_rect,
            "confirm_btn_cancel": c_keep_rect,
        }, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print("  [10/10] ui_hud + confirm", flush=True)


def main():
    t0 = time.time()
    repo = Path(__file__).resolve().parents[2]
    export_start(repo)
    export_load(repo)
    export_settings(repo)
    export_gameover(repo)
    export_locker(repo)
    export_bag(repo)
    export_charging(repo)
    export_rest(repo)
    export_prepare(repo)
    export_hud(repo)
    print(f"All 10 new PSD exports completed in {time.time() - t0:.1f}s!", flush=True)


if __name__ == "__main__":
    main()
