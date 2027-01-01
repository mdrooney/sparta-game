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
| Frapper (maintenir) | Clic gauche | X | enchaînement de trois coups selon l'arme |
| Bouclier (maintenir) | Clic droit | LT / B | −85 % de face, vitesse ×0,5. Levé moins de 0,25 s avant l'impact : **parade**, aucun dégât, l'attaquant est étourdi (boss compris) |
| Percée | Espace | A | ruée de 5 u, repousse et blesse |

| Frappe chargée (maintenir, relâcher) | Maj | RT | jusqu'à 0,8 s de charge ; une forme propre à chaque arme |
| Pouvoirs 1 et 2 | C, V (ou boutons latéraux) | L3, R3 | selon les pouvoirs choisis |

- **Enchaînement** : trois coups ; le troisième, le *coup de grâce*, frappe plus fort, plus large et repousse. 0,9 s sans frapper le remet à zéro.
- **Riposte** : pendant 1,2 s après une parade, le coup suivant est une riposte large, à dégâts ×3.
- **Armes** : lance (départ), glaive, massue, disque, arc. Les quatre dernières se débloquent. Frappe chargée : lance = fente
  qui traverse, glaive = tour complet, massue = séisme qui étourdit, disque = douze ricochets, arc = éventail de cinq traits.
- **Pouvoirs** : deux emplacements, chacun avec son temps de recharge. On en choisit un après la vague 1, un après la vague 4,
  puis aux vagues 9, 14, 19… on améliore ou on échange. Coup de bouclier (cône qui étourdit), Lance du roi (trait qui
  perce tout le défilé), Bond (saut et onde de choc), Garde royale (les hommes autour frappent ×2 et se soignent), Tourbillon
  (le roi tournoie en marchant), Étendard (zone où la troupe bloque mieux et récupère).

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
- **Après chaque vague** : une **faveur des dieux** parmi trois (§5 bis), puis le camp :
  - soigner les blessés, réparer les boucliers (0,12 bronze par point de vie, 0,05 par point de bouclier ; un tiers est rendu
    gratuitement). Une vague dure coûte ainsi 20 à 50 % du bronze en caisse : on choisit entre soigner et améliorer ;
  - améliorer lances, boucliers, cuirasses, javelots, arme du roi (sans plafond, sauf les boucliers : 5 niveaux ; coût croissant) ;
  - bâtir, en cliquant sur le terrain : mur de cadavres, pieux, fosse d'huile. Ce qui tient encore debout reste.
- L'aperçu de la vague suivante est toujours affiché au camp.

**Murs** : les ennemis les contournent par une brèche proche, sinon les abattent ; les hoplites frappent et passent par-dessus.
Barrer deux tiers du défilé crée donc un goulet. Un boss ne contourne pas : il piétine un mur neuf en deux secondes.

## 5 bis. Faveurs, raretés et serments (le « build »)

- **Rareté** tirée pour chaque carte : Commune (×1), Rare (×1,6), Épique (×2,4), Divine (×4). La **chance** monte avec les vagues,
  après une vague sans perte et avec les faveurs d'Hermès. Une vague de boss garantit au moins une carte Rare.
- **Tout se cumule, sans limite de nombre.** Les effets qui casseraient le jeu ont un rendement décroissant (blocage, critique,
  vitesse, soin gratuit, rayon des javelots) : la carte affiche toujours ce qu'elle ajoute vraiment, cumul compris.
- **Six dieux.** Chaque faveur appartient à un dieu et vaut 1 point (Épique 2, Divine 3). À **3, 5 et 8 points**, un **serment**
  s'active et change la façon de jouer :

| Dieu | Style | 3 | 5 | 8 |
|---|---|---|---|---|
| Arès | l'assaut | l'assaut bloque mieux | critiques et Fureur | pendant Alala, −60 % de dégâts reçus |
| Athéna | la muraille | boucliers hérissés | boucliers qui se réparent en combat | la tortue frappe |
| Zeus | le roi | pouvoirs plus rapides | le coup de grâce appelle la foudre | un pouvoir peut se recharger aussitôt |
| Héphaïstos | feu et javelots | les coups enflamment | une volée revient avec le temps | le feu se propage |
| Hadès | corps et murs | plus de corps | les murs blessent | deux murs offerts à chaque vague |
| Hermès | fortune | chance | une quatrième carte | deux faveurs par vague |

- **Aider le hasard** : relance payante (prix croissant dans la vague), deux **bannissements** par partie (la faveur ne reviendra plus).
  Un dieu déjà servi a un peu plus de chances de se représenter.

## 5 ter. Vétérans et champion de la vague

- Les ennemis tués par chaque homme sont comptés. À 5, 15 et 40 tués, il gagne un **galon** : +12 % de dégâts et de vie chacun.
- **À la fin de chaque vague, un podium montre les trois meilleurs tueurs**, avec leur nom, rois exclus et cités à part ; le meilleur survivant reçoit une couronne
  de laurier, visible au combat, qui vaut un galon de plus. La fin de partie montre le meilleur des 300, rois exclus.

## 5 quater. Mode spectateurs

- Le joueur entre le nom de sa chaîne Twitch. Le jeu **lit** le chat de façon anonyme : ni compte, ni mot de passe, ni clé.
- Un spectateur écrit `!300` : il donne son nom à un hoplite vivant et sans spectateur. Son nom flotte au-dessus de lui ; sa mort, ses
  galons et son rang au podium sont annoncés. S'il meurt, il peut se réengager à la vague suivante, tant qu'il reste des hommes libres.
- Sans Twitch : une liste de noms collée ou tapée à la main donne le même effet ; ces noms-là se réengagent seuls à la vague suivante.
- Les noms ne sont ni enregistrés ni envoyés nulle part. Le joueur peut retirer un nom et tout masquer d'une touche.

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
4. La phalange immobile sans aucune action du joueur meurt avant la vague 8. Sur 8 parties ou plus, faveurs initiales :
   fin médiane du bot moyen aux vagues 13 à 17, du bot adroit (qui suit un dieu) aux vagues 18 à 23.
   Vivants médians du bot moyen : environ 295 à la vague 3, 275 à la 5, 185 à la 8, 130 à la 11.
   Part du roi dans les tués : sous 50 % en médiane ; la troupe doit rester la première arme du joueur.
5. Tortue contre archers : au moins 3 fois moins de pertes que l'assaut immobile.
6. Un pas de simulation à 300 + 420 combattants tient en moins de 10 ms en moyenne.
7. Chaque exploit est réalisable et débloque quelque chose qui existe.
