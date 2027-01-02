extends RefCounted

static func frame(payload):
	var slots = preload("res://systems/DeviceOS/Desk/bindings.gd").new().slots
	var models = {"d1":"air","d2":"mini","d3":"pro16"}
	for id in slots:
		var slot = slots[id]
		var row = payload.get(slot.role,{})
		row.merge({"instance_id":id,"model_id":models[id],"pixels":slot.models[models[id]],
			"kind":slot.kind,"os":slot.os,"role":slot.role,"mount":slot.mount,
			"sim_time_us":payload.laptop.get("sim_time_us",0),"applications":[]})
		payload[slot.role] = row
	return payload
