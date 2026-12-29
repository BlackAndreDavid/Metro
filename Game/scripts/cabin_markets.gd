extends RefCounted
## Quote entries contain the base price in kWh and the per-station daily limit.

const ESSENTIALS := {"aaa": [12.0, 5], "water": [6.0, 3], "ration": [8.0, 3]}
const BATTERY_BUYBACK := {"aaa": [8.0, 5]}
const SUIT_CELL_STOCK := [30.0, 4]
const USED_CELL_BUYBACK := [SUIT_CELL_STOCK[0] * 0.2, SUIT_CELL_STOCK[1]]
const CHARGERS := [
	"邮电新村", "四平路", "海伦路", "江浦路", "大连路", "上海火车站", "汉中路",
	"人民广场", "世纪大道", "西藏南路", "虹桥路", "龙阳路", "龙华中路", "宁国路", "国权路",
]

const PROFILES := {
	"community": {
		"name": "社区供给站",
		"facility": "居民区 · 公共配给",
		"stock": {"book": [32.0, 3], "meds": [80.0, 2]},
		"demand": {"copper": [23.0, 4], "book": [24.0, 3]},
	},
	"workshop": {
		"name": "维修站",
		"facility": "维修间 · 设备修复",
		"stock": {"tools": [52.0, 3]},
		"demand": {
			"copper": [37.0, 4], "circuit": [119.0, 2], "powercore": [218.0, 1],
			"tire": [18.0, 3], "bolts": [8.0, 5], "steel_plate": [36.0, 3],
			"car_battery": [64.0, 2], "engine": [110.0, 1],
		},
	},
	"clinic": {
		"name": "医院物资窗口",
		"facility": "医院 · 医疗配给",
		"stock": {"meds": [118.0, 2]},
		"demand": {"meds": [108.0, 3], "powercore": [227.0, 1]},
	},
	"warehouse": {
		"name": "批发市场",
		"facility": "中转仓 · 批发补给",
		"stock": {"copper": [27.0, 4], "circuit": [82.0, 2], "powercore": [176.0, 1]},
		"demand": {"tools": [76.0, 3], "meds": [90.0, 2]},
	},
	"school": {
		"name": "学校物资站",
		"facility": "学校 · 教材与设备",
		"stock": {"tools": [56.0, 2], "circuit": [92.0, 1]},
		"demand": {"book": [44.0, 3], "relic": [122.0, 1]},
	},
	"central": {
		"name": "中心区商场",
		"facility": "商场 · 零售与寄售",
		"stock": {"book": [41.0, 2], "meds": [119.0, 2], "tools": [79.0, 2], "relic": [105.0, 1]},
		"demand": {"meds": [101.0, 3], "book": [34.0, 2], "circuit": [107.0, 2]},
	},
	"archive": {
		"name": "档案回收处",
		"facility": "图书馆 · 旧物登记",
		"stock": {"book": [37.0, 2]},
		"demand": {"book": [33.0, 2], "relic": [148.0, 2]},
	},
}

const STATION_GROUPS := {
	"workshop": ["四平路", "鲁班路", "宁国路", "杨树浦路", "平凉路", "丹阳路", "芳芯路", "北中路", "向城路"],
	"clinic": ["海伦路", "江浦公园", "蓝村路", "东安路", "杨高中路", "嘉善路", "南浦大桥", "延安西路"],
	"warehouse": ["江浦路", "大连路", "汉中路", "上海火车站", "国际客运中心", "宜山路", "龙阳路", "浦东大道", "西藏南路", "中潭路", "耀华路"],
	"school": ["同济大学", "交通大学", "国权路", "五角场", "抚顺路", "镇坪路", "复旦大学", "江湾体育场"],
	"central": ["人民广场", "南京东路", "南京西路", "大世界", "世纪大道", "陕西南路", "一大会址·新天地", "中山公园", "虹桥路"],
	"archive": ["豫园", "上海图书馆", "中华艺术宫", "天潼路", "老西门", "龙华", "曲阜路"],
}

