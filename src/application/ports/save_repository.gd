@abstract
class_name SaveRepository
extends RefCounted


@abstract func write(slot: int, data: Dictionary) -> Error
@abstract func read(slot: int) -> Dictionary
@abstract func has(slot: int) -> bool
