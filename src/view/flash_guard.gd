## Limite les éclats lumineux (sécurité photosensible) : force des touches réduite quand la foule touchée est grande,
## et trois éclats étendus au plus sur toute seconde glissante.
class_name FlashGuard
extends RefCounted

const MAX_PER_SECOND := 3
const GROUP := 0.12

## Réglage du joueur : presque aucun éclat.
var reduced := false
var _strong: Array[float] = []


func clear() -> void:
	_strong.clear()


## Force de la teinte claire des combattants touchés pendant un même pas.
func tint(hits: int, by_king: bool) -> float:
	if reduced:
		return 0.12
	return (0.85 if by_king else 0.5) * clampf(14.0 / maxf(hits, 1.0), 0.3, 1.0)


## Un éclat étendu (foudre, parade) est-il permis maintenant ? Renvoie sa force, 0 à 1.
func wide(now: float) -> float:
	if reduced:
		return 0.0
	while not _strong.is_empty() and _strong[0] <= now - 1.0:
		_strong.pop_front()
	if not _strong.is_empty() and now - _strong[-1] < GROUP:
		return 1.0 # suite du même éclat
	if _strong.size() >= MAX_PER_SECOND:
		return 0.0
	_strong.append(now)
	return 1.0
