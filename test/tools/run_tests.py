#!/usr/bin/env python3
"""Run Godot tests from any directory; retain each run's logs and artifacts."""
import argparse
import datetime
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import uuid


def main():
    root = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=os.environ.get('GODOT_EXE', 'godot'))
    args = parser.parse_args()
    executable = shutil.which(args.godot)
    if not executable:
        parser.error('Godot not found; pass --godot /path/to/Godot-4.7.2')
    run_id = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%SZ') + '-' + uuid.uuid4().hex[:8]
    output = root / 'results' / run_id
    output.mkdir(parents=True)
    env = os.environ.copy()
    env.update(METRO_GODOT=executable, METRO_TEST_ROOT=str(root), METRO_TEST_RESULTS=str(output),
               UV_OFFLINE='1', UV_PYTHON_DOWNLOADS='never', GODOT_AI_DISABLE_TELEMETRY='true')
    # Isolate settings, saves and caches from normal gameplay and local editors.
    for name, directory in [('XDG_CONFIG_HOME', 'config'), ('XDG_DATA_HOME', 'data'), ('XDG_CACHE_HOME', 'cache')]:
        path = output / directory
        path.mkdir()
        env[name] = str(path)
    base = [executable, '--headless', '--path', str(root.parent / 'Game')]
    results = []

    def run(name, arguments, expected=(), command_override=None):
        command = command_override or (base + arguments)
        log_path = output / (name + '.log')
        try:
            with log_path.open('w', encoding='utf-8') as log_file:
                process = subprocess.run(command, env=env, stdout=log_file, stderr=subprocess.STDOUT,
                                         text=True, timeout=120)
            code = process.returncode
        except subprocess.TimeoutExpired:
            with log_path.open('a', encoding='utf-8') as log_file:
                log_file.write('\nTest timed out after 120 seconds\n')
            code = 124
        log = log_path.read_text(encoding='utf-8', errors='replace')
        passed = code == 0 and all(marker in log for marker in expected) and 'SCRIPT ERROR:' not in log and 'ERROR:' not in log
        results.append(dict(name=name, exit_code=code, passed=passed, log=name + '.log'))
        print(f'{name}: {"PASS" if passed else "FAIL"}', flush=True)
        if not passed:
            print(log)
        return passed

    if run('import', ['--editor', '--import']):
        # These editor scripts can fail to parse even when the playable scenes load.
        run('street_edit_dock', ['--check-only', '--script', 'res://addons/metro_content_editor/street_edit_dock.gd'])
        run('street_editor_bridge', ['--script', 'res://scripts/exploration/street_editor_bridge.gd', '--', '四平路'],
            ['METRO_STREET_JSON ', 'street_siping_road.tscn', '"nodes"'])
        graph_request = output / 'list-streets.json'
        graph_request.write_text('{"action":"list"}', encoding='utf-8')
        run('street_graph_editor', ['--script', 'res://scripts/exploration/street_graph_editor.gd', '--',
                                    str(graph_request), str(output)], ['METRO_STREET_JSON ', '"connections"', 'street_3.tscn'])
        run('menu_flow', ['--script', str(root / 'cases/test_menu_flow.gd')],
            ['STATE_TESTS: 32 checks, 0 failures', 'MENU_FLOW: 18 checks, failed=false'])
        run('cabin_smoke', ['--script', str(root / 'cases/test_cabin_smoke.gd'), '--',
                            '--save-file=' + str(output / 'smoke_save.json')],
            ['ONBOARDING_SMOKE: rules and cabin UI initialized'])
        run('cabin_player', ['--script', str(root / 'cases/test_cabin_player.gd'), '--',
                             '--save-file=' + str(output / 'cabin-player-save.json')],
            ['CABIN_PLAYER: 22 checks, 0 failures'])
        run('story_dialogue', ['--script', str(root / 'cases/test_story_dialogue.gd'), '--',
                               '--save-file=' + str(output / 'story-dialogue.json')],
            ['DIALOGUE: 34 checks, 0 failures'])
        run('story_lesson', ['--script', str(root / 'cases/test_story_lesson.gd'), '--',
                             '--save-file=' + str(output / 'story-lesson.json')],
            ['STORY_LESSON: 34 checks, 0 failures'])
        run('cabin_transfer', ['--script', str(root / 'cases/test_cabin_transfer.gd')],
            ['CABIN_TRANSFER: 15 checks, 0 failures'])
        run('home_flow', ['--script', str(root / 'cases/test_home_flow.gd'), '--',
                          '--save-file=' + str(output / 'home_flow_save.json')],
            ['HOME_FLOW: 32 checks, 0 failures'])
        run('build_flow', ['--script', str(root / 'cases/test_build_flow.gd'), '--',
                           '--save-file=' + str(output / 'build_flow_save.json')],
            ['BUILD_FLOW_OK'])
        run('fixture_flow', ['--script', str(root / 'cases/test_fixture_flow.gd'), '--',
                             '--save-file=' + str(output / 'fixture_flow_save.json')],
            ['FIXTURE_FLOW_OK'])
        run('construction_flow', ['--script', str(root / 'cases/test_construction_flow.gd'), '--',
                                  '--save-file=' + str(output / 'construction_flow_save.json')],
            ['CONSTRUCTION_FLOW_OK'])
    # Item ownership, orientation and independent map transitions.
    if results[0]['passed']:
        run('item_map_flow', ['--script', str(root / 'cases/test_item_map_flow.gd'), '--',
                              '--save-file=' + str(output / 'item_map_flow_save.json')],
            ['ITEM_MAP_FLOW_OK'])
    if results[0]['passed']:
        run('settings_input', ['--script', str(root / 'cases/test_settings_input.gd'), '--',
                               '--save-file=' + str(output / 'settings_input_save.json')],
            ['SETTINGS_INPUT_OK'])
    if results[0]['passed']:
        run('commerce_flow', ['--script', str(root / 'cases/test_commerce_flow.gd'), '--',
                              '--save-file=' + str(output / 'commerce_flow_save.json')],
            ['COMMERCE_FLOW_OK'])
    if results[0]['passed']:
        run('customer_orders', ['--script', str(root / 'cases/test_customer_orders.gd')], ['CUSTOMER_ORDERS_OK'])
    if results[0]['passed']:
        run('exploration_systems', ['--script', str(root / 'cases/test_exploration_systems.gd'), '--', '--save-file='+str(output/'exploration_systems.json')], ['EXPLORATION_SYSTEMS_OK'])
    if results[0]['passed']:
        run('exploration_hud', ['--script', str(root / 'cases/test_exploration_hud.gd'), '--', '--save-file='+str(output/'hud-home.json')], ['EXPLORATION_HUD_OK'])
    if results[0]['passed']:
        run('renovation_workflow', ['--script', str(root / 'cases/test_renovation_workflow.gd'), '--', '--save-file='+str(output/'renovation-home.json')], ['RENOVATION_WORKFLOW_OK'])
        run('renovation_dock', ['--script', str(root / 'cases/test_renovation_dock.gd'), '--', '--save-file='+str(output/'renovation-dock.json')], ['RENOVATION_DOCK_OK'])
        run('furniture_system', ['--script', str(root / 'cases/test_furniture_system.gd'), '--', '--save-file='+str(output/'furniture-home.json')], ['FURNITURE_SYSTEM_OK'])
        run('equipment_storage', ['--script', str(root / 'cases/test_equipment_storage.gd'), '--', '--save-file='+str(output/'equipment-storage.json')], ['EQUIPMENT_STORAGE_OK'])
        run('preparation', ['--script', str(root / 'cases/test_preparation.gd'), '--', '--save-file='+str(output/'preparation-home.json')], ['PREPARATION_OK'])
        run('save_management', ['--script', str(root / 'cases/test_save_management.gd')], ['SAVE_MANAGEMENT_OK'])
        run('geometry_contract', ['--script', str(root / 'cases/test_geometry_contract.gd')], ['GEOMETRY_CONTRACT_OK'])
        run('network_runtime', ['--script', str(root / 'cases/test_network_runtime.gd')], ['NETWORK_RUNTIME_OK'])
        run('authored_streets', ['--script', str(root / 'cases/test_authored_streets.gd'), '--',
                                 '--save-file=' + str(output / 'authored-streets-save.json')], ['AUTHORED_STREETS: 47 checks, 0 failures'])
    run('temp_art', [], ['OK'], command_override=[sys.executable, '-m', 'unittest', 'discover', '-s', str(root/'cases'), '-p', 'test_temp_art.py'])
    run('art_tools', [], ['OK'], command_override=[sys.executable, '-m', 'unittest', 'discover',
        '-s', str(root / 'cases'), '-p', 'test_art_tools.py'])
    run('content_editors', [], ['OK'], command_override=[sys.executable, '-m', 'unittest', 'discover',
        '-s', str(root / 'cases'), '-p', 'test_content_editors.py'])
    if results[0]['passed']:
        run('godot_editor_bridge', [], ['GODOT_EDITOR_BRIDGE_OK'], command_override=[sys.executable, str(root/'tools/check_godot_editor_bridge.py')])
    if results[0]['passed']:
        run('native_tester', [], ['TESTER_OK'], command_override=[sys.executable, str(root/'tools/check_tester.py')])
    passed = len(results) == 34 and all(item['passed'] for item in results)
    summary = dict(run_id=run_id, passed=passed, results=results)
    (output / 'summary.json').write_text(json.dumps(summary, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'Results: {output}')
    return 0 if passed else 1


if __name__ == '__main__':
    sys.exit(main())
