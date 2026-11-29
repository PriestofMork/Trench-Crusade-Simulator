class_name NetMessages
extends RefCounted
## The messages two games exchange (ruling 3 of brief 015): JSON text with a
## type "t" and basic values only. decode() refuses anything over 256 KB
## (a "setup", which carries the whole match record, may be as big as a
## save: SETUP_MAX_BYTES),
## anything that is not UTF-8 JSON, an unknown type and a field of the wrong
## type. Nothing received is ever turned into an object or loaded; commands
## inside are read by CommandData, set-ups and saves by MatchRecord.

const MAX_BYTES: int = 256 * 1024
## A "setup" carries the whole match record, which grows with every command.
const SETUP_MAX_BYTES: int = SaveGames.MAX_BYTES
const PROTOCOL: int = 1

## Every message type and its fields (name -> Variant type).
const FIELDS: Dictionary = {
	# Client -> host, first thing after connecting. "warband" is the joiner's
	# warband file data ({} on a rejoin); "rules" the rules data hashes;
	# "build" the BuildInfo id.
	"hello": {"protocol": TYPE_FLOAT, "build": TYPE_STRING, "rules": TYPE_DICTIONARY, "warband": TYPE_DICTIONARY},
	# Host -> client: the game is refused (rules data differ: "files").
	"refused": {"reason": TYPE_STRING, "files": TYPE_ARRAY},
	# Host -> client: the match (MatchRecord), the last sequence number, and
	# which player the client is. Also the resync and the rejoin.
	"setup": {"record": TYPE_DICTIONARY, "seq": TYPE_FLOAT, "you": TYPE_FLOAT, "notice": TYPE_STRING},
	# Client -> host: please apply this command (CommandData), as "player".
	"request": {"player": TYPE_FLOAT, "cmd": TYPE_DICTIONARY},
	# Host -> client: the request was refused, and why.
	"denied": {"reason": TYPE_STRING},
	# Host -> client: apply this command / undo / redo, as step "seq".
	"apply": {"seq": TYPE_FLOAT, "cmd": TYPE_DICTIONARY},
	"undo": {"seq": TYPE_FLOAT},
	"redo": {"seq": TYPE_FLOAT},
	# Client -> host: step "seq" applied, the state hash after it.
	"ack": {"seq": TYPE_FLOAT, "hash": TYPE_STRING},
	# Either way: asks the opponent to accept an undo, a redo or an override.
	"ask": {"kind": TYPE_STRING, "text": TYPE_STRING, "cmd": TYPE_DICTIONARY},
	# Either way: the answer to the last ask.
	"answer": {"accept": TYPE_BOOL},
}

const ASK_KINDS: Array[String] = ["undo", "redo", "override"]


## The message as bytes to send.
static func encode(type: String, fields: Dictionary = {}) -> PackedByteArray:
	var message: Dictionary = fields.duplicate()
	message["t"] = type
	return JSON.stringify(message, "", false, true).to_utf8_buffer()


## The message in `bytes`, or {} with the reason in `errors`.
static func decode(bytes: PackedByteArray, errors: PackedStringArray) -> Dictionary:
	if bytes.size() > SETUP_MAX_BYTES:
		errors.append("Message refused: %d bytes is over the %d KB limit." % [bytes.size(), SETUP_MAX_BYTES / 1024])
		return {}
	var text: String = bytes.get_string_from_utf8()
	if text == "" and not bytes.is_empty():
		errors.append("Message refused: not UTF-8 text.")
		return {}
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		errors.append("Message refused: not a JSON object.")
		return {}
	var message: Dictionary = json.data
	var type: Variant = message.get("t")
	if not type is String or not FIELDS.has(type):
		errors.append("Message refused: unknown type %s." % str(type).left(40))
		return {}
	if type != "setup" and bytes.size() > MAX_BYTES:
		errors.append("Message refused: %d bytes is over the %d KB limit." % [bytes.size(), MAX_BYTES / 1024])
		return {}
	var fields: Dictionary = FIELDS[type]
	for key: String in fields:
		if not message.has(key) or typeof(message[key]) != fields[key]:
			errors.append("Message refused: \"%s\" needs \"%s\" of the right type." % [type, key])
			return {}
	for key: Variant in message:
		if key != "t" and not fields.has(key):
			errors.append("Message refused: \"%s\" has an unknown field." % type)
			return {}
	if type == "ask" and not ASK_KINDS.has(message["kind"]):
		errors.append("Message refused: unknown ask \"%s\"." % String(message["kind"]).left(20))
		return {}
	for key: String in ["seq", "you", "player", "protocol"]:
		if message.has(key) and not DataReader._is_whole(message[key]):
			errors.append("Message refused: \"%s\" must be a whole number." % key)
			return {}
	return message
