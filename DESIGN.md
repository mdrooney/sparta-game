# Molon Labe — règles du jeu

PC, **Godot 4.8**, 1920×1080, clavier-souris et manette. Inspiré de la bataille des Thermopyles (histoire et
mythologie grecques) ; aucun nom, dialogue ni visuel d'un film n'est repris.

**Promesse** : « Je tiens un défilé avec 300 hommes. Je connais leur nombre à tout moment, et il ne remonte jamais. »
**Une partie** : des vagues sans fin. Elle s'arrête quand le dernier des 300 tombe. Partie visée : 20 à 30 min,
12 à 16 vagues pour un joueur moyen.
**Trois tensions** : *quelle posture maintenant* (ordres) ; *où se bat le roi* (présence) ; *dépenser pour les hommes
ou pour les murs* (camp).

Règles non négociables :
1. **Un mort ne revient pas.** Aucun bonus ne ressuscite ni ne recrute.
2. **Tout ce qui peut tuer plus de trois hommes d'un coup est annoncé (≥ 0,9 s) et a une réponse.**
3. **Aucune valeur d'équilibrage dans le code** : `data/balance.json` (règles) et `data/content.json` (armes, faveurs, exploits).

## 1. Terrain et projection

- Unité **u**. Défilé : x de 0 à 72, y (profondeur) de 0 à 24. Spartiates à gauche, ennemis par la droite.
- Écran : `sx = x × 40`, `sy = y × 26`, caméra horizontale qui suit le roi. Falaise en haut, à-pic sur la mer en bas.
- Les combattants ne regardent qu'à droite ou à gauche : une seule direction dessinée, l'autre en miroir.
- Simulation à pas fixe de **30 Hz**, à graine, sans rendu. Le rendu interpole et lit `events`.

## 2. Le roi

Le roi est l'un des 300. Il se bat, ses hommes à moins de 6 u frappent 20 % plus fort.
**S'il tombe, un survivant ramasse le casque** au bout de 2 s : on continue, avec un homme de moins et la Fureur à zéro.

| Action | Clavier-souris | Manette | Effet |
|---|---|---|---|
| Bouger | ZQSD / WASD / flèches | Stick gauche | 6 u/s |
| Frapper (maintenir) | Clic gauche | RT / X | selon l'arme |
| Bouclier (maintenir) | Clic droit | LT / B | −85 % de face, vitesse ×0,5. Levé moins de 0,25 s avant l'impact : **parade**, aucun dégât, l'attaquant est étourdi (boss compris) |
| Percée | Espace | A | ruée de 5 u, repousse et blesse |

Armes : lance (départ), glaive, massue, disque, arc. Les quatre dernières se débloquent.

## 3. Les ordres

**Postures** (une seule active, sans coût) :

| Touche | Posture | Pour | Contre |
|---|---|---|---|
| 1 | **Phalange** | bloque 55 % de face, deux rangs frappent | lente (sauf pour regagner sa place), prend mal les zones |
| 2 | **Assaut** | dégâts ×1,5, chacun poursuit | bloque 20 %, la ligne se disloque |
| 3 | **Tortue** | bloque 92 % des flèches, 80 % des coups | ne frappe pas |

**Commandements** :

| Touche | Ordre | Effet |
|---|---|---|
| E | **Ligne ici** | la première ligne se reforme devant le roi, où qu'il soit |
| R | **Javelots** | salve de toute la troupe ; volées limitées, rendues à chaque vague |
| F | **Mur de cadavres** | en pleine bataille : 30 corps, un mur devant le roi en 2,5 s |
| A (Q en qwerty) | **Alala !** | Fureur pleine : ennemis proches étourdis, dégâts ×1,6 pendant 8 s |

Manette : croix gauche/haut/droite = postures, bas = ligne ici, Y = Alala, LB = javelots, RB = mur.

**Formation** : 22 files. Le mort du premier rang est remplacé par l'homme derrière lui. Les files se rééquilibrent.
Sous 44 hommes, la ligne se resserre au centre et ne barre plus le défilé : c'est la dernière résistance.

## 4. Vagues

`budget(n)` points dépensés en ennemis selon les paliers. Un boss toutes les 5 vagues. PV et dégâts ennemis montent à chaque
vague, sans plafond. La horde est dense dès le début (225 points à la vague 1, +8 % par vague) : ce sont surtout sa
résistance et ses coups qui montent, pas le nombre d'escouades. Chaque ennemi pose une question :

