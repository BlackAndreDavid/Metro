extends RefCounted

const EVENTS = {
	"ui_hover": {
		"name": "悬停",
		"category": "界面与转场",
		"priority": "P1",
		"bus": "UI",
		"db": -24,
		"cooldown": 118,
		"files": [
			"res://assets/audio/ui/ui_hover.wav",
			"res://assets/audio/ui/ui_hover_2.wav",
			"res://assets/audio/ui/ui_hover_3.wav"
		],
		"lengths": [
			0.064,
			0.065,
			0.065
		]
	},
	"ui_click": {
		"name": "点击",
		"category": "界面与转场",
		"priority": "P0",
		"bus": "UI",
		"db": -15,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/ui_click.wav",
			"res://assets/audio/ui/ui_click_2.wav",
			"res://assets/audio/ui/ui_click_3.wav"
		],
		"lengths": [
			0.101,
			0.1,
			0.104
		]
	},
	"ui_close": {
		"name": "关闭",
		"category": "界面与转场",
		"priority": "P1",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/ui_close.wav"
		],
		"lengths": [
			0.18
		]
	},
	"ui_error": {
		"name": "操作失败",
		"category": "界面与转场",
		"priority": "P0",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/ui_error.wav"
		],
		"lengths": [
			0.264
		]
	},
	"ui_panel_open": {
		"name": "面板展开",
		"category": "界面与转场",
		"priority": "P1",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/ui_panel_open.wav"
		],
		"lengths": [
			0.23
		]
	},
	"ui_slider_tick": {
		"name": "音量刻度",
		"category": "界面与转场",
		"priority": "P2",
		"bus": "UI",
		"db": -24,
		"cooldown": 80,
		"files": [
			"res://assets/audio/ui/ui_slider_tick.wav"
		],
		"lengths": [
			0.065
		]
	},
	"scene_transition": {
		"name": "转场",
		"category": "界面与转场",
		"priority": "P2",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/scene_transition.wav"
		],
		"lengths": [
			0.679
		]
	},
	"terminal_boot": {
		"name": "终端启动",
		"category": "界面与转场",
		"priority": "P1",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/terminal_boot.wav"
		],
		"lengths": [
			0.62
		]
	},
	"save_create": {
		"name": "新建存档",
		"category": "界面与转场",
		"priority": "P2",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/save_create.wav"
		],
		"lengths": [
			0.297
		]
	},
	"save_delete": {
		"name": "删除存档",
		"category": "界面与转场",
		"priority": "P2",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ui/save_delete.wav"
		],
		"lengths": [
			0.286
		]
	},
	"cabin_step_loop": {
		"name": "车厢脚步",
		"category": "车厢与物品",
		"priority": "P1",
		"bus": "SFX",
		"db": -16,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/cabin_step_loop.wav"
		],
		"lengths": [
			1.72
		]
	},
	"hotspot_hover": {
		"name": "热点高亮",
		"category": "车厢与物品",
		"priority": "P2",
		"bus": "SFX",
		"db": -24,
		"cooldown": 160,
		"files": [
			"res://assets/audio/cabin/hotspot_hover.wav"
		],
		"lengths": [
			0.064
		]
	},
	"hotspot_interact": {
		"name": "热点交互",
		"category": "车厢与物品",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/hotspot_interact.wav"
		],
		"lengths": [
			0.101
		]
	},
	"bag_open": {
		"name": "打开背包",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/bag_open.wav"
		],
		"lengths": [
			0.615
		]
	},
	"bag_close": {
		"name": "合上背包",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/bag_close.wav"
		],
		"lengths": [
			0.521
		]
	},
	"locker_open": {
		"name": "打开储物柜",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/locker_open.wav"
		],
		"lengths": [
			0.642
		]
	},
	"locker_close": {
		"name": "合上储物柜",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/locker_close.wav"
		],
		"lengths": [
			0.75
		]
	},
	"item_pickup_ui": {
		"name": "拿起物品",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/item_pickup_ui.wav",
			"res://assets/audio/cabin/item_pickup_ui_2.wav",
			"res://assets/audio/cabin/item_pickup_ui_3.wav"
		],
		"lengths": [
			0.255,
			0.24,
			0.272
		]
	},
	"item_place_ui": {
		"name": "放置物品",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/item_place_ui.wav",
			"res://assets/audio/cabin/item_place_ui_2.wav",
			"res://assets/audio/cabin/item_place_ui_3.wav"
		],
		"lengths": [
			0.187,
			0.199,
			0.175
		]
	},
	"item_rotate": {
		"name": "旋转物品",
		"category": "车厢与物品",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/item_rotate.wav"
		],
		"lengths": [
			0.255
		]
	},
	"item_sort": {
		"name": "一键整理",
		"category": "车厢与物品",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/item_sort.wav"
		],
		"lengths": [
			0.347
		]
	},
	"charge_car": {
		"name": "车辆充电",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/charge_car.wav"
		],
		"lengths": [
			0.86
		]
	},
	"charge_battery": {
		"name": "电池充满",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/charge_battery.wav"
		],
		"lengths": [
			0.6
		]
	},
	"rest_sleep": {
		"name": "睡眠存档",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/rest_sleep.wav"
		],
		"lengths": [
			1.745
		]
	},
	"game_over": {
		"name": "游戏结束",
		"category": "车厢与物品",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/cabin/game_over.wav"
		],
		"lengths": [
			2.592
		]
	},
	"pc_icon_open": {
		"name": "桌面窗口",
		"category": "终端与线路",
		"priority": "P1",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/terminal/pc_icon_open.wav"
		],
		"lengths": [
			0.229
		]
	},
	"pc_checkbox": {
		"name": "待办勾选",
		"category": "终端与线路",
		"priority": "P2",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/terminal/pc_checkbox.wav"
		],
		"lengths": [
			0.102
		]
	},
	"pc_message_select": {
		"name": "查看消息",
		"category": "终端与线路",
		"priority": "P2",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/terminal/pc_message_select.wav"
		],
		"lengths": [
			0.229
		]
	},
	"map_station_select": {
		"name": "选择站点",
		"category": "终端与线路",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/terminal/map_station_select.wav"
		],
		"lengths": [
			0.229
		]
	},
	"train_travel": {
		"name": "列车行驶",
		"category": "终端与线路",
		"priority": "P0",
		"bus": "SFX",
		"db": -10,
		"cooldown": 48,
		"files": [
			"res://assets/audio/terminal/train_travel.wav"
		],
		"lengths": [
			2.5
		]
	},
	"news_open": {
		"name": "新闻展开",
		"category": "终端与线路",
		"priority": "P2",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/terminal/news_open.wav"
		],
		"lengths": [
			0.314
		]
	},
	"skill_enroll": {
		"name": "课程解锁",
		"category": "终端与线路",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/terminal/skill_enroll.wav"
		],
		"lengths": [
			0.6
		]
	},
	"trade_tray_add": {
		"name": "上托盘",
		"category": "交易",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/trade/trade_tray_add.wav",
			"res://assets/audio/trade/trade_tray_add_2.wav",
			"res://assets/audio/trade/trade_tray_add_3.wav"
		],
		"lengths": [
			0.383,
			0.383,
			0.383
		]
	},
	"trade_tray_remove": {
		"name": "从托盘拿回",
		"category": "交易",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/trade/trade_tray_remove.wav"
		],
		"lengths": [
			0.255
		]
	},
	"trade_bell": {
		"name": "服务铃",
		"category": "交易",
		"priority": "P0",
		"bus": "SFX",
		"db": -8,
		"cooldown": 48,
		"files": [
			"res://assets/audio/trade/trade_bell.wav"
		],
		"lengths": [
			1.237
		]
	},
	"trade_tray_slide": {
		"name": "托盘滑轨",
		"category": "交易",
		"priority": "P1",
		"bus": "SFX",
		"db": -17,
		"cooldown": 48,
		"files": [
			"res://assets/audio/trade/trade_tray_slide.wav"
		],
		"lengths": [
			0.259
		]
	},
	"trade_complete": {
		"name": "交易完成",
		"category": "交易",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/trade/trade_complete.wav"
		],
		"lengths": [
			0.48
		]
	},
	"trade_fail": {
		"name": "交易失败",
		"category": "交易",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/trade/trade_fail.wav"
		],
		"lengths": [
			0.346
		]
	},
	"suit_toggle": {
		"name": "防护服",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/suit_toggle.wav"
		],
		"lengths": [
			0.525
		]
	},
	"depart_start": {
		"name": "出站",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/depart_start.wav"
		],
		"lengths": [
			1.036
		]
	},
	"step_walk": {
		"name": "行走",
		"category": "探索",
		"priority": "已有",
		"bus": "SFX",
		"db": -11.499,
		"cooldown": 48,
		"files": [
			"res://assets/audio/footsteps/walk_loop.wav"
		],
		"lengths": [
			1.6
		]
	},
	"step_run": {
		"name": "奔跑",
		"category": "探索",
		"priority": "已有",
		"bus": "SFX",
		"db": -10.062,
		"cooldown": 48,
		"files": [
			"res://assets/audio/footsteps/run_loop.wav"
		],
		"lengths": [
			0.96
		]
	},
	"flashlight_toggle": {
		"name": "手电开关",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/flashlight_toggle.wav",
			"res://assets/audio/exploration/flashlight_toggle_2.wav",
			"res://assets/audio/exploration/flashlight_toggle_3.wav"
		],
		"lengths": [
			0.112,
			0.112,
			0.112
		]
	},
	"flashlight_empty": {
		"name": "电量耗尽",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/flashlight_empty.wav"
		],
		"lengths": [
			0.352
		]
	},
	"battery_swap": {
		"name": "更换电池",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/battery_swap.wav"
		],
		"lengths": [
			0.478
		]
	},
	"pickup_world": {
		"name": "拾取物资",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 94,
		"files": [
			"res://assets/audio/exploration/pickup_world.wav",
			"res://assets/audio/exploration/pickup_world_2.wav",
			"res://assets/audio/exploration/pickup_world_3.wav"
		],
		"lengths": [
			0.255,
			0.24,
			0.245
		]
	},
	"active_item_use": {
		"name": "使用道具",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/active_item_use.wav"
		],
		"lengths": [
			0.255
		]
	},
	"door_building": {
		"name": "建筑门",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/door_building.wav"
		],
		"lengths": [
			0.957
		]
	},
	"street_transition": {
		"name": "街道切换",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/street_transition.wav"
		],
		"lengths": [
			0.439
		]
	},
	"garage_door": {
		"name": "车库门",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/garage_door.wav"
		],
		"lengths": [
			2.023
		]
	},
	"cabinet_open": {
		"name": "搜索柜子",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/cabinet_open.wav"
		],
		"lengths": [
			0.573
		]
	},
	"vehicle_open": {
		"name": "检查车辆",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/vehicle_open.wav"
		],
		"lengths": [
			1.184
		]
	},
	"vehicle_salvage": {
		"name": "拆卸零件",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/vehicle_salvage.wav"
		],
		"lengths": [
			1.014
		]
	},
	"enemy_alert": {
		"name": "敌人警觉",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -15,
		"cooldown": 300,
		"files": [
			"res://assets/audio/exploration/enemy_alert.wav"
		],
		"lengths": [
			0.319
		]
	},
	"enemy_pounce": {
		"name": "扑击",
		"category": "探索",
		"priority": "P1",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/enemy_pounce.wav"
		],
		"lengths": [
			0.32
		]
	},
	"player_hit": {
		"name": "受击",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/player_hit.wav"
		],
		"lengths": [
			0.577
		]
	},
	"countdown_tick": {
		"name": "倒计时",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -18,
		"cooldown": 650,
		"files": [
			"res://assets/audio/exploration/countdown_tick.wav"
		],
		"lengths": [
			0.082
		]
	},
	"extract_confirm": {
		"name": "撤离",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/extract_confirm.wav"
		],
		"lengths": [
			0.68
		]
	},
	"trip_timeout": {
		"name": "超时",
		"category": "探索",
		"priority": "P0",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/trip_timeout.wav"
		],
		"lengths": [
			1.872
		]
	},
	"stamina_exhaust": {
		"name": "体力耗尽",
		"category": "探索",
		"priority": "P2",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/exploration/stamina_exhaust.wav"
		],
		"lengths": [
			0.829
		]
	},
	"dialogue_blip": {
		"name": "对话逐字",
		"category": "对话",
		"priority": "P1",
		"bus": "UI",
		"db": -28,
		"cooldown": 78,
		"files": [
			"res://assets/audio/dialogue/dialogue_blip.wav",
			"res://assets/audio/dialogue/dialogue_blip_2.wav",
			"res://assets/audio/dialogue/dialogue_blip_3.wav"
		],
		"lengths": [
			0.064,
			0.065,
			0.064
		]
	},
	"dialogue_advance": {
		"name": "推进对话",
		"category": "对话",
		"priority": "P1",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/dialogue/dialogue_advance.wav",
			"res://assets/audio/dialogue/dialogue_advance_2.wav",
			"res://assets/audio/dialogue/dialogue_advance_3.wav"
		],
		"lengths": [
			0.329,
			0.349,
			0.308
		]
	},
	"dialogue_choice": {
		"name": "选择分支",
		"category": "对话",
		"priority": "P1",
		"bus": "UI",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/dialogue/dialogue_choice.wav"
		],
		"lengths": [
			0.229
		]
	},
	"build_hold_loop": {
		"name": "长按蓄力",
		"category": "装修",
		"priority": "P2",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/construction/build_hold_loop.wav"
		],
		"lengths": [
			0.5
		]
	},
	"furniture_place": {
		"name": "放置家具",
		"category": "装修",
		"priority": "P2",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/construction/furniture_place.wav"
		],
		"lengths": [
			0.959
		]
	},
	"furniture_store": {
		"name": "收纳家具",
		"category": "装修",
		"priority": "P2",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/construction/furniture_store.wav"
		],
		"lengths": [
			0.803
		]
	},
	"furniture_dismantle": {
		"name": "分解家具",
		"category": "装修",
		"priority": "P2",
		"bus": "SFX",
		"db": -11,
		"cooldown": 48,
		"files": [
			"res://assets/audio/construction/furniture_dismantle.wav"
		],
		"lengths": [
			0.833
		]
	},
	"amb_cabin": {
		"name": "车厢",
		"category": "环境",
		"priority": "P2",
		"bus": "Ambience",
		"db": -21,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ambience/amb_cabin.ogg"
		],
		"lengths": [
			60.0
		]
	},
	"amb_street": {
		"name": "街道",
		"category": "环境",
		"priority": "P2",
		"bus": "Ambience",
		"db": -20,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ambience/amb_street.ogg"
		],
		"lengths": [
			90.0
		]
	},
	"amb_interior": {
		"name": "建筑内部",
		"category": "环境",
		"priority": "P2",
		"bus": "Ambience",
		"db": -25,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ambience/amb_interior.ogg"
		],
		"lengths": [
			60.0
		]
	},
	"amb_garage": {
		"name": "车库",
		"category": "环境",
		"priority": "P2",
		"bus": "Ambience",
		"db": -17,
		"cooldown": 48,
		"files": [
			"res://assets/audio/ambience/amb_garage.ogg"
		],
		"lengths": [
			90.0
		]
	}
}
