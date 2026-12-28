#!/usr/bin/env python3
"""Exercise graph edits and then start normal exploration in an isolated, imported Game."""
import math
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

        initial = listing()
        assert "黄兴路" not in initial["stations"]
        assert set(initial["closed_stations"]) == {"邮电新村", "四川北路"}
        for closed in initial["closed_stations"]:
            assert closed not in initial["stations"]
            try:
                change("create", station=closed, near="四平路")
            except ValueError as error:
                assert "已封闭" in str(error)
            else:
                raise AssertionError("Created a station in a closed section")
        assert listing()["revision"] == initial["revision"]
        created = change("create", station="黄兴路", near="抚顺路")
        assert "黄兴路" in created["stations"], created
        assert created["revision"] == listing()["revision"]
        assert any(node["title"] == "黄兴路" for node in editor.street_scene("黄兴路")["nodes"] if node.get("kind") == "STATION")
        # Explicit coordinates keep the arrow assertions independent of the first free cell.
        change("layout", cells={"黄兴路": [0, 2]})
        connected = change("connect", **{"from": "黄兴路", "to": "抚顺路"})
        link = next(entry for entry in connected["connections"] if {end["station"] for end in entry["ends"]} == {"黄兴路", "抚顺路"})
        try:
            change("connect", **{"from": "黄兴路", "to": "抚顺路"})
        except ValueError as error:
            assert "已经有连接" in str(error)
        else:
            raise AssertionError("Duplicate connection was accepted")
        change("edit", id=link["id"], ends={
            "黄兴路": {"x": 2700, "prompt": "走向抚顺路"},
            "抚顺路": {"x": 3100, "prompt": "返回黄兴路"},
        })
        rotations = {}
        for end in link["ends"]:
            station = end["station"]
            document = editor.street_scene(station)
            nodes = {node["path"]: node for node in document["nodes"]}
            destination = "抚顺路" if station == "黄兴路" else "黄兴路"
            assert nodes[end["path"]]["name"] == "前往" + destination
            art = nodes[end["path"] + "/Art"]["fields"]
            assert art["texture"].endswith("/link_front.png")
            rotations[station] = art["rotation_degrees"]
        assert math.isclose(rotations["黄兴路"], 90.0, abs_tol=0.001)
        assert math.isclose(rotations["抚顺路"], -90.0, abs_tol=0.001)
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
