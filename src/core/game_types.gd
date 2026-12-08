class_name GameTypes
extends RefCounted
## Fælles konstanter og enums til 1:1-udgaven af det originale danske Partners-spil:
## - 60 felter på det cirkulære hjul (15 pr. spiller: 1 kombineret ♥/↱ hjørnefelt + 14 talfelter 1..14)
## - 56 originale Partners-kort (14 korttyper × 4 kopier)
## - 4 spillere med uret: 0 = Rød (SV, Par 1), 1 = Gul (NV, Par 2), 2 = Grøn (NØ, Par 1), 3 = Blå (SØ, Par 2)

enum Phase {
	SETUP,
	DEAL_CARDS,
	EXCHANGE_PHASE,
	PLAYER_TURN,
	RESOLVE_MOVE,
	ROUND_END,
	GAME_OVER,
}

enum Zone {
	NEST,  ## Hjem / startcirkel i hjørnet (0..3)
	TRACK, ## Det cirkulære hovedspor med 64 kilefelter (0..63)
	GOAL,  ## De 4 målcirkler pr. spiller (0 = yderst ved ↱, 3 = inderst mod midten)
}

enum CardKind {
	HEART,             ## Rent Hjerte (♥): Kun ryk ud på startfelt
	ONE_OR_FOURTEEN,   ## 1 / 14: Ryk 1 ELLER 14 felter frem
	TWO,               ## 2 frem
	THREE,             ## 3 frem
	MINUS_FOUR,        ## -4: Ryk 4 felter baglæns på hovedsporet
	FIVE,              ## 5 frem
	SIX,               ## 6 frem
	SEVEN_SPLIT,       ## 7 (7×1): Fordel 7 enkelt-skridt (slår alt undervejs)
	HEART_OR_EIGHT,    ## ♥ / 8: Ryk ud på startfelt ELLER ryk 8 felter frem
	NINE,              ## 9 frem
	TEN,               ## 10 frem
	SWAP,              ## Byt plads: Byt to ufredede brikker på hovedsporet
	TWELVE,            ## 12 frem
	HEART_OR_THIRTEEN, ## ♥ / 13: Ryk ud på startfelt ELLER ryk 13 felter frem
}

enum MoveType {
	SPAWN,       ## Ryk brik ud fra Hjem til eget ♥-startfelt
	FORWARD,     ## Fremadrettet ryk (inkl. evt. studs/tilbageslag ved målcirklerne)
	BACKWARD,    ## -4 kort: Ryk 4 felter baglæns på hovedsporet
	SEVEN_SPLIT, ## 7-kort: Fordel 7 enkelte skridt på 1..N brikker
	SWAP,        ## Byt plads mellem to ufredede brikker på hovedsporet
}

enum PlayerController {
	HUMAN,
	BOT,
}

enum BotPersona {
	MRS_WISE,   ## Klog og samarbejdende makker-AI
	MR_AVERAGE, ## Balanceret standard-modstander
	MISS_PEASY, ## Venlig og mere tilgivende AI
	MR_CRAZY,   ## Uforudsigelig kaos-bot (slår gerne alt og alle hjem!)
}

const PLAYER_COUNT: int = 4
const PIECES_PER_PLAYER: int = 4
const TRACK_SIZE: int = 60
const TRACK_SEGMENT: int = 15
const GOAL_SIZE: int = 4
const CARDS_PER_HAND: int = 4
const DECK_SIZE: int = 56

## Med uret fra nederst til venstre (nøjagtig som i Partners-appen):
## 0 = Rød (SV, 135°) | 1 = Gul (NV, 225°) | 2 = Grøn (NØ, 315°) | 3 = Blå (SØ, 45°)
## Par 1: 0 (Rød) & 2 (Grøn)
## Par 2: 1 (Gul) & 3 (Blå)
const START_INDICES: Array[int] = [0, 15, 30, 45]
const GOAL_ENTRY_INDICES: Array[int] = [59, 14, 29, 44]

const PLAYER_COLOR_NAMES: Array[String] = [
	"Rød",
	"Gul",
	"Grøn",
	"Blå",
]


static func get_start_index(player_id: int) -> int:
	return START_INDICES[posmod(player_id, PLAYER_COUNT)]


static func get_goal_entry_index(player_id: int) -> int:
	return GOAL_ENTRY_INDICES[posmod(player_id, PLAYER_COUNT)]


static func get_partner_id(player_id: int) -> int:
	return (player_id + 2) % PLAYER_COUNT


static func get_team_id(player_id: int) -> int:
	# Par 1 (team 0): Spiller 0 (Rød) & 2 (Grøn)
	# Par 2 (team 1): Spiller 1 (Gul) & 3 (Blå)
	return posmod(player_id, 2)


static func get_start_tile_owner(track_index: int) -> int:
	var wrapped: int = posmod(track_index, TRACK_SIZE)
	for p in range(PLAYER_COUNT):
		if wrapped == START_INDICES[p]:
			return p
	return -1


static func get_goal_entry_owner(track_index: int) -> int:
	var wrapped: int = posmod(track_index, TRACK_SIZE)
	for p in range(PLAYER_COUNT):
		if wrapped == GOAL_ENTRY_INDICES[p]:
			return p
	return -1


## Returnerer farve-ejer (0=Rød, 1=Gul, 2=Grøn, 3=Blå) for et givet kilefelt (0..59),
## nøjagtig som det ubrudte 4-farvemønster rundt om hjulet i Partners-appen:
## Rød (0) -> Blå (3) -> Grøn (2) -> Gul (1) gentaget 15 gange = 60 felter!
static func get_wedge_color_owner(track_index: int) -> int:
	var cycle: Array[int] = [0, 3, 2, 1]
	return cycle[posmod(track_index, 4)]


## Returnerer nummer-etiket (1..14) for kilefeltet, eller 0 på spillerens ♥/↱ hjørnefelt.
static func get_wedge_number(track_index: int) -> int:
	var local_idx: int = posmod(track_index, TRACK_SIZE) % TRACK_SEGMENT
	return local_idx


static func persona_name(persona: BotPersona) -> String:
	match persona:
		BotPersona.MRS_WISE:
			return "Mrs. Wise"
		BotPersona.MR_AVERAGE:
			return "Mr. Average"
		BotPersona.MISS_PEASY:
			return "Miss Peasy"
		BotPersona.MR_CRAZY:
			return "Mr. Crazy"
	return "Bot"


static func persona_description(persona: BotPersona) -> String:
	match persona:
		BotPersona.MRS_WISE:
			return "Klog og loyal makker — spiller taktisk og passer på dine brikker."
		BotPersona.MR_AVERAGE:
			return "Stabil allround-spiller med klassisk Partners-stil."
		BotPersona.MISS_PEASY:
			return "Afslappet og venlig bot — god til hyggespil."
		BotPersona.MR_CRAZY:
			return "Vild og uforudsigelig! Elsker at slå brikker hjem — også sin egen makkers!"
	return ""


static func phase_to_string(phase: Phase) -> String:
	match phase:
		Phase.SETUP:
			return "SETUP"
		Phase.DEAL_CARDS:
			return "DEAL_CARDS"
		Phase.EXCHANGE_PHASE:
			return "EXCHANGE_PHASE"
		Phase.PLAYER_TURN:
			return "PLAYER_TURN"
		Phase.RESOLVE_MOVE:
			return "RESOLVE_MOVE"
		Phase.ROUND_END:
			return "ROUND_END"
		Phase.GAME_OVER:
			return "GAME_OVER"
	return "UNKNOWN"
