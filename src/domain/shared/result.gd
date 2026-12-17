## Résultat d'un cas d'usage : une valeur, ou un code d'erreur lisible.
class_name Result
extends RefCounted

var value: Variant
var error: String


static func ok(result_value: Variant = null) -> Result:
	var result := Result.new()
	result.value = result_value
	return result


static func fail(error_code: String) -> Result:
	var result := Result.new()
	result.error = error_code
	return result


func is_ok() -> bool:
	return error.is_empty()
