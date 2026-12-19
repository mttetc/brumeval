# Passation (19 décembre 2026)

Point d'étape pour reprendre le travail sans contexte. À lire avec `docs/DIRECTION.md`
(direction et backlog complet), `docs/ARCHITECTURE.md` et `docs/INTERFACE.md`.

## 1. État de `main`

Tout est poussé sur `github.com/mttetc/brumeval`, branche `main`. Derniers commits :

| Commit | Contenu |
|---|---|
| `b537fa7` | Sphérier, première étape : talents, nouvelles compétences, textures, sons (la vue suit) |
| `0c96a19` | Musiques originales du village et de la forêt, enchaînement des versions |
| `222328c` | Planches de personnages régénérées (visages, frange, textures, tenues par classe) |
| `14ce22c` | Générateur de personnages repris d'après OT2, dock de menus en bas à droite |
| `eb5a130` | Teinte par zone (été, automne, hiver) |
| `ef3a5f7` | Aura de charge en pixels |
| `7eafd5a` | Armes enchantées (la lame brûle, crépite, gèle) |

`tools/check.sh` est propre, `tools/test.sh` : 60 tests verts.

## 2. En cours : refonte du sphérier (demande du 19 décembre)

Demande : plein écran ; plus complexe ; gros nœuds qui changent le jeu (éclaboussure, effets
sur les stats, éléments) ; compétences à aller chercher ; voir d'un coup d'œil les gains
(+30 PV, +3 Attaque) ; tout plus gros, texturé, dans le style de l'interface ; sons quand on
choisit et quand on valide.

