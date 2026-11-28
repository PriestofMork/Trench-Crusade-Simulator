class_name ENetTransport
extends NetTransport
## NetTransport over Godot's ENet (ruling 1 of brief 015). Only raw packets
## are used: no RPCs, no scene replication, nothing that could make an
## object from what arrives. Reliable, ordered, on one channel.

## How many joiners ENet itself lets in; the match refuses a second player.
const MAX_CLIENTS: int = 4

var _peer: ENetMultiplayerPeer = null
var _joining: bool = false


func host(port: int) -> String:
	close()
	_peer = ENetMultiplayerPeer.new()
	var error: Error = _peer.create_server(port, MAX_CLIENTS)
	if error != OK:
		_peer = null
		return "Could not open port %d (%s). Is another game using it?" % [port, error_string(error)]
	_wire()
	return ""


func join(address: String, port: int) -> String:
	close()
	_peer = ENetMultiplayerPeer.new()
	var error: Error = _peer.create_client(address, port)
	if error != OK:
		_peer = null
		return "Could not connect to %s:%d (%s)." % [address, port, error_string(error)]
	_joining = true
	_wire()
	return ""


func _wire() -> void:
	_peer.peer_connected.connect(func(id: int) -> void:
		_joining = false
		peer_joined.emit(id)
	)
	_peer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))


func send(peer: int, bytes: PackedByteArray) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.transfer_channel = 0
	_peer.set_target_peer(peer)
	_peer.put_packet(bytes)


func poll() -> void:
	if _peer == null:
		return
	if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		# A failed join or a lost host: nothing to poll until the next join().
		if _joining:
			_joining = false
			connect_failed.emit()
		return
	_peer.poll()
	if _peer == null:
		return
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from: int = _peer.get_packet_peer()
		var bytes: PackedByteArray = _peer.get_packet()
		received.emit(from, bytes)


func close() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	_joining = false


func kick(peer: int) -> void:
	if _peer != null:
		_peer.disconnect_peer(peer)
