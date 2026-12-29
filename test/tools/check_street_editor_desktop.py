#!/usr/bin/env python3
"""Run the street editor in the same Qt WebEngine used by the desktop application."""
import json
import os
from pathlib import Path
import sys
import threading
import time

from PySide6.QtCore import QEvent, QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QMouseEvent
from PySide6.QtTest import QTest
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

    def check_images(minimum=16):
        # Broken-image icons are still <image> elements. Check real decoding in Qt.
        js("""(()=>{
            window.streetDecoded=null;
            const urls=[...new Set(Array.from(document.querySelectorAll('#streetCanvas image'), n=>n.getAttribute('href')))];
            Promise.all(urls.map(async url=>{
                const image=new Image();image.src=url;
                try {await image.decode();return image.naturalWidth>0?null:url}
                catch {return url}
            })).then(results=>window.streetDecoded=results.filter(Boolean));
        })()""")
        wait("Array.isArray(window.streetDecoded)")
        assert not js("window.streetDecoded"), js("window.streetDecoded")
        assert js("document.querySelectorAll('#streetCanvas image').length") >= minimum
        assert not js("document.querySelector('#streetCanvas title')?.textContent.includes('无法加载贴图')")

    def shortcut(key=Qt.Key.Key_Z, shift=False):
        view.setFocus()
        js("document.activeElement?.blur()")
        modifiers = Qt.KeyboardModifier.ControlModifier
        if shift:
            modifiers |= Qt.KeyboardModifier.ShiftModifier
        QTest.keyClick(view.focusProxy() or view, key, modifiers)
        QTest.qWait(70)

    def drag_from(source, end, *, preview=None, cancel=False):
        origin = js("(()=>{const r=" + source + ".getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()")
        start = QPoint(round(origin[0]), round(origin[1]))
        if isinstance(end, int):
            end = start + QPoint(end, 0)
        widget = view.focusProxy() or view
        QTest.mouseMove(widget, start)
        QTest.mousePress(widget, Qt.MouseButton.LeftButton, pos=start)
        QTest.qWait(80)
        assert js("!!(StreetEditor.drag || StreetGraph.drag)"), (source, origin, end)
        # Qt's offscreen platform has no OS cursor for QTest.mouseMove during a grab.
        for pos in [(start+end)/2, end]:
            QApplication.sendEvent(widget, QMouseEvent(QEvent.Type.MouseMove, QPointF(pos), QPointF(widget.mapToGlobal(pos)),
                                                        Qt.MouseButton.NoButton, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier))
            QTest.qWait(50)
        if preview:
            wait(f"Math.abs(parseFloat(document.querySelector('.pickup-ghost.snapped')?.style.left)-{end.x()})<2")
            capture(preview)
        if cancel:
            QTest.keyClick(widget, Qt.Key.Key_Escape)
            QTest.qWait(50)
        QTest.mouseRelease(widget, Qt.MouseButton.LeftButton, pos=end)
        wait("!StreetEditor.drag&&!StreetGraph.drag&&!document.querySelector('.pickup-ghost')")

    def search_items(query):
        js("(()=>{const field=$('streetPickupSearch');field.value=" + json.dumps(query) + ";field.dispatchEvent(new Event('input'))})()")

    def drag_item(query, item_id, x, y, **options):
        search_items(query)
        selector = "data-piece=vehicle" if item_id == "vehicle" else "data-pickup-id=" + item_id
        card = "document.querySelector('#streetPickupList [" + selector + "]')"
        assert js("!!" + card), query
        js(card + ".scrollIntoView({block:'nearest'})")
        QTest.qWait(80)
        dest = js(f"(()=>{{const p=new DOMPoint({x},{y}).matrixTransform(streetCanvas.getScreenCTM());return [p.x,p.y]}})()")
        drag_from(card, QPoint(round(dest[0]), round(dest[1])), **options)

    def capture(filename):
        js("(()=>{window.streetPainted=false;requestAnimationFrame(()=>requestAnimationFrame(()=>window.streetPainted=true))})()")
        wait("window.streetPainted")
        # The Qt compositor can still be presenting the previous Chromium frame.
        QTest.qWait(700)
        if not view.grab().save(str(output / filename)):
            raise AssertionError(f"Failed to save {filename}")

    try:
        wait("typeof EditorSession !== 'undefined' && !!EditorSession.key")
        js("document.querySelector('#levelTab').click()")
        wait("StreetEditor.document?.scene.endsWith('street_siping_road.tscn')")
        assert js("S.station==='四平路' && $('stations').value===S.station")
        js("(()=>{const select=$('stations');select.value='抚顺路';select.dispatchEvent(new Event('change'))})()")
        wait("StreetEditor.document?.scene.endsWith('street_fushun_road.tscn')")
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
        check_images()
        capture("street-editor.png")
        path = "Middle/地铁站/Arrival"
        js("Array.from(document.querySelectorAll('[data-scene-node]')).find(button=>button.dataset.sceneNode===" + json.dumps(path) + ").click()")
        value = "document.querySelector('[data-street-field=position]')"
        wait(f"!!{value}")
        original = js(value + ".value")
        js(f"(()=>{{const field={value};field.value='73, 0';field.dispatchEvent(new Event('change',{{bubbles:true}}))}})()")
        wait("EditorSession.hasChanges()")
        shortcut()
        assert js(value + ".value") == original and not js("EditorSession.hasChanges()")
        shortcut(Qt.Key.Key_Y)
        assert js(value + ".value") == "73, 0"
        js("document.querySelector('#saveLevel').click()")
        wait("!EditorSession.busy && !EditorSession.hasChanges()")
        disk = (editor.GAME / "scenes/exploration/authored/street_fushun_road.tscn").read_text(encoding="utf-8")
        assert "position = Vector2(73, 0)" in disk
        assert js(value + ".value") == "73, 0" != original
        shortcut()
        assert js(value + ".value") == original and js("EditorSession.hasChanges()")
        shortcut(shift=True)
        assert js(value + ".value") == "73, 0" and not js("EditorSession.hasChanges()")
        js("StreetEditor.drag={moved:true}")
        for x in (75, 80, 90):
            js(f"setStreetField(selectedStreetNode(),'position',[{x},0])")
        js("streetCanvas.onpointerup()")
        shortcut()
        assert js(value + ".value") == "73, 0" and not js("EditorSession.hasChanges()")
        js("selectStreetNode('Middle')")
        js("$('streetAdd').click()")
        assert js("StreetEditor.changes[0]?.op==='add' && $('redoEdit').disabled")
        js("$('undoEdit').click()")
        assert not js("EditorSession.hasChanges()")
        js("(()=>{const select=document.querySelector('#stations');select.value='四平路';select.dispatchEvent(new Event('change'))})()")
        wait("StreetEditor.document?.scene.endsWith('street_siping_road.tscn')")
        check_images()
        assert js("$('undoEdit').disabled && $('redoEdit').disabled")
        grade = "document.querySelector('#streetTone feComposite')?.getAttribute('k3')"
        assert js("document.querySelector('#streetCanvas [data-street-art]').getAttribute('filter')==='url(#streetTone)'")
        assert js("document.querySelector('#streetTone feFuncR').getAttribute('tableValues').split(' ').length===5")
        assert float(js(grade)) == js("StreetEditor.document.nodes.find(n=>n.street_tones).fields.street_saturation")
        js("$('streetGrade').click()")
        assert js(grade) is None and not js("EditorSession.hasChanges()")
        js("$('streetGrade').click()")
        js("selectStreetNode('街景光照')")
        js("setStreetField(selectedStreetNode(),'street_saturation',0.35)")
        assert js(grade) == "0.35"
        shortcut()
        assert not js("EditorSession.hasChanges()")
        js("selectStreetNode(StreetEditor.document.nodes.find(n=>n.can_delete).path)")
        js("$('streetRemove').click()")
        assert js("StreetEditor.changes[0]?.op==='delete'")
        shortcut()
        assert not js("EditorSession.hasChanges()")
        assert js("document.querySelectorAll('#streetCanvas image[href$=\".svg\"]').length>30")
        assert js("document.querySelector('#streetCanvas').textContent.includes('四平路站')")
        assert js("""(()=>{
            const art=document.querySelector('#streetCanvas [data-node="Middle/沿街商铺/Exterior/外立面"]');
            const sign=Array.from(document.querySelectorAll('#streetCanvas text')).find(n=>n.textContent.includes('五金'));
            return !!(art && sign && (art.compareDocumentPosition(sign)&Node.DOCUMENT_POSITION_FOLLOWING));
        })()""")
        js("document.querySelector('#streetShapes').click()")
        js("document.querySelector('#streetMarkers').click()")
        js("document.querySelector('#streetEntrance').click()")
        assert js("StreetEditor.view[2]===StreetEditor.document.nodes[0].fields.view_width")
        assert js("document.querySelector('#streetCanvas .street-hit, #streetCanvas .street-marker')===null")
        capture("street-entrance.png")
        js("document.querySelector('#streetFit').click()")
        js("document.querySelector('#streetShapes').click()")
        js("document.querySelector('#streetMarkers').click()")
        assert js("StreetEditor.view[2]>StreetEditor.document.nodes[0].fields.view_width")
        assert not js("EditorSession.hasChanges()")
        pickup = js("StreetEditor.document.nodes.find(node=>node.stable_id==='road_water' && node.kind==='PICKUP')?.path")
        assert pickup, "四平路缺少路边拾取物"
        shape = json.dumps(pickup + "/Interaction/Shape")
        wait(f"Array.from(document.querySelectorAll('[data-scene-node]')).some(button=>button.dataset.sceneNode==={shape})")
        # Place items through the real Qt pointer path with no group or inspector preparation.
        js("$('streetEntrance').click()")
        assert js("!selectedStreetNode().can_add && !EditorSession.hasChanges()")
        # Every non-deleted item can be placed by hand, including entries excluded from random loot.
        palette = "Array.from(document.querySelectorAll('#streetPickupList [data-pickup-id]'),b=>b.dataset.pickupId)"
        available = js("S.project.items.filter(v=>!v.deleted).map(v=>v.runtime_id||v.id)")
        assert js(palette) == available
        assert js("$('streetPickupCount').textContent") == str(len(available)+1)
        reserved = js("S.project.items.filter(v=>!v.deleted&&v.enabled===false).map(v=>v.runtime_id||v.id)")
        search_items("预留")
        assert js(palette) == reserved
        assert js("$('streetPickupCount').textContent") == f"{len(reserved)} / {len(available)+1}"
        search_items("")
        capture("pickup-list.png")
        # Cars use the same pointer and floor snapping, without becoming inventory items.
        wait("document.querySelector('#streetPickupList [data-piece=vehicle] img')?.naturalWidth > 0")
        assert js("document.querySelector('#streetPickupList [data-piece=vehicle] img').src.includes('salvage_car.svg')")
        drag_item("汽车", "vehicle", 1100, 800, cancel=True)
        assert not js("EditorSession.hasChanges()")
        drag_item("车辆", "vehicle", 1100, 780, preview="vehicle-drag.png")
        car = js("selectedStreetNode()")
        assert car["pending"] and car["kind"] == "VEHICLE" and car["parent"] == "Middle"
        assert "item_kind" not in car["fields"] and car["fields"]["vehicle_parts"]["bolts"] == 10
        assert abs(car["fields"]["position"][0]-1100)<2 and car["fields"]["position"][1]==874
        car_image = "Array.from(document.querySelectorAll('#streetCanvas [data-node] image')).find(el=>el.closest('[data-node]').dataset.node===StreetEditor.selected)"
        assert js(car_image + ".getAttribute('href').includes('salvage_car.svg')")
        assert js("""(()=>{const hit = Array.from(document.querySelectorAll('#streetCanvas rect.street-hit'))
            .find(el => el.dataset.node === StreetEditor.selected);
            return hit && ['x','y','width','height'].map(key => Number(hit.getAttribute(key)));})()""") == [-85,-120,170,120]
        shortcut()
        assert not js("EditorSession.hasChanges()")
        shortcut(Qt.Key.Key_Y)
        assert js("selectedStreetNode().kind==='VEHICLE' && !!"+car_image)
        drag_from(car_image,40)
        assert js("selectedStreetNode().fields.position[0]>1180 && StreetEditor.changes.length===1")
        js("""(()=>{const field=document.querySelector('[data-street-field="vehicle_parts.bolts"]');
               field.value=6;field.dispatchEvent(new Event('change',{bubbles:true}))})()""")
        car = js("selectedStreetNode()")
        assert car["fields"]["vehicle_parts"]["bolts"]==6
        capture("vehicle-placed.png")
        js("$('streetFit').click()")
        drag_item("car","vehicle",2700,1275)
        second = js("selectedStreetNode()")
        assert second["parent"]=="Middle/地库/Middle" and second["fields"]["position"][1]==375
        assert second["fields"]["vehicle_parts"]["bolts"]==10
        js("$('streetRemove').click()")
        assert js("StreetEditor.changes.length===1")
        shortcut()
        assert js("StreetEditor.changes.length===2")
        shortcut(Qt.Key.Key_S)
        wait("!EditorSession.busy && !EditorSession.hasChanges()")
        saved_cars=editor.street_scene('四平路')['nodes']
        garage_car = "Middle/地库/Middle/汽车"
        saved_nodes = {n["path"]: n for n in saved_cars}
        garage_art = saved_nodes[garage_car + "/Art"]["fields"]
        assert garage_art["texture"].endswith("/yangpu/salvage_car.svg")
        car_ids=set()
        for draft in [car,second]:
            real=next(n for n in saved_cars if n["path"]==draft["path"])
            assert real["kind"]=="VEHICLE" and real["stable_id"]
            assert real["fields"]["vehicle_parts"]==draft["fields"]["vehicle_parts"]
            assert any(n["path"]==real["path"]+"/Interaction/Shape" and n.get("bounds") for n in saved_cars)
            for child in ("/Art", "/Interaction", "/Interaction/Shape", "/Arrival"):
                original = saved_nodes[garage_car + child]
                placed = saved_nodes[real["path"] + child]
                assert placed["fields"] == original["fields"] and placed.get("bounds") == original.get("bounds")
            car_ids.add(real["stable_id"])
        assert len(car_ids)==2
        js("$('streetEntrance').click()")
        js("selectStreetNode("+json.dumps(car["path"])+")")
        drag_from("Array.from(document.querySelectorAll('#streetCanvas [data-node] image')).find(el=>el.closest('[data-node]').dataset.node===StreetEditor.selected+'/Art')",30)
        assert js("selectedStreetNode().kind==='VEHICLE' && StreetEditor.changes[0].path===StreetEditor.selected")
        shortcut()
        assert not js("EditorSession.hasChanges()")
        print("VEHICLE_DRAG_OK",flush=True)
        drag_item("螺丝", "bolts", 1100, 800, cancel=True)
        drag_item("螺丝", "bolts", -300, 760)
        assert not js("EditorSession.hasChanges()")
        drag_item("螺丝", "bolts", 1100, 780, preview="pickup-drag.png")
        placed = js("selectedStreetNode()")
        assert placed["pending"] and placed["parent"] == "Middle"
        assert abs(placed["fields"]["position"][0] - 1100) < 2 and placed["fields"]["position"][1] == 874
        assert placed["fields"]["item_kind"] == "bolts" and placed["fields"]["spawn_chance"] == 1
        assert js("StreetEditor.changes.length===1 && EditorSession.hasChanges()")
        shortcut()
        assert not js("EditorSession.hasChanges() || StreetEditor.document.nodes.some(n=>n.pending)")
        shortcut(Qt.Key.Key_Y)
        assert js("selectedStreetNode().pending && document.querySelector('.pickup-pin[data-node=\"'+StreetEditor.selected+'\"]')!==null")
        js("setStreetField(selectedStreetNode(),'spawn_chance',0.25)")
        assert js("StreetEditor.changes.length===1 && StreetEditor.changes[0].fields.spawn_chance===0.25")
        shortcut()
        assert js("selectedStreetNode().fields.spawn_chance===1")
        js("$('streetRemove').click()")
        assert not js("EditorSession.hasChanges()")
        shortcut()
        assert js("selectedStreetNode().pending && StreetEditor.changes.length===1")
        drag_from("Array.from(document.querySelectorAll('.pickup-pin')).find(p=>p.dataset.node===StreetEditor.selected)", 40)
        assert js("StreetEditor.changes.length===1 && StreetEditor.changes[0].fields.position[0]>1180")
        shortcut()
        assert js("selectedStreetNode().fields.position") == placed["fields"]["position"]
        js("streetCanvas.dispatchEvent(new WheelEvent('wheel',{deltaY:-120,clientX:650,clientY:460}))")
        drag_item("螺丝", "bolts", 1290, 780)
        assert js("StreetEditor.changes.length===2 && StreetEditor.changes[0].name!==StreetEditor.changes[1].name")
        assert abs(js("selectedStreetNode().fields.position[0]")-1290) < 2
        shortcut()
        js("$('streetEntrance').click()")
        js("$('streetInterior').click()")
        drag_item("water", "water", 1150, 745)
        room = js("selectedStreetNode()")
        assert room["parent"] == "Middle/沿街商铺/Interior" and abs(room["fields"]["position"][0]+130) < 2
        assert room["fields"]["position"][1] == 0
        js("$('streetInterior').click()")
        js("$('streetFit').click()")
        drag_item("bolts", "bolts", 2200, 1275)
        basement = js("selectedStreetNode()")
        assert basement["parent"] == "Middle/地库/Middle" and basement["fields"]["position"][1] == 375
        assert abs(basement["fields"]["position"][0]-1268) < 4
        assert js("StreetEditor.changes.length===3")
        js("$('streetEntrance').click()")
        drag_item("洗衣皂", "laundry_soap", 1200, 780)
        soap = js("selectedStreetNode()")
        assert soap["fields"]["item_kind"] == "laundry_soap" and soap["pending"]
        assert js("Array.from(document.querySelector('[data-street-field=item_kind]').options,o=>o.value)") == available
        assert js("StreetEditor.changes.length===4")
        shortcut(Qt.Key.Key_S)
        wait("!EditorSession.busy && !EditorSession.hasChanges()")
        assert js("selectedStreetNode()?.stable_id && !selectedStreetNode().pending")
        reloaded = editor.street_scene('四平路')
        ids = set()
        for draft in [placed, room, basement, soap]:
            saved = next(n for n in reloaded["nodes"] if n["path"] == draft["path"])
            assert saved["fields"]["item_kind"] == draft["fields"]["item_kind"] and saved["fields"]["spawn_chance"] == 1
            assert all(abs(a-b)<0.01 for a,b in zip(saved["fields"]["position"],draft["fields"]["position"]))
            assert saved["stable_id"]
            ids.add(saved["stable_id"])
        assert len(ids) == 4
        search_items("")
        js("$('streetEntrance').click()")
        js("selectStreetNode(" + json.dumps(placed['path']) + ")")
        capture("pickup-placed.png")
        # Retain the old manual path as well.
        js("selectStreetNode('Middle')")
        js("(()=>{window.previousPieces=StreetEditor.document.nodes.map(n=>n.stable_id);$('streetPiece').value='pickup';$('streetAddX').value='1450';$('streetAddY').value=''})()")
        capture("pickup-add.png")
        js("$('streetAdd').click()")
        shortcut(Qt.Key.Key_S)
        wait("!EditorSession.busy && !EditorSession.hasChanges()")
        added = js("StreetEditor.document.nodes.find(n=>n.kind==='PICKUP'&&!window.previousPieces.includes(n.stable_id))")
        assert added and added['fields']['position'] == [1450, 874]
        js("(()=>{const search=$('streetSearch');search.value='拾取物';search.dispatchEvent(new Event('input'))})()")
        button = "Array.from(document.querySelectorAll('[data-scene-node]')).find(el=>el.dataset.sceneNode===" + json.dumps(added['path']) + ")"
        wait("!!" + button)
        js(button + ".click()")
        js("""(()=>{for(const [key,value] of [['item_kind','bolts'],['spawn_chance','1']]){
            const field=document.querySelector('[data-street-field='+key+']');
            field.value=value;field.dispatchEvent(new Event('change',{bubbles:true}));
        }})()""")
        assert js("EditorSession.hasChanges()")
        shortcut(Qt.Key.Key_S)
        wait("!EditorSession.busy && !EditorSession.hasChanges()")
        assert js("selectedStreetNode().fields.item_kind==='bolts' && selectedStreetNode().fields.spawn_chance===1")
        # Leave the selected item's controls below the sticky street actions.
        js("""(()=>{
            const panel=document.querySelector('.street-properties');
            const item=panel.querySelector('[data-street-field=item_kind]').closest('label');
            panel.scrollTop+=item.getBoundingClientRect().top-panel.querySelector('.street-actions').getBoundingClientRect().bottom-6;
        })()""")
        assert js("document.querySelector('[data-street-field=item_kind]').getBoundingClientRect().top>=document.querySelector('.street-actions').getBoundingClientRect().bottom")
        capture("pickup-item.png")
        js("document.querySelector('[data-street-field=spawn_chance]').scrollIntoView({block:'center'})")
        capture("pickup-chance.png")
        js("(()=>{const search=$('streetSearch');search.value='';search.dispatchEvent(new Event('input'));document.querySelector('.street-properties').scrollTop=0})()")
        js("(()=>{const select=document.querySelector('#stations');select.value='江浦路';select.dispatchEvent(new Event('change'))})()")
        wait("StreetEditor.document?.scene.endsWith('street_jiangpu_road.tscn')")
        check_images()
        assert js("document.querySelector('#streetCanvas').textContent.replaceAll(' ','').includes('新华医院')")
        capture("street-hospital.png")
        js("document.querySelector('#streetInterior').click()")
        check_images()
        assert js("document.querySelector('#streetCanvas').textContent.replaceAll(' ','').includes('药库')")
        assert not js("document.querySelector('#streetCanvas').textContent.replaceAll(' ','').includes('新华医院')")
        capture("street-interior.png")
        js("document.querySelector('#streetInterior').click()")
        js("selectStreetNode('街景光照')")
        js("(()=>{const f=document.querySelector('[data-street-field=street_saturation]');f.value='0.38';f.dispatchEvent(new Event('change',{bubbles:true}))})()")
        assert js(grade) == "0.38"
        js("selectStreetNode('Middle/树1')")
        texture = "document.querySelector('[data-street-field=texture]')"
        replacement = 'res://assets/textures/authored/yangpu/plane_2.svg'
        assert js(texture + ".value").endswith('/plane_1.svg')
        js(f"(()=>{{const field={texture};field.value={json.dumps(replacement)};field.dispatchEvent(new Event('change',{{bubbles:true}}))}})()")
        wait("EditorSession.hasChanges()")
        js("document.querySelector('#saveLevel').click()")
        wait("!EditorSession.busy && !EditorSession.hasChanges()")
        reloaded = editor.street_scene('江浦路')
        tree = next(n for n in reloaded['nodes'] if n['path']=='Middle/树1')
        assert tree['fields']['texture']==replacement
        rig = next(n for n in reloaded['nodes'] if n['path']=='街景光照')
        assert abs(rig['fields']['street_saturation'] - 0.38) < 0.0001
        if os.environ.get("METRO_TEST_STREET_GRAPH") == "1":
            js("(()=>{const f=$('stations');f.value='四平路';f.dispatchEvent(new Event('change'))})()")
            wait("S.station==='四平路' && !EditorSession.depth")
            capture("district-entry.png")
            js("$('streetGraphTop').click()")
            wait("streetGraphDialog.open && !!document.querySelector('#graphBoard [data-block]')")
            print('STATS',js("$('graphStats').textContent"),flush=True)
            assert js("StreetGraph.model.blocks.length===8 && StreetGraph.model.links.length===9 && graphComponents().length===1")
            assert js("!graphBlock('邮电新村') && !graphBlock('四川北路') && !StreetGraph.model.blocks.some(b=>/street_[23]\\.tscn$/.test(b.key))")
            capture("district.png")
            def board_point(x,y):
                pos=js(f"(()=>{{const p=new DOMPoint({x}*BLOCK_X,{y}*BLOCK_Y).matrixTransform(graphBoard.getScreenCTM());return [p.x,p.y]}})()")
                return QPoint(round(pos[0]),round(pos[1]))
            def click_board(x,y):
                point=board_point(x,y)
                QTest.mouseClick(view.focusProxy() or view,Qt.MouseButton.LeftButton,pos=point)
                QTest.qWait(180)
            drag_from("document.querySelector('#graphBoard [data-block=四平路]')",board_point(2,1))
            assert js("graphBlock('四平路').cell[0]===2 && graphBlock('同济大学').cell[0]===1")
            shortcut()
            assert js("!streetGraphChanged()")
            click_board(3,1)
            assert js("StreetGraph.model.blocks.length===9 && graphBlock(StreetGraph.selected).stations.length===0"),js("$('graphMessage').textContent")
            js("(()=>{const f=$('graphName');f.value='街心公园';f.dispatchEvent(new Event('change'))})()")
            capture("new-block.png")
            assert js("!$('graphStationForm').hidden && graphIncident(StreetGraph.selected).length===1")
            assert js("[...$('graphNewStation').options].every(o=>!['邮电新村','四川北路'].includes(o.value))")
            js("$('graphSave').click()")
            wait("!StreetGraph.busy && !streetGraphChanged()")
            park=js("StreetGraph.selected")
            assert js("graphBlock(StreetGraph.selected).name==='街心公园'")
            assert park.startswith("res://") and "街心公园" in js("$('stations').textContent")
            assert js("graphBlock(StreetGraph.selected).stations.length===0")
            js("$('graphJump').click()")
            wait("!streetGraphDialog.open && !EditorSession.depth && S.station.startsWith('res://')")
            assert js("StreetEditor.document.nodes.every(n=>n.kind!=='STATION') && $('streetPlay').textContent==='试玩本街区'")
            assert js("EditorSession.title().includes('街心公园') && !EditorSession.title().includes('res://')")
            assert js("['Rear/远景楼群1','Middle/街道路面1','街景光照','Spawn'].every(path=>StreetEditor.document.nodes.some(n=>n.path===path))")
            check_images(minimum=11)
            capture("ordinary-street.png")
            js("$('streetGraph').click()")
            wait("streetGraphDialog.open && !StreetGraph.busy")
            js("$('graphWire').click()")
            click_board(3,1)
            click_board(3,0)
            assert js("!!StreetGraph.edge && graphIncident(StreetGraph.selected).length===2"),js("$('graphMessage').textContent")
            capture("edit-link.png")
            js("$('graphRemove').click()")
            assert js("graphIncident(StreetGraph.selected).length===1")
            shortcut()
            assert js("graphIncident(StreetGraph.selected).length===2")
            js("$('graphArrange').click()")
            js("(()=>{const f=$('graphNewStation');f.value='黄兴路';$('graphCreate').click()})()")
            assert js("graphBlock(StreetGraph.selected).stations[0]==='黄兴路'"),js("$('graphMessage').textContent")
            shortcut(Qt.Key.Key_S)
            wait("!StreetGraph.busy && StreetGraph.selected==='黄兴路' && !streetGraphChanged()")
            js("$('graphJump').click()")
            wait("S.station==='黄兴路' && !streetGraphDialog.open && !EditorSession.depth")
            assert js("StreetEditor.document.nodes.filter(n=>n.kind==='LINK').length===2 && StreetEditor.document.nodes.filter(n=>n.kind==='STATION').length===1")
            print("GRAPH_HAND_EDIT_OK",flush=True)
        js("$('itemTab').click()")
        wait("EditorSession.key.startsWith('catalog/items/')")
        js("selectCatalog(referenceItem('wrench'))")
        wait("imageFor(spritePath())?.naturalWidth>0")
        assert js("itemCells().length===3 && ensureBinding().height===2 && ensureBinding().y===0.5")
        assert not js("EditorSession.hasChanges()")
        js("selectCatalog(referenceItem('flashlight'))")
        wait("imageFor(spritePath())?.naturalWidth>0")
        assert js("itemCells().length===1 && ensureBinding().height===1")
        name = "document.querySelector('#catalogView input[data-field=name]')"
        old_name = js(name + ".value")
        js(name + ".focus()")
        for char in "xy":
            QTest.keyClicks(view.focusProxy() or view, char)
            QTest.qWait(50)
        assert js("C.data.name") != old_name
        assert js("EditHistory.past.length===1")
        assert js(name + ".dispatchEvent(new KeyboardEvent('keydown',{key:'z',ctrlKey:true,bubbles:true,cancelable:true}))")
        js("$('undoEdit').click()")
        assert js("C.data.name") == old_name and not js("EditorSession.hasChanges()")
        js("$('archiveCatalog').click()")
        assert js("C.data.deleted && $('redoEdit').disabled")
        shortcut()
        assert not js("EditorSession.hasChanges()")
        js("$('storyEditorBtn').click()")
        wait("EditorSession.key==='storyEditor'")
        count = js("$('stLines').childElementCount")
        js("document.querySelector('[data-do=add-line]').click()")
        assert js("$('stLines').childElementCount") == count + 1
        shortcut()
        assert js("$('stLines').childElementCount") == count and not js("EditorSession.hasChanges()")
        js("$('networkTab').click()")
        wait("EditorSession.key==='networkView'")
        js("(()=>{const tile=mapTiles(N.layer)[0];tile.visible=false;dirty()})()")
        assert js("EditorSession.hasChanges()")
        shortcut()
        assert not js("EditorSession.hasChanges()")
        if os.environ.get("METRO_TEST_STREET_GRAPH") == "1":
            capture("district-map-entry.png")
            js("$('networkGraph').click()")
            wait("streetGraphDialog.open && !StreetGraph.busy && sessionView()==='levelView'")
            assert js("StreetGraph.model.blocks.length===9 && graphComponents().length===1")
            js("$('graphName').focus()")
            QTest.keyClicks(view.focusProxy() or view,"x")
            wait("$('graphName').value.endsWith('x')")
            assert not js("$('graphSave').disabled")
            js("EditorSession.requestClose()")
            assert js("EditorSession.closeDecision==='cancelled' && streetGraphChanged()"), js("[EditorSession.closeDecision,$('graphName').value,graphBlock(StreetGraph.selected).name]")
            shortcut()
            assert not js("streetGraphChanged()")
            js("$('graphClose').click()")
            wait("!streetGraphDialog.open")
            print("GRAPH_MAP_ENTRY_OK")
        print("STREET_EDITOR_DESKTOP_OK")
    finally:
        view.close()
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    main()
