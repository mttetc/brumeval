## État de la partie en cours : héros, heure du monde, lieu, jauge d'Élan.
class_name GameSession
extends RefCounted

var hero: Hero
var clock := GameClock.new()
var boost := BoostGauge.new()
var place: String = "brumeval"
