class_name GameSession
extends RefCounted

var hero: Hero
var clock := GameClock.new()
var boost := BoostGauge.new()
var place: String = "brumeval"
