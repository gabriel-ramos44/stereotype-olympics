extends SceneTree
const Championship = preload("res://scripts/multiplayer/championship.gd")

func entry(slot: int, order: Array, share := 1.0) -> Dictionary:
	return {"slot": slot, "order": order, "value": order[0], "share": share}

func _initialize() -> void:
	var results := Championship.placed([entry(0, [3, 60.0]), entry(2, [8, 20.0]), entry(3, [3, 60.0]), entry(4, [3, 90.0]), entry(5, [0, 180.0], 0.0)])
	assert(results.map(func(row): return row.slot) == [2, 4, 0, 3, 5])
	assert(results.map(func(row): return row.place) == [1, 2, 3, 3, 5])
	assert(results.map(func(row): return row.points) == [10, 7, 5, 5, 0], "Ties share the points and no score earns none")
	assert(Championship.place_of([entry(0, [1]), entry(1, [2])], 0) == 2)
	var race := Championship.placed([entry(0, [1, -40.2]), entry(1, [0, 30.0], 0.5), entry(2, [0, 12.0], 0.5)])
	assert(race.map(func(row): return row.points) == [10, 3, 2], "Half of the points, rounded down")
	var cup := Championship.new()
	var owners := {0: "Ana", 1: "Bea", 2: "Cid"}
	cup.add(Championship.placed([entry(0, [3]), entry(1, [2]), entry(2, [1])]), owners)
	cup.add(Championship.placed([entry(0, [1]), entry(1, [2]), entry(2, [3])]), owners)
	assert(cup.ranking().map(func(row): return row.slot) == ["Cid", "Ana", "Bea"], "With equal totals and wins, the last match decides")
	assert(cup.ranking().map(func(row): return row.value) == [15, 15, 14] and cup.ranking()[0].gained == 10)
	cup.add(Championship.placed([entry(0, [3]), entry(1, [3]), entry(2, [1])]), owners)
	assert(cup.ranking()[0].slot == "Ana" and cup.ranking()[0].value == 25 and cup.ranking()[1].slot == "Bea")
	# Someone who missed a match comes back with the total, and nothing for that match.
	var record: Dictionary = cup.records.Ana
	cup.records.erase("Ana")
	assert(cup.ranking().size() == 2)
	cup.restore("Ana", record)
	assert(cup.ranking()[0].slot == "Ana" and cup.ranking()[0].value == 25 and cup.ranking()[0].gained == 0)
	cup.clear()
	cup.add(Championship.placed([entry(0, [0], 0.0), entry(1, [0], 0.0)]), owners)
	assert(cup.records.Ana.wins == 0 and cup.ranking()[1].place == 1, "Nobody wins without points")
	cup.clear()
	assert(cup.ranking().is_empty())
	print("TEST_RESULT: PASS")
	quit()