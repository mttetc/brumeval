"""Écrit un plan JSON lisible : indentation par tabulations, petites listes sur une ligne."""

import json
import re


def dumps(data) -> str:
    text = json.dumps(data, ensure_ascii=False, indent="\t")

    def flatten(match):
        inner = re.sub(r"\s+", " ", match.group(0))
        inner = inner.replace("[ ", "[").replace(" ]", "]").replace("{ ", "{ ").replace(" }", " }")
        return inner if len(inner) <= 150 else match.group(0)

    # Listes et objets sans imbrication profonde : sur une ligne quand c'est court.
    for _ in range(3):
        text = re.sub(r"\[[^\[\]{}]*\]", flatten, text)
        text = re.sub(r"\[\s*(?:\[[^\[\]{}]*\]\s*,?\s*)+\]", flatten, text)
        text = re.sub(r"\{[^{}]*\}", flatten, text)
    return text + "\n"
