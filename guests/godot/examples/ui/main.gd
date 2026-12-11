extends Control
# A settings form saved with ConfigFile to user://settings.cfg (on gasm: a
# gasm:storage key, so it survives restarts natively and in the browser). Buttons click
# through theme sounds and the status line shrinks its font to fit (both Godot 4.8).

const PATH := "user://settings.cfg"
@onready var name_edit: LineEdit = %Name
@onready var music: CheckBox = %Music
@onready var volume: HSlider = %Volume
@onready var difficulty: OptionButton = %Difficulty
@onready var log_list: ItemList = %Log
@onready var status: Label = %Status

func _ready() -> void:
	# theme sounds (4.8): the theme's Button type covers CheckBox and OptionButton too
	var th := Theme.new()
	th.set_sound("pressed_sound", "Button", tone(880.0, 60))
	th.set_sound("hover_sound", "Button", tone(1760.0, 15))
	theme = th
	for d in ["Easy", "Normal", "Hard"]:
		difficulty.add_item(d)
	%Save.pressed.connect(save)
	%Reset.pressed.connect(reset)
	volume.value_changed.connect(func(v): %VolumeBar.value = v)
	# typed or pasted (gasm:clipboard: scripts/player-test.mjs pastes into it)
	name_edit.text_changed.connect(func(t): print("ui: name=%s" % t))
	load_settings()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(PATH)
	if err == OK:
		name_edit.text = cfg.get_value("player", "name", "")
		music.button_pressed = cfg.get_value("audio", "music", true)
		volume.value = cfg.get_value("audio", "volume", 50)
		difficulty.selected = cfg.get_value("game", "difficulty", 1)
		var saves: int = cfg.get_value("game", "saves", 0)
		status.text = "Loaded %s (saved %d times)" % [PATH, saves]
		print("ui: loaded settings, name=%s saves=%d" % [name_edit.text, saves])
	else:
		difficulty.selected = 1
		status.text = "No settings yet: type a name and press Save"
		print("ui: no settings (error %d)" % err)
	%VolumeBar.value = volume.value

func save() -> void:
	var cfg := ConfigFile.new()
	var old := ConfigFile.new()
	var saves := 1
	if old.load(PATH) == OK:
		saves = old.get_value("game", "saves", 0) + 1
	cfg.set_value("player", "name", name_edit.text)
	cfg.set_value("audio", "music", music.button_pressed)
	cfg.set_value("audio", "volume", volume.value)
	cfg.set_value("game", "difficulty", difficulty.selected)
	cfg.set_value("game", "saves", saves)
	var err := cfg.save(PATH)
	log_list.add_item("Saved '%s' (%s, volume %d)" % [name_edit.text, difficulty.get_item_text(difficulty.selected), volume.value])
	status.text = "Saved (%d) - restart to see it loaded" % saves if err == OK else "Save failed: %d" % err
	print("ui: saved name=%s err=%d saves=%d" % [name_edit.text, err, saves])

func reset() -> void:
	DirAccess.remove_absolute(PATH)
	log_list.add_item("Settings removed")
	status.text = "Removed %s" % PATH
	print("ui: removed")

# a short decaying sine, made in code (no audio file to import)
func tone(freq: float, ms: int) -> AudioStreamWAV:
	var rate := 22050
	var n := rate * ms / 1000
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var env := 1.0 - float(i) / n
		data.encode_s16(i * 2, int(sin(TAU * freq * i / rate) * env * env * 9000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
