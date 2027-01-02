class_name EquipmentDefs
extends RefCounted

## Static definitions for the 6 Prep Shop upgrades between rounds.

static func get_items() -> Array[Dictionary]:
	return [
		{
			"id": "power_bank",
			"name": "大容量充电宝",
			"short_desc": "+25% 续航 / 离线放电减缓",
			"cost": 90,
			"max_level": 3,
			"accent": Color(0.06, 0.73, 0.51),
		},
		{
			"id": "surge_strip",
			"name": "防浪涌排插",
			"short_desc": "异常电压切断，升级缩短恢复等待",
			"cost": 110,
			"max_level": 3,
			"accent": Color(0.96, 0.62, 0.04),
		},
		{
			"id": "wifi_booster",
			"name": "信号增强器",
			"short_desc": "延迟 -30% / 丢包 -30%",
			"cost": 100,
			"max_level": 3,
			"accent": Color(0.0, 0.83, 1.0),
		},
		{
			"id": "cooling_pad",
			"name": "静音散热底座",
			"short_desc": "笔记本降温 +35%",
			"cost": 95,
			"max_level": 3,
			"accent": Color(0.38, 0.65, 0.98),
		},
		{
			"id": "privacy_screen",
			"name": "防窥钢化膜",
			"short_desc": "老师怀疑上涨 -28%",
			"cost": 120,
			"max_level": 2,
			"accent": Color(0.65, 0.55, 0.98),
		},
		{
			"id": "overclock_mod",
			"name": "超频攻击模块",
			"short_desc": "过载冲击伤害 +18 / 分数 +15%",
			"cost": 130,
			"max_level": 2,
			"accent": Color(0.94, 0.27, 0.27),
		},
	]


static func get_item(item_id: String) -> Dictionary:
	for item: Dictionary in get_items():
		if String(item.get("id", "")) == item_id:
			return item
	return {}
