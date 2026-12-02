#!/usr/bin/env python3
"""Exercise graph edits and then start normal exploration in an isolated, imported Game."""
import os
from pathlib import Path
import subprocess
import sys
from unittest.mock import patch

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "tools/editors"))
import server as editor


def main():
    editor.GAME = Path(os.environ["METRO_GRAPH_TEST_GAME"])
    assert editor.GAME.resolve() != (root / "Game").resolve()
    godot = os.environ["METRO_GODOT"]
    output = Path(os.environ["METRO_TEST_RESULTS"])
    with patch.object(editor, "godot_executable", return_value=godot):
        listing = lambda: editor.street_graph({"action": "list"})

        def change(action, **fields):
            return editor.street_graph({"action": action, "revision": listing()["revision"], **fields})

        assert "同济大学" not in listing()["stations"]
        created = change("create", station="同济大学", near="邮电新村")
        assert "同济大学" in created["stations"], created
        assert created["revision"] == listing()["revision"]
        assert any(node["title"] == "同济大学" for node in editor.street_scene("同济大学")["nodes"] if node.get("kind") == "STATION")
        connected = change("connect", **{"from": "同济大学", "to": "邮电新村"})
        link = next(entry for entry in connected["connections"] if {end["station"] for end in entry["ends"]} == {"同济大学", "邮电新村"})
        try:
            change("connect", **{"from": "同济大学", "to": "邮电新村"})
        except ValueError as error:
            assert "已经有连接" in str(error)
        else:
            raise AssertionError("Duplicate connection was accepted")
        change("edit", id=link["id"], ends={
            "同济大学": {"x": 2700, "prompt": "走向邮电新村"},
            "邮电新村": {"x": 3100, "prompt": "返回同济大学"},
        })
        art_files = set()
        for end in link["ends"]:
            station = end["station"]
            document = editor.street_scene(station)
            nodes = {node["path"]: node for node in document["nodes"]}
            destination = "邮电新村" if station == "同济大学" else "同济大学"
            assert nodes[end["path"]]["name"] == "前往" + destination
            art_files.add(nodes[end["path"] + "/Art"]["fields"]["texture"].rsplit("/", 1)[-1])
        assert art_files == {"link_front.png", "link_back.png"}
        result = subprocess.run([godot, "--headless", "--path", str(editor.GAME), "--script",
                                 str(root / "test/cases/test_street_graph_runtime.gd"), "--quit-after", "360", "--", link["id"]],
                                capture_output=True, encoding="utf-8", errors="replace", timeout=35)
        log = result.stdout + result.stderr
        (output / "graph-runtime.log").write_text(log, encoding="utf-8")
        assert result.returncode == 0 and "STREET_GRAPH_RUNTIME_OK" in log and "SCRIPT ERROR:" not in log, log
        change("remove", id=link["id"])
        assert not any(entry["id"] == link["id"] for entry in listing()["connections"])
        for end in link["ends"]:
            assert not any(node["path"] == end["path"] for node in editor.street_scene(end["station"])["nodes"])
    print("STREET_GRAPH_EDITOR_OK")


if __name__ == "__main__":
    main()
