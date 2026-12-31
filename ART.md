# Direction artistique

**Une frise antique en feu.** Pixel art net, lumière basse et chaude, poussière dorée. Les Spartiates sont la seule masse rouge
de l'image ; en face, des couleurs sourdes et froides. On doit lire « mur rouge contre marée sombre » en une seconde, à 800 combattants.

- **Rouge carmin et bronze réservés aux Spartiates** (`#8f1d1d`, `#c23a2b`, `#b98a3e`, `#e6c27a`). Aucun ennemi ni décor rouge.
- Ennemis : indigo, noir, os, vert-de-gris, touches d'or pâle (`#2b2d45`, `#4a4e69`, `#8d8b7e`, `#d9cfa8`, `#5c7a6b`).
- Décor : ocre, sépia, pierre brûlée, mer d'acier (`#2a1d16`, `#4b3524`, `#7a5a3a`, `#b08a56`, `#3c4a55`). Peu contrasté sous les pieds.
- Annonces : orange braise pour le danger au sol, blanc doré pour les dieux. Sang : encre sombre stylisée (`#3a0d0d`), jamais réaliste.
- Vue de trois quarts haute (« high top-down »), contour noir d'un pixel, lumière en haut à gauche, peu de détails, grosses silhouettes.
- Interface : pierre sombre, filets de bronze, texte crème. Police Inter ; pas d'information portée par la seule couleur.

## Format des fichiers (`assets/`)

Affichage ×2, filtre « nearest ». Alpha binaire. Tous les personnages **regardent à droite** ; la gauche est un miroir.

- `manifest.json` → `characters.<nom>` : `file`, `frame_width`, `frame_height`, `anchor` [x, y] (point au sol, entre les pieds),
  `animations.<idle|walk|attack>` : `row`, `frames`, `fps`. Une ligne par animation. `idle` a une image. `attack` : `hit_frame`.
- `manifest.json` → `props.<nom>` : `file`, `width`, `height`, `anchor`.
- `manifest.json` → `icons` : `file`, `size`, `columns`, `names` (liste, ordre des cases).

| Personnage | Hauteur du corps (px source) | Idée |
|---|---|---|
| `hoplite` | 34 | casque à cimier rouge, cape carmin, grand bouclier rond de bronze, lance |
| `king` | 40 | le même, plus grand, haut cimier transversal, cape longue, épaulières dorées |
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
