extends ScrollContainer
## Vertical scrolling that works with a finger on top of any content.
## Controls normally swallow touches (cards, panels, buttons), which stopped swipes from reaching
## the scroller, so every descendant is told to pass them upwards.

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_deadzone = 14

func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_added):
		get_tree().node_added.connect(_added)
	_open.call_deferred(self)

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_added)

func _added(n: Node) -> void:
	if is_ancestor_of(n):
		_open.call_deferred(n)

func _open(n: Variant) -> void:
	if not is_instance_valid(n):
		return
	if n != self and n is Control and n.mouse_filter == Control.MOUSE_FILTER_STOP and not (n is Range or n is LineEdit):
		n.mouse_filter = Control.MOUSE_FILTER_PASS
	for c in n.get_children():
		_open(c)
