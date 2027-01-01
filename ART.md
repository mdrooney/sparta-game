# Direction artistique

**Une frise antique en feu.** Pixel art net, lumière basse et chaude, poussière dorée. Les Spartiates sont la seule masse rouge
de l'image ; en face, des couleurs sourdes et froides. On doit lire « mur rouge contre marée sombre » en une seconde, à 800 combattants.

- **Rouge carmin et bronze réservés aux Spartiates** (`#8f1d1d`, `#c23a2b`, `#b98a3e`, `#e6c27a`). Aucun ennemi ni décor rouge.
- Ennemis : indigo, noir, os, vert-de-gris, touches d'or pâle (`#2b2d45`, `#4a4e69`, `#8d8b7e`, `#d9cfa8`, `#5c7a6b`).
- Décor : ocre, sépia, pierre brûlée, mer d'acier (`#2a1d16`, `#4b3524`, `#7a5a3a`, `#b08a56`, `#3c4a55`). Peu contrasté sous les pieds.
- Annonces : orange braise pour le danger au sol, blanc doré pour les dieux. Sang : encre sombre stylisée (`#3a0d0d`), jamais réaliste.
- Vue de trois quarts haute (« high top-down »), contour noir d'un pixel, lumière en haut à gauche, peu de détails, grosses silhouettes.
- Interface : pierre gravée, bronze martelé, méandres grecs, texte crème. Police Inter ; pas d'information portée par la seule couleur. Détail plus bas.

## Format des fichiers (`assets/`)

Affichage ×2, filtre « nearest ». Alpha binaire. Tous les personnages **regardent à droite** ; la gauche est un miroir.

- `manifest.json` → `characters.<nom>` : `file`, `frame_width`, `frame_height`, `anchor` [x, y] (point au sol, entre les pieds),
  `animations.<idle|walk|attack>` : `row`, `frames`, `fps`. Une ligne par animation. `idle` a une image. `attack` et `heavy` (frappe chargée, rois seulement) : `hit_frame`.
- `manifest.json` → `props.<nom>` : `file`, `width`, `height`, `anchor`.
- `manifest.json` → `icons` : `file`, `size`, `columns`, `names` (liste, ordre des cases).

| Personnage | Hauteur du corps (px source) | Idée |
|---|---|---|
| `hoplite` | 34 | casque à cimier rouge, cape carmin, grand bouclier rond de bronze, lance |
| `king` | 40 | le même, plus grand, haut cimier transversal, cape longue, épaulières dorées |
| `king_sword`, `king_club`, `king_disc`, `king_bow` | 40 | le même roi, arme différente ; même case et même ancre que `king`, échangeables à tout moment |
| `levy` | 32 | conscrit en tunique indigo, turban, bouclier d'osier, lance courte |
| `archer` | 32 | robe vert-de-gris, capuche, grand arc |
| `hound` | 22 | molosse noir bardé, collier à pointes |
| `mask` | 36 | garde d'élite tout en noir, masque d'argent grimaçant, deux lames |
| `alchemist` | 34 | vieillard voûté, robe os, pot de feu verdâtre |
| `brute` | 56 | colosse enchaîné, peau grise, masque de fer, énorme lame |
| `minotaur` | 60 | homme-taureau à pelage bleu nuit, cornes d'os, hache |
| `elephant` | 110 | éléphant de guerre caparaçonné d'indigo et d'or, tour, défenses cerclées de fer |
| `cyclops` | 110 | géant à un œil, peau vert-de-gris, massue-tronc |
| `godking` | 90 | tyran colossal couvert de chaînes d'or pâle, peau sombre bleutée, sceptre ; mythologique, original |

Décors : `wall` (tas de corps et de boucliers, stylisé, environ 40×110, vertical), `stakes` (pieux, 60×110), `oil` (flaque, 95×120),
`rock` (rocher lancé, 24×24). Fonds : `cliff.png` (480×150, se répète en largeur), `ground.png` (tuile 128×128, répétable),
`edge.png` (480×80, bord du précipice et mer, répétable). `title.png` : illustration de titre 960×540.
Icônes 32×32 : une par arme, faveur, amélioration, construction, bonus au sol et ordre (identifiants de `data/`, plus `phalanx`,
`assault`, `tortoise`, `line`, `javelins`, `warcry`, `bronze`, `wood`, `corpses`).

## Interface (`assets/ui/`)

Produite par `tools/build_ui.py`, installée par `tools/install_art.py`. Maquettes de référence : `art/mockups/` (faveurs, bataille, podium).
**Dessiner sur une grille de 2 pixels écran** : les images sont en pixels source, agrandies ×2 en « nearest » avant usage (un `StyleBoxTexture` n'agrandit pas
lui-même). Toutes les mesures du manifest sont en pixels source : les doubler. Alpha binaire, sauf `power_cooldown`.

- `manifest.json` → `ui.<nom>` : `file`, `width`, `height` ; cadres : `margins` [gauche, haut, droite, bas] du 9-slice, `center: "tile"` (bords et centre
  **répétés**, jamais étirés), `padding` (marge du texte), `expand` (débord) ; barres et pouvoirs : `inner` (retraits du contenu).
- Cartes : `card` [x, y, l, h] = zone cliquable dans la toile (le reste est l'ornement qui déborde) ; `icon`, `title`, `text`, `foot`, `rarity`, `god`, `key` = rectangles à remplir.
  Taille fixe, pas de 9-slice. Podium : `stand` (pieds du soldat), `text`.

| Matière | Rampe (ombre → éclat) | Usage |
|---|---|---|
| Pierre | `#0e0a08` `#17110d` `#1e1611` `#2a2019` `#3b2d21` `#4f3d2c` | fonds ; zone de texte toujours `#2a2019` ou plus sombre |
| Bronze | `#54371a` `#8a5f28` `#b98a3e` `#e6c27a` `#f6d47d` | cadres courants |
| Bronze terni | `#3b2a1a` `#5d452b` `#7b5f3d` `#a08358` | Commune, attente, désactivé |
| Argent | `#3c464f` `#66757f` `#93a3ac` `#c6d2d8` `#eef4f6` | Rare |
| Or et émail | `#7b4a10` `#b97a1c` `#e6ad34` `#fbd966` ; `#2c1548` `#4a2478` `#7340ad` | Épique ; or seul = actif, survol, prêt |
| Or blanc | `#b08a42` `#e0c27a` `#f6e6b4` `#fff8de` | Divine |

- **Lumière** en haut à gauche, contour noir d'un pixel. Un élément enfoncé inverse lumière et ombre et descend d'un pixel.
- **États sans la couleur** : survol = coins dorés ; posture active = double filet, coins pleins et languette ; désactivé et attente = hachures ; pouvoir prêt = clous doublés, anneau plein.
- **Raretés sans la couleur** : 1 à 4 gemmes, losanges du filet en même nombre, nom écrit, et une silhouette propre : plaque fendue (Commune), angles creusés
  rivetés (Rare), temple à fronton et colonnes (Épique), auréole de rayons et lauriers (Divine). La niche de l'icône suit : carrée, octogonale, en arche, ronde.
- **Dieux** : emblème d'abord (casque, chouette, foudre, enclume, crâne et bident, caducée), couleur d'émail ensuite. Serment inactif : pierre fêlée, sans couleur.
- `panel` pour les écrans, `panel_hud` pour les panneaux bas de la bataille, `panel_light` pour le secondaire. Frises de méandres réservées aux titres, podium et raretés.
- À éviter : ornement sous le texte, image étirée ou à une échelle non entière, dégradé lisse, ombre floue.
