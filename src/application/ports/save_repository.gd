## Port : lecture et écriture des sauvegardes.
@abstract
class_name SaveRepository
extends RefCounted


@abstract func write(slot: int, data: Dictionary) -> Error
## Renvoie un dictionnaire vide si l'emplacement est libre ou illisible.
@abstract func read(slot: int) -> Dictionary
@abstract func has(slot: int) -> bool
