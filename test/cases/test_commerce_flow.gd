extends SceneTree

var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func _button(at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	root.push_input(ev)


func _motion(at: Vector2, relative: Vector2, mask: int = 0) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.relative = relative
	ev.button_mask = mask
	root.push_input(ev)


func _to_screen(node: Control) -> Vector2:
	# Convert 3840x2160 SubViewport local rect center to 1280x720 root screen coordinates.
	return node.get_global_rect().get_center() / 3.0


func _click_vp(node: Control) -> void:
	await process_frame
	var at := _to_screen(node)
	_button(at, true)
	_button(at, false)
	await process_frame


func _drag_vp(src: Control, dst: Control) -> void:
	await process_frame
	var start := _to_screen(src)
	var target := _to_screen(dst)
	_button(start, true)
	_motion(start + Vector2(18, 0), Vector2(18, 0), MOUSE_BUTTON_MASK_LEFT)
	await process_frame
	check(root.gui_is_dragging(), "real mouse drag starts native drag on shop/locker item")
	_motion(target, target - start - Vector2(18, 0), MOUSE_BUTTON_MASK_LEFT)
	await process_frame
	_button(target, false)
	await process_frame


func _locker_id(state, kind: String) -> int:
	for entry in state.locker:
		if entry.kind == kind:
			return int(entry.id)
	return -1


func check_station_quotes() -> void:
	var state = preload("res://scripts/cabin_state.gd").new()
	state.world_seed = 20261229
	state.account = 1000.0
	state.locker.clear()
	for station in state.Markets.STATION_OVERRIDES:
		var goods: Dictionary = state.Markets.ESSENTIALS.merged(state.Markets.profile(station).stock)
		var demand: Dictionary = state.Markets.demand(station)
		check(demand.has("old_suit_cell") == (station == "五角场"), station + " used cell buyer")
		for kind in goods:
			if not demand.has(kind): continue
			for day in range(1, 31):
				state.day = day
				var ask: Dictionary = state.market_offer("stock", kind, station)
				var bid: Dictionary = state.market_offer("demand", kind, station)
				check(ask.price > bid.price, "%s %s day %d cannot profit on an immediate resale" % [station, kind, day])
	state.station = "同济大学"
	var balance: float = state.account
	var buy: Dictionary = state.commit_container_trade(["circuit"], [])
	check(buy.problem.is_empty() and state.locker.size() == 1, "buy a circuit into the locker")
	if not state.locker.is_empty():
		var sale: Dictionary = state.commit_container_trade([], [state.locker[0].id])
		check(sale.problem.is_empty() and state.account < balance and state.locker.is_empty(), "same-station circuit resale loses the spread")
	state.station = "抚顺路"
	for kind in ["copper", "tools", "circuit", "controller", "powercore", "bolts", "tire", "steel_plate"]:
		var bid: Dictionary = state.market_offer("demand", kind)
		check(not bid.is_empty() and bid.price > 0 and bid.remaining > 0, "Fushun buys " + kind)
		if bid.is_empty(): continue
		check(state.add_supply(kind, "locker"), "seed loot to sell " + kind)
		var sale: Dictionary = state.commit_container_trade([], [state.locker[0].id])
		check(sale.problem.is_empty() and is_equal_approx(sale.sell_total, bid.price)
			and state.market_offer("demand", kind).remaining == bid.remaining - 1, "Fushun pays and applies daily limit for " + kind)

	state.station = "五角场"
	var ask_cell: Dictionary = state.market_offer("stock", "suit_cell", "江浦路")
	var used: Dictionary = state.market_offer("demand", "old_suit_cell")
	check(used.get("price") == snappedf(ask_cell.price * 0.2, 0.1) and used.remaining == 4, "20% used cell quote")
	check(state.add_supply("old_suit_cell", "locker"), "store used suit cell")
	var before: float = state.account
	var result: Dictionary = state.commit_container_trade([], [_locker_id(state, "old_suit_cell")])
	check(result.problem.is_empty() and is_equal_approx(state.account, before + used.price)
		and _locker_id(state, "old_suit_cell") == -1, "sell used cell exactly once")
	check(state.market_offer("demand", "old_suit_cell").remaining == 3
		and state.market_offer("stock", "suit_cell", "江浦路") == ask_cell, "independent used cell quota")


func check_cell_icons(home) -> void:
	var s = home.state
	s.station = "五角场"
	s.inventory.clear()
	s.locker.clear()
	for container in ["locker", "bag"]:
		s.add_supply("old_suit_cell", container)
		s.add_supply("suit_cell", container)
	home.show_trade()
	await process_frame
	var trade = home.view
	var layer = trade._locker_items_layer
	for container in ["locker", "bag"]:
		trade._select_sale_source(container)
		await process_frame
		var old_card = layer.get_node("Locker_%d" % s.entries(container)[0].id)
		var new_card = layer.get_node("Locker_%d" % s.entries(container)[1].id)
		var old_icon: TextureRect = old_card.get_child(1)
		var new_icon: TextureRect = new_card.get_child(1)
		check(old_card.selectable and old_icon.material == null and old_icon.modulate == Color("878787"), container + " used cell is dark")
		check(not new_card.selectable and new_icon.material is ShaderMaterial and new_icon.modulate == Color.WHITE, container + " new cell keeps original art")
	var id: int = s.inventory[0].id
	await _drag_vp(layer.get_node("Locker_%d" % id), trade._sell_tray)
	var chip = trade._sell_tray.get_node("QueuedItems/SellChip_0")
	var icon: TextureRect = chip.get_child(0)
	check(icon.material == null and icon.modulate == Color("878787"), "sell tray keeps used cell tint")
	var queued: TextureRect = layer.get_node("Locker_%d" % id).get_child(1)
	check(is_equal_approx(queued.modulate.a, 0.28), "queued used cell also dims")


func run() -> void:
	check_station_quotes()
	var capture_dir := OS.get_environment("METRO_CAPTURE_DIR")
	root.size = Vector2i(1280, 720)
	var home = load("res://scenes/game/home.tscn").instantiate()
	home.use_authored_cabin = false
	root.add_child(home)
	home.show_cabin()
	await process_frame

	# Switch to 四平路 (has rich stock & demand) and seed locker items including y>=3 safe remap test
	home.state.station = "四平路"
	home.state.account = 200.0
	home.state.debt = 0.0
	home.state.add_supply("water", "locker")
	home.state.add_supply("meds", "locker")
	# Place an item explicitly at y=4 (beyond 12x3 visual rows) to verify safe display remap without data loss
	var deep_entry: Dictionary = home.state.make_entry("ration", Vector2i(0, 4), false)
	home.state.locker.append(deep_entry)
	var deep_id := int(deep_entry.id)

	var hotspot = home.home_backdrop.get_node("Carriage/Trade")
	await _click_vp_direct(hotspot)
	await process_frame
	await process_frame

	check(home.screen == "trade" and home.view.scene_file_path == "res://scenes/commerce/trade.tscn", "window hotspot opens PSD trade scene")
	var trade = home.view
	var r: Control = trade.get_node("ViewportContainer/Viewport/Root3840")

	# Verify core PSD layers exist & demand list populated
	var demand_list: VBoxContainer = r.get_node("DemandScroll/DemandList")
	check(demand_list.get_child_count() >= 4, "demand list shows current station acquisitions")
	var buy_tray: Control = r.get_node("TrayLayer/BuyTray")
	var sell_tray: Control = r.get_node("TrayLayer/SellTray")
	var bell_btn: TextureButton = r.get_node("TradeBellGroup/BellBtn")
	check(r.get_node("LockerClip/LockerGridBg").get_child_count() == 84, "locker displays full scrollable 12x7 = 84 grid cells")

	# Verify y>=3 item is rendered at its true cell inside scrollable 12x7 locker
	var deep_card: Control = r.get_node("LockerClip/LockerItemsLayer").get_node_or_null("Locker_%d" % deep_id)
	check(deep_card != null and deep_card.position.y >= 540.0 and deep_card.position.y < 1260.0, "locker item with y>=3 renders inside full 12x7 scrollable grid")

	# Verify hover selection box on buy side (red) and sell side (blue)
	var shop_water: Control = r.get_node("ShopScroll/ShopContent/ShopItemsLayer").get_node_or_null("Shop_water")
	var locker_meds_id := _locker_id(home.state, "meds")
	var locker_meds: Control = r.get_node("LockerClip/LockerItemsLayer").get_node_or_null("Locker_%d" % locker_meds_id)
	check(shop_water != null and locker_meds != null, "shop and locker item cards rendered")

	trade.on_item_hover(locker_meds, true)
	await process_frame
	var sell_sel: ColorRect = r.get_node("LockerClip/LockerSelectionLayer/SellSelectionBox")
	check(sell_sel.visible and r.get_node("LockerHoverCaption").visible, "hovering sellable locker item shows blue selection and caption")

	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("shop_hover_sell.png"))

	trade.on_item_hover(locker_meds, false)
	trade.on_item_hover(shop_water, true)
	await process_frame
	var buy_sel: ColorRect = r.get_node("ShopScroll/ShopContent/ShopSelectionLayer/BuySelectionBox")
	check(buy_sel.visible, "hovering purchasable shop item shows red selection box")
	trade.on_item_hover(shop_water, false)

	# Test atomic preview validation: empty trays rejected
	var empty_quote: Dictionary = home.state.preview_container_trade([], [], "locker")
	check(not empty_quote.problem.is_empty(), "empty trade rejected")

	# Drag shop water into BuyTray & drag locker meds into SellTray
	await _drag_vp(shop_water, buy_tray)
	check(trade._buy_queue == ["water"], "dragging shop item queues it in buy tray")
	# Re-fetch locker_meds since refresh() rebuilt the item nodes
	locker_meds = r.get_node("LockerClip/LockerItemsLayer").get_node_or_null("Locker_%d" % locker_meds_id)
	check(locker_meds != null, "locker meds still rendered after buy drag refresh")
	await _drag_vp(locker_meds, sell_tray)
	check(trade._sell_queue == [locker_meds_id], "dragging locker item queues it in sell tray")

	# Capture screenshot with items queued on both trays
	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(capture_dir.path_join("shop_both_trays.png"))

	# Test clicking tray chip withdraws buy item, then re-queue for real trade
	var buy_chip: Button = buy_tray.get_node("QueuedItems/BuyChip_0")
	await _click_vp(buy_chip)
	check(trade._buy_queue.is_empty(), "clicking queued buy chip withdraws item")
	trade.queue_buy("water")
	await process_frame

	await _click_vp(r.get_node("Nameboxes/BagTab"))
	check(trade._sell_source == "bag" and trade._sell_queue == [locker_meds_id], "bag tab keeps queued locker sale")
	var battery_id := int(home.state.entry_at("bag", Vector2i.ZERO).id)
	var card := r.get_node("LockerClip/LockerItemsLayer/Locker_%d" % battery_id) as Control
	await _drag_vp(card, sell_tray)
	check(trade._sell_queue == [locker_meds_id, battery_id], "battery from bag joins mixed tray")
	await _click_vp(r.get_node("Nameboxes/LockerTab"))
	check(trade._sell_source == "locker", "return to locker")
	# Check sell/buy preview totals and commit via Bell click + Tween animation
	var quote: Dictionary = home.state.preview_container_trade(trade._buy_queue, trade._sell_queue, "locker")
	check(quote.problem.is_empty(), "bidirectional preview succeeds: " + str(quote.problem))
	var acc_before: float = home.state.account
	var buy_origin_y: float = buy_tray.position.y
	var sell_origin_y: float = sell_tray.position.y
	var locker_water_before: int = 0
	for e in home.state.locker:
		if e.kind == "water":
			locker_water_before += 1

	await _click_vp(bell_btn)
	await create_timer(0.16).timeout
	check(trade.is_animating(), "clicking bell starts push tween animation")
	check(buy_tray.position.y > buy_origin_y and sell_tray.position.y < sell_origin_y, "buy tray slides down and sell tray slides up")

	await create_timer(0.65).timeout
	check(not trade.is_animating(), "trade tween finishes and unlocks UI")
	check(is_equal_approx(buy_tray.position.y, buy_origin_y) and is_equal_approx(sell_tray.position.y, sell_origin_y), "both trays reset to origin after commit")
	check(trade._buy_queue.is_empty() and trade._sell_queue.is_empty(), "queues cleared after commit")
	check(home.state.find_entry("locker", locker_meds_id).is_empty(), "sold item removed from state.locker")
	check(home.state.find_entry("bag", battery_id).is_empty(), "sale removes bag battery")
	var locker_water_after: int = 0
	for e in home.state.locker:
		if e.kind == "water":
			locker_water_after += 1
	check(locker_water_after == locker_water_before + 1, "bought item stored directly into state.locker")
	check(is_equal_approx(home.state.account, acc_before + float(quote.net_delta)), "account updated by exact net delta")

	# Clicking return button goes back to cabin
	var ret_btn: TextureButton = r.get_node("ReturnBtn")
	await _click_vp(ret_btn)
	check(home.screen == "cabin", "return button returns to cabin")
	await check_cell_icons(home)

	home.queue_free()
	await process_frame
	print("COMMERCE_FLOW: %d checks, %d failures" % [checks, failures])
	if failures == 0:
		print("COMMERCE_FLOW_OK")
	quit(1 if failures else 0)


func _click_vp_direct(node: Control) -> void:
	await process_frame
	var at := node.get_global_rect().get_center()
	_button(at, true)
	_button(at, false)
	await process_frame
