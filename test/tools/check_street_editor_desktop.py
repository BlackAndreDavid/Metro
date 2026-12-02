#!/usr/bin/env python3
"""Run the street editor in the same Qt WebEngine used by the desktop application."""
import json
import os
from pathlib import Path
import sys
import threading
import time

from PySide6.QtCore import QUrl
from PySide6.QtWebEngineWidgets import QWebEngineView
from PySide6.QtWidgets import QApplication

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "tools/editors"))
import server as editor


def main():
    editor.GAME = Path(os.environ["METRO_EDITOR_TEST_GAME"])
    output = Path(os.environ["METRO_TEST_RESULTS"])
    output.mkdir(parents=True, exist_ok=True)
    editor.atomic(editor.GAME / "content/editor-settings.local.json",
                  {"godot_executable": os.environ["METRO_GODOT"]})
    editor.Handler.token = "isolated-street-test"
    server = editor.ThreadingHTTPServer(("127.0.0.1", 0), editor.Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    app = QApplication([])
    view = QWebEngineView()
    view.resize(1260, 950)
    view.show()
    view.load(QUrl(f"http://127.0.0.1:{server.server_port}/"))

    def pump(until, seconds=30):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            app.processEvents()
            if until():
                return
            time.sleep(0.02)
        raise AssertionError("Qt editor did not reach the expected state")

    def js(expression):
        result = []
        view.page().runJavaScript("JSON.stringify((" + expression + ") ?? null)", result.append)
        pump(lambda: bool(result), 5)
        return json.loads(result[0]) if result[0] else None

    def wait(expression):
        try:
            pump(lambda: js(expression))
        except AssertionError as error:
            raise AssertionError(f"{expression}: {js('document.querySelector("#status").textContent')}") from error

    try:
        wait("typeof EditorSession !== 'undefined' && !!EditorSession.key")
        js("document.querySelector('#levelTab').click()")
        wait("StreetEditor.document?.scene.endsWith('street_1.tscn')")
        wait("document.querySelectorAll('#streetCanvas image').length > 15")
        assert js("document.querySelector('#streetGodot').getBoundingClientRect().right < innerWidth")
        assert js("document.querySelector('#streetGodot').getBoundingClientRect().top >= document.querySelector('header').getBoundingClientRect().bottom")
        assert not js("document.querySelector('#levelJson')")
        assert js("document.querySelectorAll('#streetTree > details').length === 4")
        assert js("Array.from(document.querySelectorAll('#streetTree > details')).filter(group=>group.open).length === 1")
        js("document.querySelector('#streetArt').click()")
        wait("document.querySelectorAll('#streetCanvas image').length === 0")
        js("document.querySelector('#streetArt').click()")
        wait("document.querySelectorAll('#streetCanvas image').length > 15")
        view.grab().save(str(output / "street-editor.png"))
        path = "Middle/地铁站/Arrival"
        js("Array.from(document.querySelectorAll('[data-scene-node]')).find(button=>button.dataset.sceneNode===" + json.dumps(path) + ").click()")
        value = "document.querySelector('[data-street-field=position]')"
        wait(f"!!{value}")
        original = js(value + ".value")
        js(f"(()=>{{const field={value};field.value='73, 0';field.dispatchEvent(new Event('change',{{bubbles:true}}))}})()")
        wait("EditorSession.hasChanges()")
        js("document.querySelector('#saveLevel').click()")
        wait("!EditorSession.busy && !EditorSession.hasChanges()")
        disk = (editor.GAME / "scenes/exploration/authored/street_1.tscn").read_text(encoding="utf-8")
        assert "position = Vector2(73, 0)" in disk
        assert js(value + ".value") == "73, 0" != original
        js("(()=>{const select=document.querySelector('#stations');select.value='四平路';select.dispatchEvent(new Event('change'))})()")
        wait("StreetEditor.document?.scene.endsWith('street_siping_road.tscn')")
        wait("Array.from(document.querySelectorAll('[data-scene-node]')).some(button=>button.dataset.sceneNode.includes('街边废料/DropPath'))")
        if os.environ.get("METRO_TEST_STREET_GRAPH") == "1":
            js("document.querySelector('#streetGraph').click()")
            wait("document.querySelector('#streetGraphDialog').open")
            js("(()=>{document.querySelector('#graphNewStation').value='同济大学';document.querySelector('#graphCreate').click()})()")
            wait("S.station==='同济大学' && !document.querySelector('#graphConnect').disabled")
            js("(()=>{document.querySelector('#graphOtherStation').value='邮电新村';document.querySelector('#graphConnect').click()})()")
            wait("document.querySelector('#graphConnections').textContent.includes('↔')")
            wait("StreetEditor.document.nodes.some(node=>node.path==='Middle/前往邮电新村/Art' && /link_(front|back)\\.png$/.test(node.fields.texture))")
            view.grab().save(str(output / "street-graph-editor.png"))
        print("STREET_EDITOR_DESKTOP_OK")
    finally:
        view.close()
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    main()
