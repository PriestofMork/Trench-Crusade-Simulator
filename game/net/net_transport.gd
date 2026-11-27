class_name NetTransport
extends RefCounted
## The one small interface all networking goes through (ruling 1 of brief
## 015): host on a port, join an address, send bytes to a peer, and signals
## for peers coming and going and bytes arriving. ENetTransport is the real
## one; FakeTransport connects two games in memory for tests. A Steam or relay
## transport would be another subclass; nothing else changes.

## A peer connected (on the host: the joining game; on a client: the host).
signal peer_joined(peer: int)
## A peer went away (closed, or the connection dropped).
signal peer_left(peer: int)
## Bytes arrived from `peer` (NetMessages decodes and checks them).
signal received(peer: int, bytes: PackedByteArray)
## Joining failed (nobody answered at that address and port).
signal connect_failed

## The host's peer id, as clients see it.
const HOST_PEER: int = 1
const DEFAULT_PORT: int = 24565


## Opens a game on `port`; "" or why it could not.
func host(_port: int) -> String:
	return "Not implemented."


## Starts joining the game at `address`:`port`; "" or why it could not start.
## peer_joined(HOST_PEER) follows once connected, or connect_failed.
func join(_address: String, _port: int) -> String:
	return "Not implemented."


func send(_peer: int, _bytes: PackedByteArray) -> void:
	pass


## Delivers what has arrived (signals); call every frame.
func poll() -> void:
	pass


## Closes the connection (a client) or the game (the host).
func close() -> void:
	pass


## Drops one peer (the host refusing a second joiner).
func kick(_peer: int) -> void:
	pass
