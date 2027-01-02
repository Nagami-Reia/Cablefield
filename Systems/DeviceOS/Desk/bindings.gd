extends RefCounted

var slots: Dictionary

func _init():
	var path = get_script().resource_path.get_base_dir().path_join("bindings.json")
	slots = JSON.parse_string(FileAccess.get_file_as_string(path))

func valid(rows, screens := true, previous := {}) -> bool:
	if not rows is Array or rows.size() != slots.size():
		return false
	var seen := {}
	var stamp = null
	for s in rows:
		if not s is Dictionary:
			return false
		var id = s.get("instance_id")
		if not slots.has(id) or seen.has(id):
			return false
		seen[id] = true
		var slot = slots[id]
		var model = s.get("model_id")
		if not slot.models.has(model) or s.get("pixels") != slot.models[model]:
			return false
		if s.has("desktop") and (slot.os!="macOS" or s.desktop.get("model_id")!=model or s.desktop.get("family")!="mac"):
			return false
		for field in ["kind","role","os","mount"]:
			if s.get(field) != slot[field]:
				return false
		if previous.has(slot.role) and previous[slot.role].get("model_id") != model:
			return false
		if not s.has("sim_time_us") or (stamp != null and stamp != s.sim_time_us):
			return false
		stamp = s.sim_time_us
		if not s.get("applications") is Array:
			return false
		if screens:
			if not s.get("windows") is Dictionary or not s.get("cores") is Dictionary or not s.get("apps") is Array:
				return false
			if not s.get("size") is Array or s["size"].size()!=2 or s["size"][0]<=0 or s["size"][1]<=0:
				return false
			if s.windows.size()!=s.applications.size() or s.cores.size()!=s.applications.size():
				return false
		var owners := {}
		var apps := {}
		for app in s.applications:
			if not app is Dictionary:
				return false
			var key = app.get("app_id")
			var uid = app.get("instance_id")
			if not uid is String or not uid.begins_with(id+"/") or owners.has(uid) or apps.has(key):
				return false
			if screens and (s.windows.get(key,{}).get("viewport_id")!=uid or s.cores.get(key,{}).get("viewport_id")!=uid):
				return false
			owners[uid] = true
			apps[key] = true
		if s.get("active_app")!=null and not apps.has(s.active_app):
			return false
	return true

func valid_roles(payload,previous) -> bool:
	var rows := []
	for id in slots:
		var s = payload.get(slots[id].role)
		if not s is Dictionary or s.get("instance_id")!=id:
			return false
		rows.append(s)
	return valid(rows,false,previous)
