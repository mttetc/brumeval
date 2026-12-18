# Interface

L'interface suit la direction d'Octopath Traveler II : bandes sombres qui s'estompent,
filets clairs, texte crème, or pour ce qui est actif. Rien n'est dessiné en dur dans les
écrans : ils assemblent les pièces du kit et lisent leurs listes dans `content/`.

## Le kit (`src/presentation/ui/`)

| Pièce | Rôle |
| --- | --- |
| `UiTheme` | Couleurs (`TEXT`, `MUTED`, `FAINT`, `GOLD`, `ACCENT`…), polices par rôle (`title`, `body`, `bold`, `numbers`), `label()`, `icon()`, `glyph()`, `plate()`, thème Godot commun. |
| `UiBand` | Bande sombre qui s'estompe d'un côté, avec ou sans filets. Fond de presque tout. |
| `UiRule` | Filet fin avec losanges, pour séparer. |
| `UiBar` | Jauge animée (PV des ennemis et du boss). |
| `UiPointer` | Main pointée qui suit le focus dans les menus. |
| `UiShield` | Boucliers et faiblesses au-dessus des ennemis. |
| `MenuTab` | Onglet du menu (glyphe, libellé, état courant). |
| `PromptBar` | Barre du bas avec les touches à presser, au clavier ou à la manette. |
| `DockButton`, `MenuDock` | Dock en bas à droite pendant le jeu. |
| `LootIcon`, `LootFeed` | Icône d'objet (vrai sprite, fond de rareté, élément) et notifications de butin. |

## Données

- `content/controls.json` : touches par action, noms affichés, aide, barre de compétences,
  et le dock (`dock` : page, libellé, glyphe, action). Ajouter une entrée au dock suffit à
  créer le bouton et son raccourci ; la page est désignée par son `id` dans `PauseMenu`.
- `content/rarities.json`, `content/grid_mods.json` : couleurs et libellés du butin et du
  sphérier.

## Icônes et glyphes (`tools/icongen/`)

Les dessins viennent de game-icons.net (CC BY 3.0, auteur crédité dans
`assets/ui/CREDITS.md`). `tools/icongen/icons.json` décrit :
- `icons` : icônes de compétences, chacune avec son dessin et son école ;
- `schools` : couleurs d'une école (fond, lueur, remplissage, contour) ;
- `glyphs` : pictogrammes plats du menu et du HUD ;
- `cursors` : curseurs de souris et leur point chaud.

Pour ajouter une icône : copier son SVG depuis une copie de game-icons, l'inscrire dans
`icons.json`, puis lancer

```
uv run --quiet tools/icongen/build.py --source <copie de game-icons>
```

Les SVG utilisés sont gardés dans `tools/icongen/svg/` ; sans nouveau dessin, `--source`
est inutile. Le style reste plat : pas de relief.
