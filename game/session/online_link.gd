class_name OnlineLink
extends RefCounted
## The online part of a match screen (brief 015; moved out of main.gd in
## brief 018): ties the NetMatch to the session and the NetPanel (asks,
## answers, notices, pauses) and rebuilds the screen on a client resync.

var net: NetMatch
var _session: Session
var _panel: NetPanel
## The match screen (main.gd), for a full refresh and its replacement.
var _screen: Node
var _refresh: Callable
var _attached: bool = false


func _init(p_net: NetMatch, p_session: Session, p_panel: NetPanel, p_screen: Node, p_refresh: Callable) -> void:
	net = p_net
	_session = p_session
	_panel = p_panel
	_screen = p_screen
	_refresh = p_refresh


func attach(start_notice: String) -> void:
	var me: int = net.local_player
	_session.local_player = me
	_session.hud.local_player = me
	_session.match_hud.local_player = me
	_session.sender.attach(net)
	_panel.setup("Online: you are %s (%s)." % [UiStyle.player_bb(me), "host" if net.is_host() else "joined"], net.is_host())
	_panel.answered.connect(net.answer)
	net.asked.connect(_on_asked)
	net.answered.connect(_on_answered)
	net.started.connect(_on_started)
	net.paused_changed.connect(_on_paused)
	net.status.connect(_panel.show_notice)
	_attached = true
	if start_notice != "":
		_panel.show_notice(start_notice)


func detach() -> void:
	if not _attached:
		return
	_attached = false
	_session.sender.detach()
	_panel.answered.disconnect(net.answer)
	net.asked.disconnect(_on_asked)
	net.answered.disconnect(_on_answered)
	net.started.disconnect(_on_started)
	net.paused_changed.disconnect(_on_paused)
	net.status.disconnect(_panel.show_notice)


func _on_asked(_kind: String, text: String) -> void:
	_panel.show_ask(text)


func _on_answered(accepted: bool) -> void:
	_session.message("Your opponent %s." % ("accepted" if accepted else "declined"))


## The match was set up again: on the host a rejoin (its state is the same);
## on a client a rejoin or a resync, so the screen is built anew from it.
func _on_started(notice: String) -> void:
	if net.is_host():
		_panel.show_notice(notice)
		_refresh.call()
		return
	detach()
	var next: Node = load(StartScreen.MAIN_SCENE).instantiate()
	next.set("net", net)
	next.set("start_notice", notice if notice != "" else "Reconnected: the game goes on.")
	var tree: SceneTree = _screen.get_tree()
	tree.root.add_child(next)
	tree.current_scene = next
	_screen.queue_free()


func _on_paused(paused: bool, text: String) -> void:
	_panel.show_notice(Session.bad(text) if paused else "Connection back: play on.")
	_session.message(Session.bad(text) if paused else "")
