class_name BotAI
extends RefCounted
## Implementerer de 4 originale AI-personligheder fra Partners-appen:
## - Mrs. Wise: Stærk, samarbejdende taktiker (undgår makker-slag, bruger -4 genvej og optimale kortbytter)
## - Mr. Average: Balanceret standard-modstander
## - Miss Peasy: Mere tilgivende og afslappet bot
## - Mr. Crazy: Uforudsigelig kaos-bot, der elsker at slå ALLE hjem (også sin egen makker!)


static func choose_exchange_card(
	board: BoardState,
	player_id: int,
	hand: Array[CardData],
	persona: GameTypes.BotPersona = GameTypes.BotPersona.MRS_WISE
) -> CardData:
	if hand.is_empty():
		return null

	# Mr. Crazy giver et helt tilfældigt kort!
	if persona == GameTypes.BotPersona.MR_CRAZY:
		return hand[randi() % hand.size()]

	var partner_id: int = GameTypes.get_partner_id(player_id)
	var partner_in_nest: int = 0
	var own_in_nest: int = 0
	for p in board.get_player_pieces(partner_id):
		if p.zone == GameTypes.Zone.NEST:
			partner_in_nest += 1
	for p in board.get_player_pieces(player_id):
		if p.zone == GameTypes.Zone.NEST:
			own_in_nest += 1

	var hearts: Array[CardData] = []
	for c in hand:
		if c.has_heart_start():
			hearts.append(c)

	# Hvis makker mangler startkort og vi har >1 hjerte (eller alle egne brikker er ude), giv et hjerte!
	if partner_in_nest > 0 and (hearts.size() >= 2 or (hearts.size() == 1 and own_in_nest == 0)):
		return hearts[0]

	# Mrs. Wise tjekker om makker har en brik lige på/efter startfeltet -> -4 er super til makker!
	if persona == GameTypes.BotPersona.MRS_WISE:
		var p_start: int = GameTypes.get_start_index(partner_id)
		var p_start_occ: Array[PieceState] = board.get_pieces_on_track(p_start)
		if not p_start_occ.is_empty() and p_start_occ[0].owner == partner_id:
			for c in hand:
				if c.is_backward_four():
					return c

	var best_card: CardData = hand[0]
	var best_score: float = -9999.0
	for c in hand:
		var score: float = 10.0
		if c.has_heart_start() and own_in_nest > 0 and hearts.size() == 1:
			score -= 60.0
		if c.kind == GameTypes.CardKind.ONE_OR_FOURTEEN or c.kind == GameTypes.CardKind.SEVEN_SPLIT:
			score += 14.0
		if persona == GameTypes.BotPersona.MISS_PEASY:
			score += randf_range(-12.0, 12.0)
		if score > best_score:
			best_score = score
			best_card = c
	return best_card


static func choose_best_turn_move(
	board: BoardState,
	player_id: int,
	hand: Array[CardData],
	persona: GameTypes.BotPersona = GameTypes.BotPersona.MRS_WISE
) -> Dictionary:
	var best_choice: Dictionary = {}
	var best_score: float = -1e9

	for card in hand:
		var actions: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, player_id, card.kind)
		for action in actions:
			var score: float = _evaluate_move(board, player_id, card, action, persona)
			if score > best_score:
				best_score = score
				best_choice = {
					"card": card,
					"action": action,
				}

	return best_choice


static func _evaluate_move(
	board: BoardState,
	player_id: int,
	card: CardData,
	action: MoveAction,
	persona: GameTypes.BotPersona
) -> float:
	var sim: BoardState = board.clone()
	var team_id: int = GameTypes.get_team_id(player_id)
	var controlled_owner: int = board.get_controlled_owner(player_id)

	var before_team_goal: int = board.count_team_pieces_in_goal(team_id)
	var report: Dictionary = sim.apply_move(action)
	var after_team_goal: int = sim.count_team_pieces_in_goal(team_id)

	if sim.is_team_winner(team_id) and persona != GameTypes.BotPersona.MR_CRAZY:
		return 100000.0

	var score: float = 0.0

	# 1. Mål-fremgang og låsning inderst (3 -> 2 -> 1 -> 0)
	var gained_goals: int = after_team_goal - before_team_goal
	score += float(gained_goals) * 280.0

	for p in sim.pieces:
		if GameTypes.get_team_id(p.owner) == team_id and p.zone == GameTypes.Zone.GOAL:
			score += float(p.index) * 30.0
			if sim.is_piece_locked_in_goal(p):
				score += 45.0

	# 2. Udrykning med ♥ (foretræk rent ♥ frem for ♥/8 og ♥/13 hvis muligt)
	if action.move_type == GameTypes.MoveType.SPAWN:
		score += 145.0
		if card.kind == GameTypes.CardKind.HEART:
			score += 22.0

	# 3. -4 genvej fra eget startfelt bag om målindgangen ↱!
	if action.move_type == GameTypes.MoveType.BACKWARD:
		var orig_p: PieceState = board.get_piece(action.piece_id)
		if orig_p != null and orig_p.zone == GameTypes.Zone.TRACK:
			var own_start: int = GameTypes.get_start_index(orig_p.owner)
			var dist_from_start: int = posmod(orig_p.index - own_start, GameTypes.TRACK_SIZE)
			if dist_from_start <= 3:
				score += 230.0
			else:
				score -= 28.0

	# 4. Vurder hjemslag ud fra AI-personlighed!
	var captures: Array = report.get("captures", [])
	for cap_item in captures:
		var cap: Dictionary = cap_item
		var victim_owner: int = int(cap.get("victim_owner", -1))
		if persona == GameTypes.BotPersona.MR_CRAZY:
			# Mr. Crazy elsker at slå ALLE hjem — også makkeren!
			score += 320.0
		else:
			if GameTypes.get_team_id(victim_owner) == team_id:
				score -= 290.0 if persona == GameTypes.BotPersona.MRS_WISE else 190.0
			else:
				score += 110.0

	# 5. Undgå meningsløse 11'er-byt der skader eget hold
	if action.move_type == GameTypes.MoveType.SWAP:
		score -= 15.0

	# 6. Frigør eget startfelt når det giver plads
	var own_start_idx: int = GameTypes.get_start_index(controlled_owner)
	if board.is_track_tile_blocking_passage(own_start_idx) and not sim.is_track_tile_blocking_passage(own_start_idx):
		if action.move_type != GameTypes.MoveType.SPAWN:
			score += 40.0

	# 7. generel fremdrift langs de 64 felter mod egen ↱ mål-indgang
	for p in sim.pieces:
		if p.zone == GameTypes.Zone.TRACK:
			var p_start: int = GameTypes.get_start_index(p.owner)
			var progress: int = posmod(p.index - p_start, GameTypes.TRACK_SIZE)
			if GameTypes.get_team_id(p.owner) == team_id:
				score += float(progress) * 1.5
			else:
				score -= float(progress) * 0.5

	# Tilføj personligheds-støj for Mr. Average, Miss Peasy og Mr. Crazy
	match persona:
		GameTypes.BotPersona.MR_AVERAGE:
			score += randf_range(-18.0, 18.0)
		GameTypes.BotPersona.MISS_PEASY:
			score += randf_range(-85.0, 85.0)
		GameTypes.BotPersona.MR_CRAZY:
			score += randf_range(-140.0, 140.0)

	return score