| Ennemi | Vague | Question | Réponse |
|---|---|---|---|
| Levée | 1 | le nombre | phalange |
| Archer | 2 | pluie de flèches, reste loin ; neuf traits, puis il charge | tortue, puis assaut ou javelots |
| Chien de guerre | 3 | saute par-dessus la première ligne | le roi derrière la ligne |
| Masque (garde d'élite) | 4 | endure et perce | javelots, Alala |
| Alchimiste | 6 | pot de feu, cercle annoncé | déplacer la ligne |
| Brute | 7 | balaie et repousse | parade du roi, pieux |
| Minotaure | 9 | charge en ligne annoncée à travers les rangs | mur, pieux, parade |

Boss, en rotation : **éléphant de guerre** (charge, piétinement), **cyclope** (rocher, frappe au sol),
**roi-dieu** (foudre, appel de renforts). Chaque rotation les renforce. Un boss arrive avec
son escorte et tombe en 25 à 45 s une fois au contact, sous les coups d'une troupe normale ; ses coups tuent net un homme sans cuirasse améliorée.

## 5. Butin et camp

- **Bronze** : à chaque mort ennemie. **Bois** : à chaque vague. **Corps** : un par ennemi tué, conservés d'une vague à l'autre.
- **Bonus au sol** (≈ 1 % des morts, 12 s, le roi doit les ramasser) : Vin (soigne autour), Rage d'Arès (dégâts ×2, 8 s),
  Égide (invulnérables 5 s), Foudre (frappe 12 ennemis), Faisceau (une volée de javelots).
- **Après chaque vague** : une **faveur des dieux** parmi trois, puis le camp :
  - soigner les blessés, réparer les boucliers (0,12 bronze par point de vie, 0,05 par point de bouclier ; un tiers est rendu
    gratuitement). Une vague dure coûte ainsi 20 à 50 % du bronze en caisse : on choisit entre soigner et améliorer ;
  - améliorer lances, boucliers, cuirasses, javelots, arme du roi (sans plafond, sauf les boucliers : 5 niveaux ; coût croissant) ;
  - bâtir, en cliquant sur le terrain : mur de cadavres, pieux, fosse d'huile. Ce qui tient encore debout reste.
- L'aperçu de la vague suivante est toujours affiché au camp.

**Murs** : les ennemis les contournent par une brèche proche, sinon les abattent ; les hoplites frappent et passent par-dessus.
Barrer deux tiers du défilé crée donc un goulet. Un boss ne contourne pas : il piétine un mur neuf en deux secondes.

## 6. Exploits (progression entre les parties)

Des objectifs réalisés en jeu débloquent définitivement armes, faveurs et constructions. L'écran « Exploits » montre tout,
avec la progression ; un bandeau l'annonce en pleine partie. Débloquer **élargit** le choix, sans bonus de statistiques permanent.
Rythme visé : 3 à 5 exploits dès la première partie, les derniers vers la dixième. Tout débloqué vaut 2 à 4 vagues de plus.

## 7. Fin

Récapitulatif : vague atteinte, score, ennemis tués par type, part du roi, meilleur moment, pertes par vague, constructions,
exploits débloqués, records, et la **stèle** : le nom des 300, avec la vague où chacun est tombé.

`score = Σ valeur des ennemis × 10 + 500 × vagues terminées`

## 8. Critères d'acceptation

1. 300 vivants au départ, roi compris ; le compte ne remonte jamais.
2. Partie finie si et seulement si le compte est 0.
3. Roi mort avec des survivants : nouveau roi en 2 s.
4. La phalange immobile sans aucune action du joueur meurt avant la vague 12. Sur 12 parties ou plus, faveurs initiales :
   fin médiane du bot moyen aux vagues 12 à 16, du bot adroit aux vagues 14 à 20. Vivants médians du bot moyen :
   environ 290 à la vague 3, 270 à la 5, 200 à la 8, 110 à la 11.
5. Tortue contre archers : au moins 3 fois moins de pertes que l'assaut immobile.
6. Un pas de simulation à 300 + 420 combattants tient en moins de 10 ms en moyenne.
7. Chaque exploit est réalisable et débloque quelque chose qui existe.
