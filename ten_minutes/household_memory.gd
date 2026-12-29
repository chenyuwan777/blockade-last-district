extends RefCounted
## An observer must see the same action for several frames before responding.
## Evidence is local to that parent. Looking away interrupts the observation.
var noticed: Dictionary = {}
var exposure: Dictionary = {}
var habits: Dictionary = {}

func reset() -> void:
	noticed.clear()
	exposure.clear()
	habits.clear()

func witness(parent: String, event: String, visible: bool, delta: float, threshold: float) -> bool:
	var key:=parent + "/" + event
	if noticed.has(key):
		return false
	if not visible:
		exposure.erase(key)
		return false
	exposure[key] = float(exposure.get(key,0.0)) + delta
	if float(exposure[key]) < threshold:
		return false
	noticed[key] = true
	exposure.erase(key)
	return true

func remember(parent: String, detail: String) -> void:
	habits[parent+"/"+detail] = true

func knows(parent: String, detail: String) -> bool:
	return habits.has(parent+"/"+detail)
