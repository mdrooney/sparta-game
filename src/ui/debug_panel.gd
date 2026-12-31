## Mise au point (F1). Seul endroit de l'interface qui modifie la simulation ; la partie n'est alors plus enregistrée.
class_name DebugPanel
extends PanelContainer

signal used
signal acted

var campaign: Campaign
var invincible := false

var _wave: SpinBox


func _ready() -> void:
	theme = UiKit.theme
	position = Vector2(1560, 240)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var l := Label.new()
	l.text = "MISE AU POINT"
	v.add_child(l)
	_wave = SpinBox.new()
	_wave.min_value = 1
	_wave.max_value = 60
	_wave.value = 5
	v.add_child(_wave)
	for b: Array in [["Aller à cette vague", func() -> void: jump(int(_wave.value))], ["+500 bronze", func() -> void: campaign.bronze += 500.0],
			["50 corps", func() -> void: campaign.sim.corpses += 50.0], ["Invincibilité", func() -> void: invincible = not invincible], ["Tuer la vague", kill_wave]]:
		# Souris seulement : sinon Espace, qui rue, activerait aussi le bouton.
		var btn := UiKit.button(v, b[0], Rect2(0, 0, 260, 42), _run.bind(b[1]), 20)
		btn.focus_mode = Control.FOCUS_NONE
	hide()


func _run(action: Callable) -> void:
	used.emit()
	action.call()
	acted.emit()


func apply() -> void:
	if invincible:
		campaign.sim.aegis_time = 0.5


func kill_wave() -> void:
	var s := campaign.sim
	s.spawn_queue.clear()
	for i in range(BattleSim.FOE, s.foes_hi):
		s.hurt(i, 1e9, s.x[i] - 1.0, s.y[i], -1)


func jump(n: int) -> void:
	if campaign.phase == Campaign.Phase.OVER:
		return
	if campaign.phase == Campaign.Phase.BATTLE:
		kill_wave()
		campaign.sim.end_wave()
	campaign.offer.clear()
	campaign.wave = n - 1
	campaign.phase = Campaign.Phase.CAMP
	campaign.start_wave()
