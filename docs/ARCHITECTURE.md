# Architecture

Hexagonale (ports et adaptateurs), adaptée à un jeu temps réel.

```
presentation (scènes Godot) ──► application (cas d'usage) ──► domain (règles)
        │                              │
        │                              └── ports (interfaces abstraites)
        │                                        ▲
        └──────── main/app.gd ──── branche ──────┴── adapters (JSON, fichiers)
```

## Règles

1. **Le domaine est pur.** Des `RefCounted` sans scène, sans entrée clavier, sans fichier.
   Il décide des dégâts, du bouclier, de l'Élan, des niveaux, du sphérier, de l'heure et des
   routines. L'aléatoire lui est passé en paramètre, donc tout est testable.
2. **L'application orchestre.** Les cas d'usage (`HeroService`, `CombatService`, `SaveService`)
   utilisent le domaine et ne parlent au monde extérieur que par des ports
   (`ContentCatalog`, `SaveRepository`), déclarés `@abstract`.
3. **Les adaptateurs implémentent les ports.** `JsonContentCatalog` lit `content/`,
   `JsonFileSaveRepository` écrit dans `user://saves`. Changer de format ne touche qu'eux.
4. **La présentation pilote.** Les scènes gèrent ce qui est propre au temps réel : physique,
   déplacement, animation, effets, caméra, interface. Quand une règle est en jeu (un coup
   touche, une sphère est acquise), elles appellent un cas d'usage via `App`.
5. **`App` est la seule racine de composition.** C'est le seul endroit qui instancie les
   adaptateurs.

`tests/unit/test_architecture.gd` vérifie les règles 1 et 2 à chaque lancement des tests.

## Ce qui reste volontairement dans la présentation

Le mouvement, les collisions, les fenêtres d'attaque et l'IA de déplacement des ennemis
vivent dans les nœuds Godot : les en sortir n'apporterait que du code de plomberie. La
frontière est la décision de règle, pas la frame.
