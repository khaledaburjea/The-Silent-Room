extends RefCounted
## Each process i requests lock i, then lock (i + 1) modulo count.
## Locks are exclusive. Work commits and releases both locks atomically.
## Only a process in a wait cycle may be rolled back to its checkpoint.

const READY := 0
const HOLDING := 1
const FINISHED := 2
const NONE := -1

var count: int = 0
var _state := PackedInt32Array()


func setup(act: int) -> void:
	# A pair is already deadlocked. In the next act C is still free.
	if act == 1:
		_state = PackedInt32Array([HOLDING, HOLDING])
	else:
		_state = PackedInt32Array([HOLDING, HOLDING, READY])
	count = _state.size()


func holds(i: int) -> int:
	return i if i >= 0 and i < count and _state[i] == HOLDING else NONE


func needs(i: int) -> int:
	if i < 0 or i >= count or finished(i):
		return NONE
	return (i + _state[i]) % count


func owner(resource: int) -> int:
	# Only the first lock in a pair can remain held between moves.
	return holds(resource)


func finished(i: int) -> bool:
	return i >= 0 and i < count and _state[i] == FINISHED


func cycle() -> Array:
	# Follow each wait-for edge to its owner. A repeated process closes
	# a loop. Exclude any processes merely waiting outside that loop.
	for start in range(count):
		var path: Array = []
		var cursor := start
		while cursor != NONE:
			var seen := path.find(cursor)
			if seen != -1:
				var loop := path.slice(seen)
				loop.sort()
				return loop
			path.append(cursor)
			cursor = owner(needs(cursor))
	return []


func interact(i: int) -> String:
	if i < 0 or i >= count:
		return "blocked"
	if finished(i):
		return "done"
	if owner(needs(i)) != NONE:
		if cycle().has(i):
			_state[i] = READY
			return "rollback"
		return "blocked"
	_state[i] += 1
	return "released" if finished(i) else "granted"


func cleared() -> bool:
	return count > 0 and _state.count(FINISHED) == count


func hint() -> int:
	# Finish runnable work first. A fresh lock can otherwise close a cycle.
	var ready := NONE
	for i in range(count):
		if finished(i) or owner(needs(i)) != NONE:
			continue
		if holds(i) != NONE:
			return i
		if ready == NONE or owner((i + 1) % count) == NONE:
			ready = i
	if ready != NONE:
		return ready
	var loop := cycle()
	return loop[0] if not loop.is_empty() else NONE
