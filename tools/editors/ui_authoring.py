"""Serialize validated UI layouts as ordinary, independently editable Godot scenes."""
import json
import math
import re

IDENTIFIER = re.compile(r'[a-z][a-z0-9_]{0,47}\Z')
KINDS = {'panel': 'Panel', 'image': 'TextureRect', 'label': 'Label', 'button': 'Button'}
TRIGGERS = ['click', 'enter', 'leave', 'show', 'hide', 'down', 'up']
ACTIONS = ['none', 'open', 'close', 'switch', 'back']


def quoted(value):
    return json.dumps(value, ensure_ascii=False)


def validate(document, texture_exists):
    if not isinstance(document, dict) or document.get('version') != 1:
        raise ValueError('UI 定义版本无效')
    if not IDENTIFIER.fullmatch(str(document.get('id', ''))):
        raise ValueError('页面 ID 使用小写英文、数字和下划线')
    elements = document.get('elements')
    if not isinstance(elements, list) or len(elements) > 200:
        raise ValueError('页面组件最多 200 个')
    known = {}
    for item in elements:
        if not isinstance(item, dict):
            raise ValueError('组件格式无效')
        key = item.get('id')
        kind = item.get('kind')
        if kind not in KINDS or not isinstance(key, str) or not IDENTIFIER.fullmatch(key) or key in known:
            raise ValueError('组件类型、命名或重名错误')
        known[key] = item
        rect = item.get('rect')
        if not isinstance(rect, list) or len(rect) != 4 or any(
                type(value) not in (float, int) or not math.isfinite(value) or abs(value) > 8192 for value in rect
        ) or min(rect[2:]) <= 0:
            raise ValueError(f'{key} 的位置或尺寸无效')
        for field, limit in [('text', 300), ('texture', 260)]:
            if not isinstance(item.get(field, ''), str) or len(item.get(field, '')) > limit:
                raise ValueError(f'{key} 的文本或图片路径无效')
        if item.get('texture') and not texture_exists(item['texture']):
            raise ValueError(f'{key} 的 PNG 不存在或不在工程素材目录')
        z = item.get('z', 0)
        if type(z) is not int or not -256 <= z <= 256 or type(item.get('visible', True)) is not bool:
            raise ValueError(f'{key} 的层级或可见性无效')
    for key, item in known.items():
        parent = item.get('parent', '')
        if not isinstance(parent, str) or parent == key or parent and known.get(parent, {}).get('kind') != 'panel':
            raise ValueError(f'{key} 的父面板无效')
        if parent and known[parent].get('parent'):
            raise ValueError('桌面 UI 编辑支持一层面板嵌套')
        trigger, action, target = (item.get(field, default) for field, default in
                                   [('trigger', 'click'), ('action', 'none'), ('target', '')])
        if trigger not in TRIGGERS or action not in ACTIONS or not isinstance(target, str):
            raise ValueError(f'{key} 的交互参数无效')
        if action != 'none' and trigger in ('click', 'down', 'up') and item['kind'] != 'button':
            raise ValueError(f'{key} 的按钮事件需要按钮组件')
        if (target or action in ('open', 'switch')) and known.get(target, {}).get('kind') != 'panel':
            raise ValueError(f'{key} 的目标应为面板')
        if action in ('switch', 'back') and not parent:
            raise ValueError(f'{key} 的切换或返回控件需要放进源面板')
    return known


def serialize(document, known):
    textures = {path: f'tex_{i}' for i, path in enumerate(dict.fromkeys(
        item['texture'] for item in known.values() if item.get('texture')), 1)}
    lines = ['[gd_scene format=3]', '',
             '[ext_resource type="Script" path="res://scripts/ui/interaction_rule.gd" id="rule"]',
             '[ext_resource type="Script" path="res://scripts/ui/panel_router.gd" id="router"]']
    lines += [f'[ext_resource type="Texture2D" path={quoted(path)} id="{key}"]'
              for path, key in textures.items()]
    lines += ['', f'[node name="{document["id"]}" type="Control"]',
              'offset_right = 1280.0', 'offset_bottom = 720.0', 'mouse_filter = 2',
              '', '[node name="MetroPanelRouter" type="Node" parent="."]', 'script = ExtResource("router")']
    for item in sorted(known.values(), key=lambda element: (bool(element.get('parent')), element.get('z',0))):
        key, kind = item['id'], item['kind']
        parent = item.get('parent') or '.'
        x, y, w, h = item['rect']
        lines += ['', f'[node name="{key}" type="{KINDS[kind]}" parent="{parent}"]',
                  f'offset_left = {x}', f'offset_top = {y}', f'offset_right = {x+w}',
                  f'offset_bottom = {y+h}', f'z_index = {item.get("z", 0)}']
        if not item.get('visible', True):
            lines.append('visible = false')
        trigger = item.get('trigger', 'click')
        action = item.get('action', 'none')
        if kind != 'button' and (kind != 'panel' or action == 'none'):
            lines.append('mouse_filter = 1' if action != 'none' and trigger in ('enter', 'leave') else 'mouse_filter = 2')
        if kind in ('button', 'label'):
            lines.append(f'text = {quoted(item.get("text", ""))}')
        texture = textures.get(item.get('texture'))
        if texture and kind in ('button', 'image'):
            property_name = 'icon' if kind == 'button' else 'texture'
            lines.append(f'{property_name} = ExtResource("{texture}")')
            lines += ['expand_icon = true'] if kind == 'button' else ['expand_mode = 1', 'stretch_mode = 5']
        if action != 'none':
            node_path = key if parent == '.' else parent + '/' + key
            relative_root = '../..' if parent == '.' else '../../..'
            lines += ['', f'[node name="MetroInteraction" type="Node" parent="{node_path}" node_paths=PackedStringArray("component", "router", "source_panel", "target_panel")]',
                      'script = ExtResource("rule")', 'component = NodePath("..")',
                      f'router = NodePath("{relative_root}/MetroPanelRouter")',
                      f'trigger = {TRIGGERS.index(trigger)}', f'action = {ACTIONS.index(action)}']
            if parent != '.':
                lines.append('source_panel = NodePath("../..")')
            if item.get('target'):
                lines.append(f'target_panel = NodePath("{relative_root}/{item["target"]}")')
    return '\n'.join(lines) + '\n'
