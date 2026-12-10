"""Export only visible runtime artwork from the two layered PSD references.

Requires psd-tools. Existing scene transforms are independent of this exporter.
"""
import argparse
from pathlib import Path

from psd_tools import PSDImage


STREET = {
    '背景': 'sky', '背景楼房': 'skyline', '地库背景': 'garage',
    '地库入口（交互进入': 'garage_entry', '汽车': 'car', '圖層 1': 'ground',
    '内侧': 'building_inside', '外立面': 'building_outside', '门': 'building_door',
    '栏杆1': 'fence_1', '栏杆2': 'fence_2', '栏杆3': 'fence_3',
    '红绿灯': 'traffic_light', '树1': 'tree_1', '树2': 'tree_2', '障碍物': 'obstacle',
    '地铁站': 'station', '前景路中隔': 'divider',
    '场景切换（后': 'link_back', '场景切换（前': 'link_front',
    '玩家': 'player',
}
CABIN = {
    '圖層 9': 'shell', '门': 'door', '窗帘等': 'curtains', '架子': 'shelf',
    '柜子': 'locker', '桌椅': 'desk', '电脑': 'computer', '窗户': 'window',
    '电子屏': 'screen', '床': 'bed', '前景': 'foreground',
}


def export(source, output, names):
    psd = PSDImage.open(source)
    available = {layer.name: layer for layer in psd.descendants() if layer.is_visible() and not layer.is_group()}
    missing = names.keys() - available.keys()
    if missing:
        raise ValueError(f'{source}: missing visible layers {sorted(missing)}')
    output.mkdir(parents=True, exist_ok=True)
    for name, file in names.items():
        layer = available[name]
        image = layer.topil()
        if image is None:
            raise ValueError(f'{source}: empty layer {name}')
        image.save(output / f'{file}.png', optimize=True)
        print(f'{file}: {layer.bbox}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('street', type=Path)
    parser.add_argument('cabin', type=Path)
    args = parser.parse_args()
    output = Path(__file__).resolve().parents[2] / 'Game/assets/textures/authored'
    export(args.street, output / 'street', STREET)
    export(args.cabin, output / 'cabin', CABIN)


if __name__ == '__main__':
    main()