## Explicit buy/sell profiles for the 8 interactive PSD map stations.
## stock = 站内出售表（玩家可购买）, demand = 站内交易表（玩家可出售）.
## 收购条目为默认报价与本站每日件数上限。手动放置的七件物品按主站原价、副站八折报价。
const STATION_OVERRIDES := {
	"四平路": {
		"name": "四平路生活补给与装备站",
		"facility": "枢纽 · 生活补给与基础装备",
		"stock": {"water": [6.0, 5], "ration": [8.0, 5], "item_1": [20.0, 4], "aaa": [12.0, 6], "flashlight": [25.0, 2], "small_backpack": [20.0, 2], "crowbar": [30.0, 2]},
		"demand": {
			"water": [5.0, 5], "ration": [7.0, 5], "item_1": [16.0, 4], "meds": [72.0, 2], "aaa": [8.0, 5],
			"light_bulbs": [15.0, 4], "laundry_soap": [8.0, 3], "old_blanket": [30.0, 2],
		},
	},
	"抚顺路": {
		"name": "抚顺路补给站",
		"facility": "街区 · 生活补给与基础装备",
		"stock": {"water": [6.0, 5], "ration": [8.0, 5], "item_1": [20.0, 4], "aaa": [12.0, 5], "flashlight": [25.0, 2], "small_backpack": [20.0, 2], "wrench": [35.0, 2]},
		"demand": {
			"water": [5.0, 5], "ration": [7.0, 5], "item_1": [16.0, 4], "meds": [70.0, 2], "aaa": [8.0, 5],
			"light_bulbs": [12.0, 2], "laundry_soap": [10.0, 5], "old_blanket": [24.0, 1],
			"copper": [30.0, 3], "tools": [58.0, 2], "circuit": [90.0, 2],
			"controller": [180.0, 1], "powercore": [190.0, 1],
			"bolts": [8.0, 4], "tire": [18.0, 2], "steel_plate": [36.0, 2],
		},
	},
	"江浦路": {
		"name": "江浦路医疗补给站",
		"facility": "医疗站 · 生活补给与医疗收购",
		"stock": {"water": [6.0, 5], "ration": [8.0, 5], "item_1": [20.0, 4], "aaa": [12.0, 5], "suit_cell": SUIT_CELL_STOCK},
		"demand": {"gauze": [22.0, 6], "dressing_pack": [50.0, 4], "meds": [112.0, 3], "water": [5.0, 4], "ration": [7.0, 4], "aaa": [8.0, 5]},
	},
	"同济大学": {
		"name": "同济大学材料工坊",
		"facility": "学校 · 汽修培训",
		"stock": {"copper": [27.0, 4], "bolts": [8.0, 6], "steel_plate": [36.0, 3], "circuit": [82.0, 2], "tools": [52.0, 3], "wrench": [35.0, 2], "crowbar": [30.0, 2], "flashlight": [25.0, 2]},
		"demand": {
			"copper": [34.0, 4], "bolts": [10.0, 6], "steel_plate": [42.0, 3], "tire": [22.0, 3], "car_battery": [72.0, 2], "engine": [124.0, 1], "circuit": [96.0, 2], "tools": [64.0, 3], "wrench": [40.0, 2],
			"light_bulbs": [12.0, 2], "old_phone": [64.0, 1], "ram_stick": [45.0, 3],
		},
	},
	"国权路": {
		"name": "国权路工程物资站",
		"facility": "中转站 · 材料零件与工具装备",
		"stock": {"copper": [27.0, 4], "bolts": [8.0, 6], "steel_plate": [36.0, 3], "circuit": [82.0, 2], "tools": [52.0, 3], "wrench": [35.0, 2], "crowbar": [30.0, 2], "small_backpack": [20.0, 2]},
		"demand": {"copper": [33.0, 4], "bolts": [9.0, 6], "steel_plate": [40.0, 3], "tire": [21.0, 3], "car_battery": [68.0, 2], "circuit": [92.0, 2], "tools": [62.0, 3], "crowbar": [36.0, 2]},
	},
	"江湾体育场": {
		"name": "江湾体育场工装集散点",
		"facility": "场馆 · 材料装备与口粮集散",
		"stock": {"large_backpack": [50.0, 2], "copper": [27.0, 4], "bolts": [8.0, 5], "steel_plate": [36.0, 3], "tools": [52.0, 2], "wrench": [35.0, 2], "ration": [8.0, 6]},
		"demand": {"copper": [35.0, 4], "bolts": [10.0, 5], "steel_plate": [42.0, 3], "tire": [22.0, 3], "powercore": [205.0, 1], "tools": [65.0, 2], "ration": [11.0, 6]},
	},
	"复旦大学": {
		"name": "复旦大学旧物与通讯站",
		"facility": "高校 · 旧物与车载通讯",
		"stock": {"book": [32.0, 3], "relic": [105.0, 2], "comm_module": [135.0, 2]},
		"demand": {
			"book": [42.0, 3], "relic": [146.0, 2], "circuit": [104.0, 2], "controller": [196.0, 1], "powercore": [210.0, 1], "aaa": [9.0, 5],
			"old_phone": [64.0, 1], "pocket_camera": [80.0, 1], "ram_stick": [36.0, 2], "music_cd": [28.0, 2],
		},
	},
	"五角场": {
		"name": "五角场旧物回收处",
		"facility": "商圈 · 旧物与电子件收购",
		"stock": {"book": [32.0, 3], "relic": [105.0, 2]},
		"demand": {
			"book": [40.0, 3], "relic": [148.0, 2], "circuit": [102.0, 2], "controller": [192.0, 1], "powercore": [206.0, 1], "aaa": [9.0, 5],
			"old_phone": [80.0, 2], "pocket_camera": [100.0, 1], "ram_stick": [36.0, 2], "music_cd": [35.0, 3],
			"old_suit_cell": USED_CELL_BUYBACK,
		},
	},
}

static func profile(station: String) -> Dictionary:
	if STATION_OVERRIDES.has(station):
		return STATION_OVERRIDES[station]
	for group in STATION_GROUPS:
		if station in STATION_GROUPS[group]:
			return PROFILES[group]
	return PROFILES.community

# 同站既卖又收时保留拾荒收购价。基础售价至少高 1 度，再统一应用物品表和每日行情。
static func stock_terms(station: String, kind: String) -> Array:
	var terms: Array = ESSENTIALS.get(kind, []) if ESSENTIALS.has(kind) else profile(station).stock.get(kind, [])
	if terms.is_empty(): return []
	var bid: Array = demand(station).get(kind, [])
	if bid.is_empty(): return terms
	return [maxf(terms[0], bid[0] + 1.0), terms[1]]

static func demand(station: String) -> Dictionary:
	if STATION_OVERRIDES.has(station):
		return STATION_OVERRIDES[station].demand
	return BATTERY_BUYBACK.merged(profile(station).demand)
