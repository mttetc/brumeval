# Les Cendres de Brumeval

Action JRPG en HD-2D : pixel art japonais dans des décors 3D éclairés, combat en temps réel
dans l'esprit de Trial of Mana et Sword of Mana. Fait avec [Godot 4.8](https://godotengine.org).

Statut : prototype jouable en construction.

## Lancer

```sh
godot --path .                 # jouer
godot --path . -e              # ouvrir l'éditeur
./tools/test.sh                # tests unitaires (GUT)
./tools/export.sh              # build/brumeval.dmg et build/brumeval.exe
```

## Organisation

Architecture hexagonale, détaillée dans [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

| Dossier | Rôle |
|---|---|
| `src/domain` | Règles du jeu, pures : stats, combat, bouclier, talents, heure, routines |
| `src/application` | Cas d'usage et ports (interfaces) |
| `src/adapters` | Implémentations des ports : contenu JSON, sauvegardes |
| `src/presentation` | Scènes Godot : acteurs, monde, effets, interface, son |
| `src/main` | Racine de composition (autoload `App`) |
| `content` | Données du jeu en JSON : jobs, attaques, talents, ennemis, PNJ |
| `assets` | Sprites, textures, musique, polices (générés par `tools/`) |
| `tools` | Générateurs de sprites et de musique, scripts de test et d'export |
| `tests` | Tests unitaires GUT, dont un test qui fait respecter l'architecture |

## Crédits

- Moteur : Godot Engine (MIT).
- Tests : [GUT](https://github.com/bitwes/Gut) (MIT), dans `addons/gut`.
