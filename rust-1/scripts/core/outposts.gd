class_name Outposts
extends RefCounted
## The places with loot crates and who guards them (Story sends the guards). Pure data.

## at: the middle. turn: where the entrance looks. crates: [what, where, turn].
## guards: [kind, where]. name: what the map calls it ("" = not on the map).
const PLACES := {
	"station": {"name": "", "at": Vector2(53, 21), "turn": 1.19, "guards": [], "crates": [
			["station", Vector3(4.4, 0.08, -5.3), 0.0], ["basic", Vector3(0.2, 0.08, -5.4), 0.0]]},
	"depot": {"name": "المخزن المغلق", "at": Vector2(52, 70), "turn": 0.64, "card": "green_card", "size": Vector2(8, 10),
			"color": Color(0.56, 0.58, 0.54), "trim": Color(0.28, 0.48, 0.32),
			"guards": [["raider", Vector3(2.0, 0.3, -8.5)], ["raider", Vector3(-4.0, 0.3, -9.0)]], "crates": [
			["depot", Vector3(-2.4, 0.15, 4.2), PI], ["basic", Vector3(0.2, 0.15, 4.2), PI], ["basic", Vector3(3.2, 0.15, -2.0), -PI * 0.5]]},
	"lab": {"name": "المختبر", "at": Vector2(-86, -2), "turn": -1.55, "card": "blue_card", "size": Vector2(12, 14),
			"color": Color(0.86, 0.88, 0.90), "trim": Color(0.20, 0.42, 0.62), "poison": 11.0,
			"guards": [["scientist", Vector3(-5.0, 0.3, -11.0)], ["scientist", Vector3(6.0, 0.3, -11.5)], ["scientist", Vector3(1.0, 0.4, -3.5)]], "crates": [
			["armory", Vector3(-4.0, 0.15, 6.1), PI], ["store", Vector3(-1.2, 0.15, 6.1), PI], ["basic", Vector3(4.9, 0.15, -4.6), -PI * 0.5]]},
}
