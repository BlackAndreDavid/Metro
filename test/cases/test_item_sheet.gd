extends SceneTree
## Run in a separate process. Only the fixture under user:// is written.
const Catalog = preload("res://scripts/items/item_catalog.gd")
const Sheet = preload("res://scripts/items/item_sheet.gd")
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		push_error(label)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func fixture(grade: String) -> void:
	var zip := ZIPPacker.new()
	zip.open(Catalog.sheet_path)
	zip.start_file("xl/sharedStrings.xml")
	zip.write_file('<sst><si><t>测试电池</t></si><si><t>点亮 &amp; 继续</t></si></sst>'.to_utf8_buffer())
	zip.close_file()
	zip.start_file("xl/worksheets/sheet1.xml")
	var xml := '<worksheet><sheetData><row r="4">'
	for i in range(Sheet.REQUIRED.size()):
		xml += '<c r="%s4" t="inlineStr"><is><t>%s</t></is></c>' % ["BCDEFG"[i], Sheet.REQUIRED[i]]
	xml += '</row><row r="6"><c r="B6" t="s"><v>0</v></c><c r="C6" t="str"><v>%s</v></c>' % grade
	xml += '<c r="D6" t="s"><v>1</v></c><c r="E6" t="str"><v>螺丝.png</v></c><c r="F6"><v>17</v></c>'
	xml += '<c r="G6" t="str"><v>aaa</v></c></row>'
	xml += '<row r="7"><c r="B7" t="str"><v>美为旧手机</v></c><c r="C7" t="str"><v>橙</v></c>'
	xml += '<c r="E7" t="str"><v>美为旧手机.png</v></c><c r="F7"><v>90</v></c><c r="G7" t="str"><v>old_phone</v></c></row></sheetData></worksheet>'
	zip.write_file(xml.to_utf8_buffer())
	zip.close_file()
	zip.close()

func capture(tag: String) -> void:
	var folder := OS.get_environment("METRO_CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(tag + ".png"))

func run() -> void:
	root.size = Vector2i(1280,720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.set_meta("content_preview",true)
	root.add_child(home)
	current_scene = home
	if home.screen == "rules": home.dismiss_rules()
	var state = home.state
	check(Catalog.sheet_error.is_empty() and Catalog.overrides.size() >= 34, "Excel is loaded")
	# Manually placed pickups have one full-price buyer and discounted alternatives.
	var buyers := {
		"light_bulbs": ["四平路", "抚顺路", "同济大学"], "laundry_soap": ["抚顺路", "四平路"],
		"old_blanket": ["四平路", "抚顺路"], "old_phone": ["五角场", "同济大学", "复旦大学"],
		"pocket_camera": ["五角场", "复旦大学"], "ram_stick": ["同济大学", "复旦大学", "五角场"],
		"music_cd": ["五角场", "复旦大学"],
	}
	for kind in buyers:
		var base: float = Catalog.overrides.get(kind, {}).get("price", 0)
		check(base > 0, kind + " has a workbook price")
		for station in buyers[kind]:
			var demand: Dictionary = state.market_offer("demand", kind, station)
			var price := snappedf(base * (1.0 if station == buyers[kind][0] else 0.8), 0.1)
			check(demand.get("remaining", 0) > 0 and is_equal_approx(demand.price, price), kind + " buyer " + station)
	for id in Catalog.definitions:
		var art = state.ITEM_DEFINITIONS[id]
		if not art.texture_path.begins_with("res://assets/textures/items/"): continue
		var size := Vector2i(art.texture.get_size())
		var expected := Vector2i(1,3) if id == "wrench" else size / 273
		check(size.x % 273 == 0 and size.y % 273 == 0 and art.inventory_size == expected and art.cell_offsets().size() == expected.x * expected.y, id + " uses the source art grid or assigned tool slot")
	for id in Catalog.overrides:
		var item = state.ITEM_DEFINITIONS[id]
		check(item.texture != null and item.display_name == Catalog.overrides[id].name, id)
		check(item.description == Catalog.overrides[id].description and item.rarity in range(4), id + " metadata")
	state.inventory.clear()
	state.locker.clear()
	for key in ["aaa","bolts","suit_cell","water","item_1","copper","flashlight","ration"]:
		state.add_supply(key,"bag")
	for key in ["crowbar","comm_module","steel_plate","tire","wrench","large_backpack","small_backpack","music_cd","old_phone","ram_stick","pocket_camera","old_blanket","laundry_soap","light_bulbs","engine"]:
		state.add_supply(key,"locker")
	home.show_locker()
	await process_frame
	await process_frame
	var overlay = home.active_overlay_ui
	var bag = overlay.root3840.get_node("BagGrid")
	var card = bag._items_layer.get_child(0)
	var style = card.get_node("RarityPlate").get_theme_stylebox("panel")
	check(style.bg_color.a > 0 and style.bg_color.a < 1 and style.border_color.g > style.border_color.r, "green frame and translucent fill")
	await capture("items")
	var original_price: float = state.market_offer("stock", "aaa").price
	var old_id = card.entry.id
	Catalog.sheet_path = "user://sheet-fixture-%d.xlsx" % Time.get_ticks_usec()
	fixture("红")
	home.sheet_delay = 0
	await process_frame
	await process_frame
	check(state.item_name("aaa") == "测试电池" and state.ITEM_DEFINITIONS.aaa.description == "点亮 & 继续", "shared strings and XML escapes")
	check(Catalog.definition("aaa").price == 17 and state.ITEM_DEFINITIONS.aaa.texture_path.ends_with("螺丝.png"), "price and texture")
	var offer: float = state.market_offer("stock", "aaa").price
	check(is_equal_approx(offer, snappedf(original_price * 17.0 / 12.0, 0.1)), "station price follows Excel")
	check(is_equal_approx(state.market_offer("demand", "old_phone", "五角场").get("price", 0), 90.0), "primary buyer follows Excel")
	check(is_equal_approx(state.market_offer("demand", "old_phone", "复旦大学").get("price", 0), 72.0), "secondary buyer keeps the 20% discount")
	var quote: Dictionary = state.preview_container_trade(["aaa"], [], "locker")
	check(quote.problem.is_empty() and is_equal_approx(offer, quote.buy_total), "trade tray uses the updated station price once")
	card = bag._items_layer.get_child(0)
	style = card.get_node("RarityPlate").get_theme_stylebox("panel")
	check(card.entry.id == old_id and style.border_color.r > style.border_color.g and state.rarity_name("aaa") == "珍稀", "open bag refreshed, inventory intact")
	check(card.get_child(1).texture == state.ITEM_DEFINITIONS.aaa.texture, "live sprite")
	bag._on_item_hover(card.entry, card.get_rect(), true)
	await process_frame
	check(overlay._hover_cap.text.contains("点亮 & 继续"), "live tooltip")
	await capture("changed")
	fixture("无效")
	var reader := Sheet.new()
	check(reader.read_table(Catalog.definitions, Catalog.sheet_path).is_empty() and not reader.error.is_empty(), "invalid grade rejected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Catalog.sheet_path))
	Catalog.sheet_path = Sheet.PATH
	home.queue_free()
	await process_frame
	print("ITEM_SHEET: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
