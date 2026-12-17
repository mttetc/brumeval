#!/bin/sh
# Lance les tests unitaires sans fenêtre. Code de sortie non nul si un test échoue.
cd "$(dirname "$0")/.." && exec godot --headless --path . -d -s addons/gut/gut_cmdln.gd -gexit "$@"
