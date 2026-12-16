extends SceneTree
## Integration test. Play with actual input events, including pause, hint, reset,
## both acts, opening the elevator and taking the first of the two endings.
## godot --headless --fixed-fps 15 --script res://tests/StoryTest.gd
var game
var steps:=0
var checked:=false
var paused_once:=false
var started:=false
var ride:=false
var chosen:=false
var reset_done:=false
var clicks=[0,1,0,0,1,0,2,2]
var moves:=0
var t:=0.
var wait:=0.
var last:=""

func _initialize():
	game=preload("res://Main.tscn").instantiate()
	root.add_child(game)

func key(k):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=true
	root.push_input(e)
	e.pressed=false
	root.push_input(e)

func click(p):
	var e=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func check(condition,message):
	if not condition:
		printerr("FAIL ",message)
		quit(1)

func _process(delta):
	steps+=1
	t+=delta
	if steps==4: key(KEY_ENTER)
	if game.stage!=last:
		print("Step %d   %s"%[steps,game.stage])
		last=game.stage
	if game.stage=="room" and game.age>.3:
		if not started:
			started=true
			key(KEY_G)
		elif game.fixed and not ride:
			check(game.loft.open_amount>.99,"Doors did not open")
			ride=true
			key(KEY_G)
	elif game.stage=="kernel":
		var kernel=game.net
		if not checked:
			key(KEY_H)
			check(kernel.hint_pad==0,"Hint missing")
			key(KEY_R)
			check(kernel.stats.resets==1,"Reset failed")
			click(Vector2(537,670))
			check(game.paused,"Pause missing")
			checked=true
			wait=t+.6
		elif not paused_once and t>wait:
			check(kernel.age<.2,"Kernel advanced while paused")
			key(KEY_ESCAPE)
			check(not game.paused,"Resume failed")
			paused_once=true
		elif paused_once and not kernel.solved and kernel.auto_target==-1 and kernel.event_time>1.3 and moves<clicks.size():
			var id:int=clicks[moves]
			click(kernel.TAGS[id])
			moves+=1
	elif game.stage=="choice" and not chosen:
		chosen=true
		key(KEY_1)
	elif game.stage=="finish" and game.age>.83:
		print("Result ",game.stats)
		check(game.chosen==0 and not game.log_read,"Incorrect ending")
		check(game.stats.rollbacks==1 and game.stats.cycles==0 and game.stats.resets==1,"Stats mismatch")
		key(KEY_ENTER)
		check(game.stage=="menu" and not game.fixed and not game.loft.repaired,"Story did not reset")
		print("Story test passed")
		game.score.mode("off")
		reset_done=true
	if reset_done and game.age>1.6: quit()
	if t>90 and not reset_done:
		printerr("Timeout ",game.stage," after ",moves," commands")
		quit(1)
	return false
