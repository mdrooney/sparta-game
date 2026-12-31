# Molon Labe

Jeu PC **Godot 4.8**, GDScript, clavier-souris et manette. 300 hoplites, un défilé, des vagues sans fin.
Langue : français (docs, commentaires, textes joueur). Identifiants de code en anglais.
Le dépôt est **public** : ni clé, ni donnée personnelle, ni nom, dialogue ou visuel tiré d'un film.

| Sujet | Source de vérité |
|---|---|
| Règles | `DESIGN.md` |
| Équilibrage / contenus | `data/balance.json`, `data/content.json` |
| Direction artistique, format des sprites | `ART.md`, `assets/manifest.json`, `assets/SOURCES.md` |

Si le code et la doc se contredisent, le signaler ; ne pas choisir en silence.

## Structure

- `src/sim/` : règles, sans rendu ni nœud. `BattleSim` (combat, 30 Hz), `Campaign` (partie : vagues, faveurs, camp, exploits),
  `Profile` (sauvegarde), `GameData`, `BattleInput`. Hasard à graine uniquement.
- `src/view/`, `src/ui/`, `src/audio/` : lisent la simulation et `events`, ne la modifient jamais directement.
- `src/debug/bot.gd` : joueur automatique. `tools/` : scripts de production et de mesure (hors du jeu exporté).

## Commandes

```bash
G="$(tool/setup-godot.sh)"
"$G" --path . --headless --import            # après tout nouvel asset ou class_name
tests/run.sh                                 # tests
tools/balance.sh "idle average good" 1-3     # parties complètes du bot, en parallèle
xvfb-run -a -s "-screen 0 1920x1080x24" "$G" --path . --rendering-driver opengl3 --audio-driver Dummy -s tools/capture.gd -- <dossier>
```

## Équipe (`.claude/agents/`)

La session principale est le **producteur** ; l'utilisateur est le directeur créatif et a le dernier mot.

| Agent | Décide de | Écrit dans |
|---|---|---|
| `game-designer` | Règles, économie, équilibrage | `DESIGN.md`, `data/` |
| `level-designer` | Vagues, ennemis, boss, rythme | `data/`, sections de `DESIGN.md` |
| `game-developer` | Architecture, implémentation | `src/`, `tests/`, `tools/` |
| `artist-2d` | Direction artistique, PixelLab, interface | `ART.md`, `assets/` |
| `artist-3d` | Modèles et sprites pré-rendus | `assets/`, `art/3d/` |
| `qa-tester` | Verdict de qualité | `tests/` ; jamais `src/` |

Un agent ne connaît pas la conversation : lui donner objectif, fichiers, contraintes et critères.
