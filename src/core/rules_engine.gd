class_name RulesEngine
extends RefCounted
## Deterministisk tilstandsmaskine for det komplette Partners-spil:
## SETUP -> DEAL_CARDS -> EXCHANGE_PHASE -> PLAYER_TURN -> RESOLVE_MOVE -> ROUND_END -> GAME_OVER
## Understøtter fuld gem/indlæs-serialisering (to_dict/from_dict) til Lobbyens igangværende spil
## samt historik over seneste træk til "Vis seneste træk"-knappen (⟲).

signal phase_changed(old_phase: GameTypes.Phase, new_phase: GameTypes.Phase)
signal cards_dealt(round_number: int)
signal exchange_choice_locked(player_id: int, team_ready: bool)
signal exchange_completed(exchange_records: Array[Dictionary])
signal turn_started(player_id: int, has_legal_moves: bool)
signal move_resolving(resolution: Dictionary)
signal player_folded(player_id: int, discarded_cards: Array[CardData])
signal round_ended(round_number: int)
signal game_over(winning_team: int)

var game_id: String = ""
var game_title: String = "Spil"
var phase: GameTypes.Phase = GameTypes.Phase.SETUP
var board: BoardState = BoardState.new()
var deck: CardDeck = CardDeck.new()

var player_names: Array[String] = ["Mig", "Miss Peasy", "Mrs. Wise", "Mr. Average"]
var player_controllers: Array[GameTypes.PlayerController] = [
	GameTypes.PlayerController.HUMAN,
	GameTypes.PlayerController.BOT,
	GameTypes.PlayerController.BOT,
	GameTypes.PlayerController.BOT,
]
var player_personas: Array[GameTypes.BotPersona] = [
	GameTypes.BotPersona.MRS_WISE,
	GameTypes.BotPersona.MISS_PEASY,
	GameTypes.BotPersona.MRS_WISE,
	GameTypes.BotPersona.MR_AVERAGE,
]

var hands: Array[Array] = [[], [], [], []]
var active_in_round: Array[bool] = [true, true, true, true]
var last_folded_card_per_player: Array[CardData] = [null, null, null, null]

var exchange_selected_card_id: Array[int] = [-1, -1, -1, -1]
var last_exchange_records: Array[Dictionary] = []

var round_number: int = 0
var round_starter: int = 0
var current_player: int = 0
var winning_team: int = -1
var center_discard_card: CardData = null
var pending_resolution: Dictionary = {}

## Gemmer board_before + board_after + board_report for det seneste træk på brættet ("Vis seneste træk" ⟲)
var last_move_replay: Dictionary = {}


func configure_game(
	names: Array[String],
	controllers: Array[GameTypes.PlayerController],
	personas: Array[GameTypes.BotPersona] = [],
	rng_seed: int = 0,
	title: String = "Partners-spil"
) -> void:
	game_id = "game_%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 10000]
	game_title = title
	board.reset_board()
	deck = CardDeck.new(rng_seed)
	if names.size() == GameTypes.PLAYER_COUNT:
		player_names = names.duplicate()
	if controllers.size() == GameTypes.PLAYER_COUNT:
		player_controllers = controllers.duplicate()
	if personas.size() == GameTypes.PLAYER_COUNT:
		player_personas = personas.duplicate()

	hands = [[], [], [], []]
	active_in_round = [true, true, true, true]
	last_folded_card_per_player = [null, null, null, null]
	exchange_selected_card_id = [-1, -1, -1, -1]
	last_exchange_records.clear()
	round_number = 0
	round_starter = 0
	current_player = 0
	winning_team = -1
	center_discard_card = null
	pending_resolution.clear()
	last_move_replay.clear()
	_set_phase(GameTypes.Phase.SETUP)


func start_game() -> void:
	if phase != GameTypes.Phase.SETUP:
		return
	_begin_deal_cards()


func get_hand(player_id: int) -> Array[CardData]:
	var typed_hand: Array[CardData] = []
	for item in hands[player_id]:
		typed_hand.append(item as CardData)
	return typed_hand


func find_card_in_hand(player_id: int, card_id: int) -> CardData:
	for item in hands[player_id]:
		var c: CardData = item as CardData
		if c.id == card_id:
			return c
	return null


func count_human_players() -> int:
	var n: int = 0
	for ctrl in player_controllers:
		if ctrl == GameTypes.PlayerController.HUMAN:
			n += 1
	return n


func has_player_locked_exchange(player_id: int) -> bool:
	return exchange_selected_card_id[player_id] != -1


func is_team_exchange_locked(team_id: int) -> bool:
	for p in range(GameTypes.PLAYER_COUNT):
		if GameTypes.get_team_id(p) == team_id and exchange_selected_card_id[p] == -1:
			return false
	return true


func are_all_exchanges_locked() -> bool:
	for p in range(GameTypes.PLAYER_COUNT):
		if exchange_selected_card_id[p] == -1:
			return false
	return true