### Fait (commit `b537fa7`)
- **Mécaniques** (`src/domain/progression/passives.gd`, testées) : `splash`, `chain`,
  `imbue_<élément>`, `convert_<stat>_to_<stat>`, `pierce`, `projectiles`, `kill_burst`,
  `kill_heal`, `thorns`, `opening`. Effets en jeu : `src/presentation/combat/grid_mechanics.gd`
  (coups secondaires dérivés du coup d'origine, compteur de profondeur contre les boucles),
  branchés dans `combat_director.gd`, `projectile.gd`, `player.gd` (`weapon_elements()` :
  l'élément imprégné fait briller la lame). Riposte : `CombatService.retaliate`.
- **Contenu** (`tools/gridgen/spec.json` puis `uv run --quiet tools/gridgen/build.py`) :
  3 talents par secteur (24), 3 compétences par secteur de classe (voie centrale, crans 1, 5
  et 9), réglages des mécaniques (`mechanics`), tailles des nœuds (`layout.sizes`), contrôle
  d'espacement. Libellés dans `content/grid_mods.json` (`format_one` pour le singulier).
- **8 compétences** dans `content/attacks.json` : `lame_wave`, `lame_execute`, `arc_meteor`,
  `arc_blizzard`, `hunt_storm`, `hunt_snipe`, `clerc_wave`, `clerc_grace`. Icônes et icônes de
  talents dans `tools/icongen/icons.json` (dessins game-icons, copie locale ci-dessous).
- **Textures** : `uv run --quiet --script tools/gridgen/art.py` → `assets/ui/grid/`
  (`orb`, `orb_gloss`, `frame_minor|notable|talent|keystone|skill|start`, `halo`,
  `link_idle`, `link_lit`). Les orbes sont en niveaux de gris, teintés à l'exécution.
- **Sons** : `grid_hover`, `grid_node`, `grid_major`, `grid_open`, `grid_close`, `grid_deny`,
  `grid_reset` (Kenney CC0, `tools/audiogen/sfxbank.py`). `Sfx.play_ui` accepte un `pitch`.
- **Aperçu des stats** : `HeroService.stats_with(hero, chemin)`.

### Reste à faire (dans cet ordre)
1. **Ciel** : `src/presentation/ui/menu/sphere_grid_sky.gdshader` sur un `ColorRect` placé
   derrière la vue : dégradé nuit, nébuleuse fbm teintée par secteur selon l'angle
   (uniformes `sector_colors[8]`, `sector_angles[8]`), étoiles qui scintillent, parallaxe
   avec `center` et `zoom` de la vue, vignette. La vue ne peint plus de fond.
2. **Réécrire `sphere_grid_view.gd`** :
   - `UNIT` d'environ 64 px ; rayon = `grid.sizes[kind] * UNIT * zoom` ;
   - liens en quads texturés (`draw_polygon` avec UV, `texture_repeat` activé) : sillon
     `link_idle`, `link_lit` doré qui défile pour l'acquis, couleur d'accent qui pulse pour
     le chemin prévu ;
   - nœud : halo (acquis, ou faible pour talents et clés), orbe teinté par l'état (acquis,
     prévu, atteignable, verrouillé), glyphe de la stat sur l'orbe, monture texturée par-dessus ;
     compétences et talents : icône découpée en disque (`draw_polygon` circulaire avec UV) ;
   - textes : montant (« +30 ») sous chaque sphère au-delà d'un seuil de zoom, police
     `numbers`, couleur de la stat, contour sombre (`draw_string_outline`) ; noms des talents
     et clés en Cinzel ; noms des secteurs quand on dézoome ;
   - curseur : coins dorés comme `DockButton`, plus la main ; plus d'anneaux procéduraux ;
   - **choisir puis valider** : survol = son `grid_hover` (limité) ; clic ou Entrée = choisir
     (chemin et aperçu figés) ; second clic ou Entrée = valider ; Échap ou clic droit annule ;
   - acquisition : les sphères du chemin s'allument une à une (éclair de halo), son
     `grid_node` dont la hauteur monte à chaque sphère, puis `grid_major` si le chemin contient
     un talent, une compétence ou une clé, sinon `unlock` ; refus : `grid_deny`.
3. **Réécrire `sphere_grid_page.gd`** en plein écran : bandeau en haut à gauche (titre,
   points) ; à droite, les 8 stats avec valeur actuelle et écart prévu en vert ou rouge
   (`stats_with`), puis la liste des talents acquis ; en bas à gauche, la fiche du nœud
   (nom, type, effets avec glyphes, texte, coût et état) ; bouton Réinitialiser
   (`grid_reset`).
4. **Plein écran dans `PauseMenu`** : `MenuPage.fullscreen()`. Une page plein écran cache
   l'en-tête, les onglets et le panneau de droite ; Échap revient à la page d'avant si on
   venait des onglets, sinon ferme le menu ; sons `grid_open` et `grid_close`. Mettre
   « Statut » en premier onglet pour que le menu ne s'ouvre pas directement sur le sphérier.
   Zoom à la manette (gâchettes) et au clavier (+ et −) via `content/controls.json`.
5. Captures (`--screen=pause --page=<index> --grid=... --level=20`), vérifier
   chevauchements et lisibilité, puis mettre à jour `docs/DIRECTION.md` (§ Sphérier) et
   `docs/INTERFACE.md`.

## 3. Essaim d'agents (worktrees)

Quatre agents ont travaillé chacun dans son worktree, à partir de `14ce22c`. Ils commitent sur
leur branche sans pousser. Les limites d'usage les ont interrompus deux fois ; ils ont été
relancés.

| Branche | Worktree | Mission |
|---|---|---|
| `worktree-agent-a48c4e276993ff977` | `.claude/worktrees/agent-a48c4e276993ff977` | Classe **Voleur** complète : Énergie, points de combo, famille Dague, ThiefKit, mécaniques cachées (dans le dos ×2,5, vol à la tire, poison cumulable), tenue, icônes, départ et compétence dans le secteur `voleur` |
| `ui-ecrans-ot2` | `.claude/worktrees/ui-ecrans-ot2` | **Terminé, à relire et fusionner** (commit `4433c31`, 69 tests verts) : écran titre, création du personnage (le héros tourne à la demande avec Z et X), trois emplacements de sauvegarde avec portrait, écran d'options ; kit `UiScreen`, `UiEntry`, `UiChoice`, `UiNameField`, `UiText` ; textes dans `content/screens.json`. Captures : `$SP/swarm/ui/final/`. Il touche aussi `pause_menu.gd`, `game_world.gd`, `controls.json`, `ui_theme.gd`, à fusionner **avant** de modifier `PauseMenu` pour le plein écran. Restes : options non accessibles depuis le menu pause, pas de clavier à l'écran pour le nom à la manette |
| `worktree-agent-a082b2c73903a3c86` | `.claude/worktrees/agent-a082b2c73903a3c86` | Remplacer les `Fx.ring` par des effets texturés ; puis **affiner les effets et les textes de combat** (chiffres, FAIBLESSE, impacts, traînées : l'utilisateur les trouve « cheap ») ; puis sac limité et jeter un objet, `loot_luck` du golem |
| `worktree-agent-a540e609f207e4f17` | `.claude/worktrees/agent-a540e609f207e4f17` | Vie du village : activités des PNJ (forgeron à l'enclume…), bulles d'émotion, puis végétation et ruisseau |

**Fusion** : relire leurs captures (`$SP/swarm/<sujet>/`), fusionner une branche à la fois
dans `main`, puis lancer `godot --headless --path . --import`, `tools/check.sh` et
`tools/test.sh` après chaque fusion. Conflits attendus :
- `tools/gridgen/spec.json` et `content/grid.json` (Voleur) : garder la nouvelle disposition,
  reprendre le départ et la compétence du Voleur dans `skills`, puis régénérer `grid.json` ;
- `combat_director.gd` (Voleur, effets) : garder l'appel à `GridMechanics` ;
- `fx.gd` (effets) ;
- `assets/sprites` (Voleur, PNJ) : régénérer les planches après fusion plutôt que de
  choisir un côté.

Supprimer les worktrees fusionnés (`git worktree remove`).

## 4. Ensuite : demandes de l'utilisateur, par ordre

1. **Focus sur les personnages en général**, annoncé pour après ce lot. Base : analyse des
   références OT2 (tête d'environ 15 px sur un corps de 50 à 60, yeux bas avec cils sombres,
   cheveux en 5 tons, tissus texturés, contours colorés). Générateur : `tools/spritegen/`
   (`humanoid.py`, `render.py`, `palette.py`), aperçu rapide avec `preview.py`.
2. Effets et textes de combat plus fins (confié à l'agent des effets, à vérifier).
3. Nouvelles classes (DIRECTION §7) : Nécromancien, Moine, Chevalier ont un secteur au
   sphérier sans classe ; chacune avec deux évolutions et des mécaniques cachées.
4. Interface restante en style OT2 : mini-carte, notifications.
5. Plus tard : éléments et statuts des phases B et C (`docs/brouillons/`), raccourcis de la
   barre à la manette, vie du village (suite).

**Questions sans réponse** (à poser avant d'agir) : publier des binaires en release GitHub ;
choix de la licence ; « online » au sens multijoueur réel ou non.

## 5. Règles et outils

- L'utilisateur écrit en français ; réponses en français. Pas de commentaires dans le code,
  architecture hexagonale, rien en dur (données dans `content/`), textes du jeu en français.
- Commits avec l'e-mail noreply déjà configuré, terminés par la ligne Co-Authored-By.
- Ne jamais arrêter un Godot qu'on n'a pas lancé (l'utilisateur joue souvent depuis l'éditeur).
- Ressources gratuites seulement (CC0 de préférence, CC-BY/OFL avec crédit). Jamais
  d'OpenGameArt. Aucune ressource d'Octopath dans le dépôt (références pour l'analyse seulement).
- `~/Downloads` contient aussi des documents personnels : n'ouvrir que les fichiers du jeu.
  Les copier chacun dans un dossier vide du scratchpad avant de les lire.
- Scratchpad : `/private/tmp/claude-501/s/292824556795/scratchpad` (`$SP`). Sources utiles :
  - `$SP/dl_icons/x/icons-master` : copie locale de game-icons, pour `tools/icongen/build.py --source` ;
  - `$SP/sfx_sources` : packs de sons pour `tools/audiogen/sfxbank.py --sources` ;
  - `$SP/ref_ui_png` : références d'interface d'OT2.
- Godot : `/opt/homebrew/bin/godot`. Après un nouveau fichier ou une nouvelle `class_name` :
  `godot --headless --path . --import`.
- Captures : `godot --path . --always-on-top -- --play --map=<brumeval|arena> --job=<id>
  [--level=N] [--hour=H] [--at=x,z] [--grid=a,b] [--weapon=base:rareté:élément] [--bot]
  --capture=<png> --capture-delay=S [--capture-count=N --capture-every=S]`. Pour un écran
  du menu : `--screen=pause --page=<index>`. `--always-on-top` est obligatoire (sinon la
  capture bloque).
- Musiques fournies : `uv run --script tools/audiogen/import_music.py <fichier> <piste>`
  (une piste `x_2` s'enchaîne avec `x`).
