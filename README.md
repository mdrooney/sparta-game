# Molon Labe

Trois cents hoplites, un défilé, des vagues sans fin. Un mort ne revient pas : la partie s'arrête au dernier.
Jeu PC, **Godot 4.8**, clavier-souris ou manette. Règles : [DESIGN.md](DESIGN.md).

## Lancer

```bash
G="$(tool/setup-godot.sh)"          # télécharge Godot 4.8 au premier appel
"$G" --headless --path . --import   # une fois, puis après tout nouvel asset ou class_name
"$G" --path .                       # ou ouvrir project.godot dans l'éditeur
```

## Commandes

| Action | Clavier et souris | Manette |
|---|---|---|
| Marcher | ZQSD / WASD / flèches | Stick gauche |
| Viser | Souris | Stick droit, sinon l'ennemi le plus proche |
| Frapper (maintenir) | Clic gauche | RT ou X |
| Bouclier, parade | Clic droit | LT ou B |
| Percée | Espace | A |
| Phalange, Assaut, Tortue | 1, 2, 3 | Croix gauche, haut, droite |
| Ligne ici | E | Croix bas |
| Javelots, Mur, Alala ! | R, F, A (Q en qwerty) | LB, RB, Y |
| Pause | Échap | Start |
| Plein écran | F11 | |

Les ordres se donnent aussi en cliquant sur la barre du bas. Au camp : choisir une construction, clic pour poser,
clic droit pour annuler ; à la manette, stick gauche pour viser, A et B. Le roi marche avec ZQSD ou le stick droit,
et E (X à la manette) reforme la ligne devant lui.

**F1 en partie** : mise au point (aller à une vague, bronze, corps, invincibilité, tuer la vague, images par seconde).
Une partie où elle a servi n'est ni enregistrée, ni comptée pour les exploits.

## Régler

Aucune valeur d'équilibrage dans le code : `data/balance.json` (règles, ennemis, vagues, coûts) et
`data/content.json` (armes, faveurs, exploits, noms).
La progression est dans `user://profile.json` ; supprimer le fichier remet tout à zéro.
Sous Windows : `%APPDATA%\Godot\app_userdata\Molon Labe\`.

## Vérifier

```bash
tests/run.sh                                  # tous les tests
tools/balance.sh "idle average good" 1-3      # parties complètes du bot
xvfb-run -a -s "-screen 0 1920x1080x24" "$G" --path . --rendering-driver opengl3 --audio-driver Dummy \
  -s tools/capture.gd -- /dossier/existant [titre camp fin ...]   # captures de chaque écran
```

## Exporter pour Windows

```bash
mkdir -p build
"$G" --headless --path . --export-release Windows build/MolonLabe.exe
```

Un seul fichier, `build/MolonLabe.exe`. Les modèles d'export de Godot 4.8 doivent être installés
(éditeur : *Éditeur > Gérer les modèles d'exportation*).
