## Intentions du joueur pour un pas de simulation. Les booléens « edge » sont remis à zéro après chaque pas.
class_name BattleInput
extends RefCounted

var move := Vector2.ZERO      ## direction au sol, longueur ≤ 1
var aim := Vector2.RIGHT      ## direction de visée au sol, en unités du monde
var attack := false           ## maintenu
var block := false            ## maintenu
var heavy := false            ## maintenu : charge, frappe au relâchement
var dash := false             ## edge
var posture := ""             ## edge : "phalanx", "assault", "tortoise"
var line_here := false        ## edge
var javelins := false         ## edge
var wall := false             ## edge
var warcry := false           ## edge
var power1 := false           ## edge
var power2 := false           ## edge


func clear_edges() -> void:
	dash = false
	posture = ""
	line_here = false
	javelins = false
	wall = false
	warcry = false
	power1 = false
	power2 = false