func submit_exchange_card(player_id: int, card_id: int) -> bool:
	if phase != GameTypes.Phase.EXCHANGE_PHASE:
		return false
	if player_id < 0 or player_id >= GameTypes.PLAYER_COUNT:
		return false
	if exchange_selected_card_id[player_id] != -1:
		return false
	var chosen: CardData = find_card_in_hand(player_id, card_id)
	if chosen == null:
		return false

	exchange_selected_card_id[player_id] = card_id
	var team_ready: bool = is_team_exchange_locked(GameTypes.get_team_id(player_id))
	exchange_choice_locked.emit(player_id, team_ready)

	if are_all_exchanges_locked():
		_execute_partner_card_swaps()
	return true


func current_player_has_legal_move() -> bool:
	if phase != GameTypes.Phase.PLAYER_TURN:
		return false
	return MoveValidator.has_any_legal_move_in_hand(board, current_player, get_hand(current_player))


func play_move(player_id: int, card_id: int, action: MoveAction) -> bool:
	if phase != GameTypes.Phase.PLAYER_TURN or player_id != current_player:
		return false

	var card: CardData = find_card_in_hand(player_id, card_id)
	if card == null:
		return false

	if not MoveValidator.is_move_legal(board, player_id, card.kind, action):
		return false

	var board_before_snapshot: Dictionary = board.to_dict()

	_remove_card_from_hand(player_id, card_id)
	deck.discard(card)
	center_discard_card = card

	var controlled_before: int = board.get_controlled_owner(player_id)
	var board_report: Dictionary = board.apply_move(action)
	var controlled_after: int = board.get_controlled_owner(player_id)

	last_move_replay = {
		"player_id": player_id,
		"card": card.to_dict(),
		"board_before": board_before_snapshot,
		"board_after": board.to_dict(),
		"board_report": board_report.duplicate(true),
	}

	pending_resolution = {
		"type": "move",
		"player_id": player_id,
		"card": card,
		"action": action,
		"board_report": board_report,
		"partner_help_unlocked": (controlled_before == player_id and controlled_after != player_id),
	}

	_set_phase(GameTypes.Phase.RESOLVE_MOVE)
	move_resolving.emit(pending_resolution)
	return true


func fold_hand(player_id: int) -> bool:
	if phase != GameTypes.Phase.PLAYER_TURN or player_id != current_player:
		return false

	var hand_cards: Array[CardData] = get_hand(player_id)
	if MoveValidator.has_any_legal_move_in_hand(board, player_id, hand_cards):
		return false

	hands[player_id].clear()
	deck.discard_many(hand_cards)
	active_in_round[player_id] = false
	if not hand_cards.is_empty():
		last_folded_card_per_player[player_id] = hand_cards[hand_cards.size() - 1]
		center_discard_card = hand_cards[hand_cards.size() - 1]

	pending_resolution = {
		"type": "fold",
		"player_id": player_id,
		"discarded_cards": hand_cards,
	}

	_set_phase(GameTypes.Phase.RESOLVE_MOVE)
	player_folded.emit(player_id, hand_cards)
	move_resolving.emit(pending_resolution)
	return true


func complete_resolve() -> void:
	if phase != GameTypes.Phase.RESOLVE_MOVE:
		return

	pending_resolution.clear()

	var winner: int = board.get_winning_team()
	if winner != -1:
		winning_team = winner
		_set_phase(GameTypes.Phase.GAME_OVER)
		game_over.emit(winning_team)
		return

	if hands[current_player].is_empty():
		active_in_round[current_player] = false

	var next_p: int = _find_next_player_with_cards(current_player)
	if next_p == -1:
		_set_phase(GameTypes.Phase.ROUND_END)
		round_ended.emit(round_number)
	else:
		current_player = next_p
		_set_phase(GameTypes.Phase.PLAYER_TURN)
		turn_started.emit(current_player, current_player_has_legal_move())


func start_next_round() -> bool:
	if phase != GameTypes.Phase.ROUND_END:
		return false
	_begin_deal_cards()
	return true


func _begin_deal_cards() -> void:
	_set_phase(GameTypes.Phase.DEAL_CARDS)
	round_number += 1
	if round_number > 1:
		round_starter = (round_starter + 1) % GameTypes.PLAYER_COUNT

	exchange_selected_card_id = [-1, -1, -1, -1]
	last_exchange_records.clear()
	active_in_round = [true, true, true, true]
	last_folded_card_per_player = [null, null, null, null]

	for p in range(GameTypes.PLAYER_COUNT):
		hands[p].clear()

	for _card_num in range(GameTypes.CARDS_PER_HAND):
		for offset in range(GameTypes.PLAYER_COUNT):
			var target_p: int = (round_starter + offset) % GameTypes.PLAYER_COUNT
			var drawn: CardData = deck.draw_card()
			if drawn != null:
				hands[target_p].append(drawn)

	cards_dealt.emit(round_number)
	_set_phase(GameTypes.Phase.EXCHANGE_PHASE)


