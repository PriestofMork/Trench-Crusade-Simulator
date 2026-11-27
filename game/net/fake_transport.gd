class_name FakeTransport
extends NetTransport
## Two games connected in memory (tests, brief 015): what one sends, the
## other receives on its next poll(). drop() cuts the line like a lost
## connection; join() on the client end connects again.

const CLIENT_PEER: int = 2

var _other: FakeTransport = null
var _inbox: Array[Array] = []
var _is_host: bool = false
var _connected: bool = false
## Signals waiting for the next poll (as a real transport raises them).
var _events: Array[Callable] = []


## A host end and a client end, not yet connected: the host calls host(),
## then the client join().
static func pair() -> Array[FakeTransport]:
	var a: FakeTransport = FakeTransport.new()
	var b: FakeTransport = FakeTransport.new()
	a._other = b
	b._other = a
	return [a, b]


func host(_port: int) -> String:
	_is_host = true
	return ""


func join(_address: String, _port: int) -> String:
	if _other == null or not _other._is_host:
		_events.append(func() -> void: connect_failed.emit())
		return ""
	_connected = true
	_other._connected = true
	_events.append(func() -> void: peer_joined.emit(HOST_PEER))
	var other: FakeTransport = _other
	other._events.append(func() -> void: other.peer_joined.emit(CLIENT_PEER))
	return ""


func send(_peer: int, bytes: PackedByteArray) -> void:
	if _connected and _other != null:
		_other._inbox.append([HOST_PEER if _is_host else CLIENT_PEER, bytes])


func poll() -> void:
	var events: Array[Callable] = _events.duplicate()
	_events.clear()
	for event: Callable in events:
		event.call()
	var inbox: Array[Array] = _inbox.duplicate()
	_inbox.clear()
	for each: Array in inbox:
		received.emit(int(each[0]), each[1] as PackedByteArray)


## The connection drops: both ends hear the other leave.
func drop() -> void:
	if not _connected:
		return
	_connected = false
	_other._connected = false
	_inbox.clear()
	_other._inbox.clear()
	_events.append(func() -> void: peer_left.emit(CLIENT_PEER if _is_host else HOST_PEER))
	var other: FakeTransport = _other
	var gone: int = HOST_PEER if _is_host else CLIENT_PEER
	other._events.append(func() -> void: other.peer_left.emit(gone))


func close() -> void:
	drop()


func kick(_peer: int) -> void:
	drop()


## Sends raw bytes as if from the other end (tests of malformed messages).
func inject(bytes: PackedByteArray) -> void:
	_inbox.append([CLIENT_PEER if _is_host else HOST_PEER, bytes])
