#!/bin/sh
# Vérifie la syntaxe et les types de tous les scripts GDScript du projet.
cd "$(dirname "$0")/.." || exit 1
status=0
for f in $(find src tests -name '*.gd'); do
	out=$(godot --headless --path . --check-only --script "res://$f" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|Compile Error" | grep -v "depended scripts" | grep -v "Identifier not found: App")
	if [ -n "$out" ]; then echo "== $f"; echo "$out"; status=1; fi
done
# Les scripts qui dépendent de l'autoload App ne se vérifient qu'en lançant le jeu.
# (Une musique encore en lecture à la fermeture forcée est signalée comme fuite : sans effet.)
out=$(godot --headless --path . --quit-after 120 2>&1 | grep -E "SCRIPT ERROR|ERROR|Parse Error" | grep -v "resources still in use at exit")
if [ -n "$out" ]; then echo "== lancement"; echo "$out"; status=1; fi
exit $status
