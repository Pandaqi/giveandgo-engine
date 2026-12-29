class_name PendingCall
extends RefCounted
## A delayed callback, processed by the game loop so it pauses with the game
## and clears cleanly when a round restarts.

var time_left: float = 0.0
var callback: Callable = Callable()


static func after(delay: float, action: Callable) -> PendingCall:
	var pending := PendingCall.new()
	pending.time_left = maxf(0.0, delay)
	pending.callback = action
	return pending
