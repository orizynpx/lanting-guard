class_name AttackPattern
extends RefCounted
## Turns a text attack pattern into cell offsets relative to the boat.
## J = the boat, X = a cell it can hit, any other character ('.', space, '-') = empty.
## The first character of every line is the same column, e.g.
##   XX
##   JXXX
##   XX
## -> (0,-1) (1,-1) (1,0) (2,0) (3,0) (0,1) (1,1)

const BOAT := "J"
const HIT := "X"

static func parse(pattern : String) -> Array[Vector2i]:
	var lines := pattern.replace("\r", "").split("\n")
	var boat := Vector2i(-1, -1)
	var hits : Array[Vector2i] = []
	for y in lines.size():
		var line : String = lines[y]
		for x in line.length():
			var symbol := line[x].to_upper()
			if symbol == BOAT:
				boat = Vector2i(x, y)
			elif symbol == HIT:
				hits.append(Vector2i(x, y))
	if boat == Vector2i(-1, -1):
		push_warning("Attack pattern has no 'J': \"%s\"" % pattern)
		return []
	var offsets : Array[Vector2i] = []
	for hit in hits:
		offsets.append(hit - boat)
	return offsets
