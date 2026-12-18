## Ce qui s'est passé quand une attaque a touché. Lu par la présentation.
class_name HitResult
extends RefCounted

var amount: float = 0.0
var healed: bool = false
var critical: bool = false
var weakness: bool = false
var just_broke: bool = false
var target_was_broken: bool = false
var killed: bool = false
var boost_pips: int = 0
## Dégâts bus par un voile avant d'atteindre les PV.
var absorbed: float = 0.0
## Achevé par une exécution.
var executed: bool = false
