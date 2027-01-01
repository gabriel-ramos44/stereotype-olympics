extends RefCounted
## Turns the report of a minigame into championship points and keeps the ranking.
##
## Every arena has match_report(), with one entry per competitor:
## "slot": index in actors.
## "order": values compared in turn, higher first. Equal values are a tie.
## "value": number shown beside the name, such as photos, score or seconds.
## "share": part of the points earned. 1.0 normally, 0.5 for unfinished races, 0.0 without any score.
const POINTS := [10, 7, 5, 3, 2, 1]

## By player: "total", "gained", "wins" and "place" in the last match.
var records := {}

static func compare(a: Array, b: Array) -> int:
	for i in mini(a.size(), b.size()):
		if not is_equal_approx(a[i], b[i]):
			return 1 if a[i] > b[i] else -1
	return 0

## Best first, adding "place" and "points". Tied entries share both.
static func placed(report: Array) -> Array:
	var result := report.map(func(entry: Dictionary): return entry.duplicate())
	result.sort_custom(func(a: Dictionary, b: Dictionary):
		var difference := compare(a.order, b.order)
		return difference > 0 if difference != 0 else a.slot < b.slot)
	for i in result.size():
		var tied: bool = i > 0 and compare(result[i].order, result[i - 1].order) == 0
		result[i].place = result[i - 1].place if tied else i + 1
		result[i].points = floori(POINTS[result[i].place - 1] * float(result[i].share))
	return result

static func place_of(report: Array, slot: int) -> int:
	for entry in placed(report):
		if entry.slot == slot:
			return entry.place
	return 0

func clear() -> void:
	records.clear()

## Someone is back after missing a match, which counts as the last place without points.
func restore(player: Variant, record: Dictionary) -> void:
	records[player] = record
	record.gained = 0
	record.place = POINTS.size()

## Results come from placed(). Owners maps each slot to its player.
func add(results: Array, owners: Dictionary) -> void:
	for entry in results:
		if not owners.has(entry.slot):
			continue
		var player: Variant = owners[entry.slot]
		if not records.has(player):
			records[player] = {"total": 0, "gained": 0, "wins": 0, "place": 0}
		records[player].gained = entry.points
		records[player].total += entry.points
		records[player].place = entry.place
		# Nobody wins a match in which nobody scored.
		if entry.place == 1 and entry.points > 0:
			records[player].wins += 1

## Total, then most first places, then the better place in the last match.
func ranking() -> Array:
	var report := records.keys().map(func(player: Variant):
		var record: Dictionary = records[player]
		return {"slot": player, "order": [record.total, record.wins, -record.place], "value": record.total, "gained": record.gained, "share": 0.0})
	return placed(report)
