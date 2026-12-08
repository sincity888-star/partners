class_name CardDeck
extends RefCounted
## Deterministisk 56-korts Partners-bunke (4 kopier af hver af de 14 korttyper).
## Blander automatisk afkastbunken, når trækbunken løber tør.

const ALL_KINDS: Array[GameTypes.CardKind] = [
	GameTypes.CardKind.HEART,
	GameTypes.CardKind.ONE_OR_FOURTEEN,
	GameTypes.CardKind.TWO,
	GameTypes.CardKind.THREE,
	GameTypes.CardKind.MINUS_FOUR,
	GameTypes.CardKind.FIVE,
	GameTypes.CardKind.SIX,
	GameTypes.CardKind.SEVEN_SPLIT,
	GameTypes.CardKind.HEART_OR_EIGHT,
	GameTypes.CardKind.NINE,
	GameTypes.CardKind.TEN,
	GameTypes.CardKind.SWAP,
	GameTypes.CardKind.TWELVE,
	GameTypes.CardKind.HEART_OR_THIRTEEN,
]

var draw_pile: Array[CardData] = []
var discard_pile: Array[CardData] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var reshuffle_count: int = 0


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	reset_full_deck()


func reset_full_deck() -> void:
	draw_pile.clear()
	discard_pile.clear()
	reshuffle_count = 0
	var next_id: int = 1
	for k in ALL_KINDS:
		for copy_idx in range(4):
			draw_pile.append(CardData.new(next_id, k, copy_idx))
			next_id += 1
	_shuffle_array(draw_pile)


func draw_card() -> CardData:
	if draw_pile.is_empty():
		_reshuffle_discard_into_draw()
	if draw_pile.is_empty():
		return null
	return draw_pile.pop_back()


func draw_cards(count: int) -> Array[CardData]:
	var result: Array[CardData] = []
	for _i in range(count):
		var c: CardData = draw_card()
		if c != null:
			result.append(c)
	return result


func discard(card: CardData) -> void:
	if card != null:
		discard_pile.append(card)


func discard_many(cards: Array[CardData]) -> void:
	for c in cards:
		if c != null:
			discard_pile.append(c)


func top_discard() -> CardData:
	if discard_pile.is_empty():
		return null
	return discard_pile[discard_pile.size() - 1]


func _reshuffle_discard_into_draw() -> void:
	if discard_pile.is_empty():
		return
	# Behold evt. ikke noget, hele afkastbunken blandes til ny trækbunke
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	_shuffle_array(draw_pile)
	reshuffle_count += 1


func _shuffle_array(cards: Array[CardData]) -> void:
	var n: int = cards.size()
	for i in range(n - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: CardData = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


func to_dict() -> Dictionary:
	var d_arr: Array[Dictionary] = []
	var disc_arr: Array[Dictionary] = []
	for c in draw_pile:
		d_arr.append(c.to_dict())
	for c in discard_pile:
		disc_arr.append(c.to_dict())
	return {
		"draw_pile": d_arr,
		"discard_pile": disc_arr,
		"reshuffle_count": reshuffle_count,
	}


static func from_dict(data: Dictionary) -> CardDeck:
	var deck := CardDeck.new()
	deck.draw_pile.clear()
	deck.discard_pile.clear()
	deck.reshuffle_count = int(data.get("reshuffle_count", 0))
	for item in data.get("draw_pile", []):
		deck.draw_pile.append(CardData.from_dict(item))
	for item in data.get("discard_pile", []):
		deck.discard_pile.append(CardData.from_dict(item))
	return deck
