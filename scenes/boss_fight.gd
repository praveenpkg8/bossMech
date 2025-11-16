extends Node2D

@onready var _background: Node2D = $BossArenaBackground
@onready var _hero: Node = $PlayerHero
@onready var _boss: Node = $BossKnight
@onready var _hero_bar: ProgressBar = $UI/MarginContainer/VBoxContainer/HBoxContainer/HeroBox/HeroHealth
@onready var _boss_bar: ProgressBar = $UI/MarginContainer/VBoxContainer/HBoxContainer/BossBox/BossHealth
@onready var _phase_label: Label = $UI/MarginContainer/VBoxContainer/PhaseLabel
@onready var _status_label: Label = $UI/MarginContainer/VBoxContainer/StatusLabel
@onready var _telegraph_label: Label = $UI/MarginContainer/VBoxContainer/TelegraphLabel
@onready var _telegraph_timer: Timer = $UI/TelegraphTimer

func _ready() -> void:
	_position_characters()
	_connect_signals()

func _position_characters() -> void:
	var hero_spawn := _background.get_node_or_null("HeroSpawn") as Node2D
	var hero := _hero as Node2D
	if hero and hero_spawn:
		hero.global_position = hero_spawn.global_position

	var boss_spawn := _background.get_node_or_null("BossSpawn") as Node2D
	var boss := _boss as Node2D
	if boss and boss_spawn:
		boss.global_position = boss_spawn.global_position

func _connect_signals() -> void:
	if _hero:
		_hero.health_changed.connect(_on_hero_health_changed)
		_hero.died.connect(_on_hero_died)
		_on_hero_health_changed(_hero.max_health, _hero.max_health)

	if _boss:
		_boss.health_changed.connect(_on_boss_health_changed)
		_boss.phase_changed.connect(_on_boss_phase_changed)
		_boss.died.connect(_on_boss_died)
		if _boss.has_signal("attack_telegraph_started"):
			_boss.attack_telegraph_started.connect(_on_boss_telegraph)
		_on_boss_health_changed(_boss.max_health, _boss.max_health)
	if _telegraph_timer:
		_telegraph_timer.timeout.connect(_clear_telegraph)

func _on_hero_health_changed(current: int, max_value: int) -> void:
	_hero_bar.max_value = max_value
	_hero_bar.value = current

func _on_boss_health_changed(current: int, max_value: int) -> void:
	_boss_bar.max_value = max_value
	_boss_bar.value = current

func _on_boss_phase_changed(phase: int) -> void:
	_phase_label.text = "Boss Phase: %d" % phase

func _on_hero_died() -> void:
	_status_label.text = "Hero defeated!"

func _on_boss_died() -> void:
	_status_label.text = "Boss defeated!"

func _on_boss_telegraph(data: Object, phase: int) -> void:
	if _telegraph_label:
		_telegraph_label.text = "Boss telegraphing (Phase %d)" % phase
		_telegraph_label.visible = true
	if _telegraph_timer:
		_telegraph_timer.start()

func _clear_telegraph() -> void:
	if _telegraph_label:
		_telegraph_label.visible = false
		_telegraph_label.text = ""