func _execute_partner_card_swaps() -> void:
	last_exchange_records.clear()
	var outgoing: Array[CardData] = [null, null, null, null]

	for p in range(GameTypes.PLAYER_COUNT):
		var cid: int = exchange_selected_card_id[p]
		outgoing[p] = find_card_in_hand(p, cid)
		_remove_card_from_hand(p, cid)

	for p in range(GameTypes.PLAYER_COUNT):
		var partner: int = GameTypes.get_partner_id(p)
		var received: CardData = outgoing[partner]
		hands[p].append(received)
		last_exchange_records.append({
			"player_id": p,
			"partner_id": partner,
			"given_card": outgoing[p],
			"received_card": received,
		})

	current_player = round_starter
	_set_phase(GameTypes.Phase.PLAYER_TURN)
	exchange_completed.emit(last_exchange_records)
	turn_started.emit(current_player, current_player_has_legal_move())


func _find_next_player_with_cards(after_player: int) -> int:
	for step in range(1, GameTypes.PLAYER_COUNT + 1):
		var candidate: int = (after_player + step) % GameTypes.PLAYER_COUNT
		if active_in_round[candidate] and not hands[candidate].is_empty():
			return candidate
	return -1


func _remove_card_from_hand(player_id: int, card_id: int) -> void:
	var player_hand: Array = hands[player_id]
	for i in range(player_hand.size()):
		var c: CardData = player_hand[i] as CardData
		if c.id == card_id:
			player_hand.remove_at(i)
			return


func _set_phase(new_phase: GameTypes.Phase) -> void:
	var old_phase: GameTypes.Phase = phase
	phase = new_phase
	if old_phase != new_phase:
		phase_changed.emit(old_phase, new_phase)


# ---------------------------------------------------------------------------
# Serialisering til gemte spil i Lobbyen
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var hands_raw: Array[Array] = [[], [], [], []]
	for p in range(GameTypes.PLAYER_COUNT):
		for c in hands[p]:
			hands_raw[p].append((c as CardData).to_dict())

	var ctrls_raw: Array[int] = []
	for ctrl in player_controllers:
		ctrls_raw.append(int(ctrl))

	var personas_raw: Array[int] = []
	for per in player_personas:
		personas_raw.append(int(per))

	return {
		"game_id": game_id,
		"game_title": game_title,
		"phase": int(phase),
		"board": board.to_dict(),
		"deck": deck.to_dict(),
		"player_names": player_names.duplicate(),
		"player_controllers": ctrls_raw,
		"player_personas": personas_raw,
		"hands": hands_raw,
		"active_in_round": active_in_round.duplicate(),
		"exchange_selected_card_id": exchange_selected_card_id.duplicate(),
		"round_number": round_number,
		"round_starter": round_starter,
		"current_player": current_player,
		"winning_team": winning_team,
		"center_discard": null if center_discard_card == null else center_discard_card.to_dict(),
		"last_move_replay": last_move_replay.duplicate(true),
	}


func load_from_dict(data: Dictionary) -> void:
	game_id = String(data.get("game_id", "saved_game"))
	game_title = String(data.get("game_title", "Spil"))
	phase = int(data.get("phase", GameTypes.Phase.EXCHANGE_PHASE)) as GameTypes.Phase
	board = BoardState.from_dict(data.get("board", {}))
	deck = CardDeck.from_dict(data.get("deck", {}))

	player_names.clear()
	for n in data.get("player_names", ["Mig", "Miss Peasy", "Mrs. Wise", "Mr. Average"]):
		player_names.append(String(n))

	player_controllers.clear()
	for c_int in data.get("player_controllers", [0, 1, 1, 1]):
		player_controllers.append(int(c_int) as GameTypes.PlayerController)

	player_personas.clear()
	for p_int in data.get("player_personas", [0, 2, 0, 1]):
		player_personas.append(int(p_int) as GameTypes.BotPersona)

	hands = [[], [], [], []]
	var raw_hands: Array = data.get("hands", [[], [], [], []])
	for p in range(min(GameTypes.PLAYER_COUNT, raw_hands.size())):
		for cd in raw_hands[p]:
			hands[p].append(CardData.from_dict(cd))

	active_in_round.clear()
	for a in data.get("active_in_round", [true, true, true, true]):
		active_in_round.append(bool(a))

	exchange_selected_card_id.clear()
	for ex in data.get("exchange_selected_card_id", [-1, -1, -1, -1]):
		exchange_selected_card_id.append(int(ex))

	round_number = int(data.get("round_number", 1))
	round_starter = int(data.get("round_starter", 0))
	current_player = int(data.get("current_player", 0))
	winning_team = int(data.get("winning_team", -1))

	var cd_raw: Variant = data.get("center_discard", null)
	if cd_raw is Dictionary:
		center_discard_card = CardData.from_dict(cd_raw)
	else:
		center_discard_card = null

	last_move_replay = (data.get("last_move_replay", {}) as Dictionary).duplicate(true)
	pending_resolution.clear()
	if phase == GameTypes.Phase.RESOLVE_MOVE:
		phase = GameTypes.Phase.PLAYER_TURN
	elif phase == GameTypes.Phase.EXCHANGE_PHASE and are_all_exchanges_locked():
		# Reparer evt. tidligere gemte spil hvor kortbytte allerede var gennemført
		phase = GameTypes.Phase.PLAYER_TURN
