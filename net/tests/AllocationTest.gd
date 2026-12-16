extends SceneTree
## Run from the project folder with
## godot --headless --script res://net/tests/AllocationTest.gd
##
## A breadth-first traversal enumerates every reachable position in each act.
## Reconstructing the board from its move history keeps this test independent
## from the model's internal storage. Returns a nonzero exit status on failure.

const Board := preload("res://net/Allocation.gd")
const EMPTY := 0
const HOLDING := 1
const DONE := 2

var errors := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		printerr("FAIL ",message)
		errors += 1

func snapshot(board: Board) -> Array:
	var state: Array = []
	for i in board.count:
		if board.finished(i):
			state.append(DONE)
		elif board.holds(i)!=-1:
			state.append(HOLDING)
		else:
			state.append(EMPTY)
	return state

func replay(act: int, moves: Array) -> Board:
	var board := Board.new()
	board.setup(act)
	for i in moves:
		board.interact(i)
	return board

func test(act: int) -> void:
	var count := act+1
	var seen: Dictionary = {}
	var queue: Array = [[]]
	var transitions := 0
	var deadlocks := 0
	var goals := 0
	var max_hints := 0
	while not queue.is_empty():
		var moves: Array = queue.pop_front()
		var board := replay(act,moves)
		var state := snapshot(board)
		if seen.has(state):
			continue
		seen[state] = moves
		var prefix := "act %d, moves %s, state %s " % [act,moves,state]
		check(board.count==count,prefix+"count")
		# In this particular ring topology each process needs the next lock.
		# The only possible cycle has every process holding its first lock.
		var loop := range(count) if state.count(HOLDING)==count else []
		check(board.cycle()==loop,prefix+"cycle")
		check(board.cleared()==(state.count(DONE)==count),prefix+"cleared")
		check(board.owner(-1)==-1 and board.owner(count)==-1,prefix+"invalid owner")
		if not loop.is_empty():
			deadlocks += 1
		if board.cleared():
			goals += 1

		for i in count:
			transitions += 1
			var held := i if state[i]==HOLDING else -1
			var requested: int = -1 if state[i]==DONE else (i+state[i])%count
			check(board.holds(i)==held and board.owner(i)==held,prefix+"ownership %d" % i)
			check(board.needs(i)==requested,prefix+"request %d" % i)
			var after := state.duplicate()
			var expected: String
			if state[i]==DONE:
				expected = "done"
			elif not loop.is_empty():
				expected = "rollback"
				after[i] = EMPTY
			elif state[requested]==HOLDING:
				expected = "blocked"
			elif state[i]==EMPTY:
				expected = "granted"
				after[i] = HOLDING
			else:
				expected = "released"
				after[i] = DONE
			var other := replay(act,moves)
			var result := other.interact(i)
			check(result==expected,prefix+"move %d expected %s got %s" % [i,expected,result])
			check(snapshot(other)==after,prefix+"expected %s got %s" % [after,snapshot(other)])
			queue.append(moves+[i])

		# Every hint sequence must terminate, without creating a new cycle.
		var steps := 0
		while not board.cleared() and steps<6:
			steps += 1
			var next := board.hint()
			check(next>=0 and next<count,prefix+"bad hint")
			var action := board.interact(next)
			check(action in ["released","granted","rollback"],prefix+"useless hint")
			check(board.cycle().is_empty(),prefix+"hint led to a cycle")
		max_hints = maxi(steps,max_hints)
		check(board.cleared() and board.hint()==-1,prefix+"hint failed to terminate")

	check(deadlocks==1 and goals==1,"expected one cycle and one goal for each act")
	check(seen.size()==(8 if act==1 else 17),"unexpected state count")
	check(transitions==(16 if act==1 else 51),"unexpected transition count")
	check(max_hints<=5,"a state needs too many hints")
	print("Act %d | %d states | %d transitions | longest hint sequence %d" % [act,seen.size(),transitions,max_hints])

func _init() -> void:
	test(1)
	test(2)
	var board := replay(1,[1])
	board.setup(2)
	check(snapshot(board)==[HOLDING,HOLDING,EMPTY],"act 2 reset")
	board.setup(1)
	check(snapshot(board)==[HOLDING,HOLDING],"act 1 reset")
	print("Errors ",errors)
	quit(1 if errors else 0)
