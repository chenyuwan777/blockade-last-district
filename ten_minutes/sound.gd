extends Node3D

# The close sounds share the early reflections of a small, hard-floored room.
# The beds are spatial. The TV announcer, sink and open window have their own positions.
const RATE := 16000
const TV_AT := Vector3(0.3, 1.15, -3.25)
const SINK_AT := Vector3(4.4, 1.08, -3.52)
const FRIDGE_AT := Vector3(5.6, 0.62, -2.9)
const WINDOW_AT := Vector3(-3.5, 2.0, -4.45)
const PATIO_AT := Vector3(-2.8, 1.8, -2.8)

var sounds: Dictionary = {}
var cues: Array[AudioStreamPlayer] = []
var cue_index := 0
var television: AudioStreamPlayer3D
var kitchen: AudioStreamPlayer3D
var refrigerator: AudioStreamPlayer3D
var outside_air: AudioStreamPlayer3D
var sink_fidget: AudioStreamPlayer3D
var neighbor: AudioStreamPlayer3D
var room_noise := RandomNumberGenerator.new()
var last_ambient := ""
var indoors := true
var tv_lowered := false
var muted := false
var to_tv := 0.8
var to_sink := 3.0
var to_window := 4.0
var voice_enabled := false
var voice_id := ""
var owns_speech := false

func _ready() -> void:
	room_noise.seed = 197966
	for key in ["step","cloth","fabric","message","buzz","keys","knock","plate","latch","shutter","crack","hood","fridge","air"]:
		sounds[key] = _sample(key)
	for i in 4:
		sounds["radio%d" % i] = _murmur(5037 + i * 379, false)
		sounds["outside%d" % i] = _murmur(8665 + i * 173, true)
	sounds["call"] = sounds["outside0"]
	television = _spatial(TV_AT, -15, 3.1)
	kitchen = _spatial(SINK_AT, -17, 3.4)
	refrigerator = _spatial(FRIDGE_AT, -18, 2.3)
	outside_air = _spatial(WINDOW_AT, -25, 3.2)
	sink_fidget = _spatial(SINK_AT, -21, 2.9)
	neighbor = _spatial(WINDOW_AT, -24, 3.0)
	_loop(kitchen, "hood")
	_loop(refrigerator, "fridge")
	_loop(outside_air, "air")
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		cues.append(p)

func _spatial(at: Vector3, level: float, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.position = at
	player.volume_db = level
	player.unit_size = reach
	player.max_distance = 21
	player.attenuation_filter_cutoff_hz = 3800
	player.attenuation_filter_db = -11
	add_child(player)
	return player

func _loop(player: AudioStreamPlayer3D, key: String) -> void:
	player.stream = sounds[key]
	player.play()

func _process(delta: float) -> void:
	if owns_speech and _silenced():
		stop_speech()
	if muted:
		return
	if indoors:
		to_tv -= delta
		to_sink -= delta
		if to_tv <= 0 and not television.playing:
			var clip := "radio%d" % room_noise.randi_range(0,3)
			if clip == last_ambient:
				clip = "radio%d" % ((int(clip.right(1)) + 1) % 4)
			_play_at(television,clip,-30 if tv_lowered else -15,0.97,1.03)
			last_ambient = clip
			to_tv = room_noise.randf_range(2.1,4.1)
		if to_sink <= 0:
			var choice := room_noise.randi_range(0,3)
			_play_at(sink_fidget, ["plate","fabric","plate","latch"][choice], -22.5,0.88,1.02)
			to_sink = room_noise.randf_range(5.1,11.4)
	to_window -= delta
	if to_window <= 0:
		_play_at(neighbor,"outside%d" % room_noise.randi_range(0,3),-28 if indoors else -17,0.93,1.04)
		to_window = room_noise.randf_range(6.2,13.0) if indoors else room_noise.randf_range(3.7,7.6)

func _play_at(player: AudioStreamPlayer3D, key: String, level: float, low: float, high: float) -> void:
	player.stream = sounds[key]
	player.volume_db = level
	player.pitch_scale = room_noise.randf_range(low,high)
	player.play()

func house_active(value: bool) -> void:
	if indoors != value:
		neighbor.stop()
		to_window = 1.3
		to_tv = 0.45
	indoors = value
	_apply_beds()
	if not value:
		television.stop()
		sink_fidget.stop()
	outside_air.position = WINDOW_AT if indoors else PATIO_AT
	neighbor.position = WINDOW_AT if indoors else PATIO_AT + Vector3(1.7,0.0,0.5)
	outside_air.volume_db = -25.0 if indoors else -15.5

func _apply_beds() -> void:
	for player in [kitchen,refrigerator]:
		player.stream_paused = muted or not indoors
	outside_air.stream_paused = muted

func tv_quiet(value: bool) -> void:
	tv_lowered = value
	television.volume_db = -30.0 if value else -15.0

func play(id: String, volume := -8.0) -> void:
	if muted or not sounds.has(id) or cues.is_empty():
		return
	var p := cues[cue_index]
	cue_index = (cue_index + 1) % cues.size()
	p.stream = sounds[id]
	p.volume_db = volume
	p.pitch_scale = room_noise.randf_range(0.91,1.08) if id in ["step","fabric","cloth","keys","plate","knock"] else 1.0
	p.play()

func set_muted(value: bool) -> void:
	muted = value
	if not is_instance_valid(kitchen):
		return
	_apply_beds()
	if value:
		television.stop()
		sink_fidget.stop()
		neighbor.stop()
		for player in cues:
			player.stop()
		stop_speech()

func _silenced() -> bool:
	return muted or AudioServer.is_bus_mute(0) or AudioServer.get_bus_volume_db(0) <= -79.0

func set_voice_enabled(value: bool) -> bool:
	voice_enabled = false
	stop_speech()
	if not value:
		return false
	if DisplayServer.get_name() == "headless" or not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	var available := DisplayServer.tts_get_voices_for_language("zh")
	if available.is_empty():
		return false
	voice_id = available[0]
	voice_enabled = true
	return true

func speak_line(speaker: String, line: String) -> void:
	if not voice_enabled or voice_id.is_empty() or _silenced() or line.strip_edges().is_empty():
		return
	if speaker == "暂停":
		return
	var volume := clampi(roundi(db_to_linear(AudioServer.get_bus_volume_db(0)) * 76.0),1,100)
	DisplayServer.tts_speak(line.strip_edges(),voice_id,volume,1.0,1.0,0,true)
	owns_speech = true

func stop_speech() -> void:
	if owns_speech:
		DisplayServer.tts_stop()
		owns_speech = false

func _exit_tree() -> void:
	stop_speech()

func _pulse(t: float, hit: float, decay: float) -> float:
	var age := t - hit
	if age < 0:
		return 0.0
	return (1.0-exp(-age*1200.0))*exp(-age*decay)

func _sample(id: String) -> AudioStreamWAV:
	var durations := {
		"step":0.27,"cloth":0.30,"fabric":0.41,"message":0.36,"buzz":0.56,
		"keys":0.52,"knock":0.55,"plate":0.52,"latch":0.34,"shutter":0.27,
		"crack":0.48,"hood":3.0,"fridge":3.0,"air":4.0
	}
	var length: float = durations[id]
	var looped := id in ["hood","fridge","air"]
	var n := roundi(RATE*length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 411 + id.hash()
	var low := 0.0
	var slow := 0.0
	var previous := 0.0
	for i in n:
		var t := float(i)/RATE
		var w := rng.randf_range(-1,1)
		low += (w-low)*0.19
		slow += (w-slow)*0.023
		var mid := low-slow
		var edge := w-previous
		previous = w
		var v := 0.0
		match id:
			"step":
				var heel := _pulse(t,0.009,38.0)
				var toe := _pulse(t,0.088,34.0)
				var scuff := _pulse(t,0.055,12.0)
				v = heel*(0.40*sin(TAU*80.0*t)+0.67*slow)+toe*(0.24*sin(TAU*126.0*t)+0.34*mid)+scuff*(0.17*mid+0.017*edge)
			"cloth","fabric":
				var rub := _pulse(t,0.012,14)+0.64*_pulse(t,0.135 if id=="cloth" else 0.212,16)
				v = (mid*0.69 + edge*0.042)*rub*(0.66+0.34*sin(TAU*24*t+9*slow))
			"keys":
				var jingle := _pulse(t,0.012,21)+0.75*_pulse(t,0.100,19)+0.44*_pulse(t,0.188,17)
				v = jingle*(0.18*sin(TAU*1933*t)+0.13*sin(TAU*2861*t)+0.095*sin(TAU*4219*t)+0.09*mid)
				v += _pulse(t,0.07,55)*(0.22*mid+0.07*sin(TAU*368*t))
			"plate":
				var rim := _pulse(t,0.008,15)+0.42*_pulse(t,0.118,18)
				v = rim*(0.23*sin(TAU*1131*t)+0.14*sin(TAU*2463*t)+0.067*sin(TAU*3814*t))
				v += _pulse(t,0.06,37)*(0.24*sin(TAU*167*t)+0.18*mid)
			"knock":
				var knocks := _pulse(t,0.012,25)+0.77*_pulse(t,0.263,30)
				v = knocks*(0.33*sin(TAU*128*t)+0.18*sin(TAU*262*t)+0.08*sin(TAU*476*t))+(_pulse(t,0.012,99)+_pulse(t,0.263,100))*mid*0.53
			"buzz","message":
				var tap := smoothstep(0.008,0.035,t)*(1-smoothstep(0.155,0.202,t))
				if id=="buzz":
					tap += smoothstep(0.27,0.30,t)*(1-smoothstep(0.42,0.48,t))
				var rot := TAU*(103*t+1.5*t*t)
				v = tap*(0.20*sin(rot)+0.095*sin(2*rot)+0.12*mid*(0.5+0.5*sin(rot)))
				if id=="message":
					v += _pulse(t,0.045,24)*(0.13*sin(TAU*1485*t)+0.055*sin(TAU*2969*t))
			"latch","shutter":
				var click := _pulse(t,0.014,84)
				var release := _pulse(t,0.132 if id=="latch" else 0.085,73)
				var strike := click+0.78*release
				var body := 183.0 if id=="latch" else 358.0
				v = strike*(0.37*sin(TAU*body*t)+0.16*sin(TAU*body*2.66*t)+0.59*mid)+0.15*edge*_pulse(t,0.074,110)
				if id=="latch":
					v += _pulse(t,0.194,27)*(0.17*sin(TAU*93*t)+0.19*slow)
			"crack":
				v = _pulse(t,0.011,30)*(0.48*sin(TAU*85*t)+0.36*mid)+_pulse(t,0.012,90)*(0.32*w+0.22*sin(TAU*223*t))
				v += (_pulse(t,0.076,53)+0.55*_pulse(t,0.129,75))*(0.22*mid+0.10*sin(TAU*1138*t))
			"hood":
				var draft := 0.88 + 0.12*sin(TAU*t/length)
				v = draft*(0.74*slow+0.29*mid)+0.052*sin(TAU*84*t)+0.016*sin(TAU*252*t)
			"fridge":
				v = 0.136*sin(TAU*50*t)+0.071*sin(TAU*100*t+0.31)+0.021*sin(TAU*150*t)
				v += (0.78+0.22*sin(TAU*t/length))*slow*0.33
			"air":
				v = (0.67+0.12*sin(TAU*t/length))*(0.68*slow+0.13*mid)+0.024*sin(TAU*73*t)
		samples[i] = v
	return _wav(samples,looped,not looped)

func _murmur(seed_value: int, distant: bool) -> AudioStreamWAV:
	# A glottal pulse filtered through two moving voice resonances. Uneven syllables,
	# room noise and a narrow passband give the impression of speech through a wall.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := roundi(RATE*rng.randf_range(1.16,2.13))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var start := 0
	var phase := 0.0
	var wall := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	while start<n:
		var syllable := minf(float(n-start)/RATE,rng.randf_range(0.114,0.225))
		var count := mini(n-start,maxi(1,roundi(RATE*syllable)))
		var f0 := rng.randf_range(160,208) if distant else rng.randf_range(103,137)
		var pitch_slide := rng.randf_range(-24,17)
		var formant_a := rng.randf_range(440,690)
		var formant_b := rng.randf_range(1080,1780)
		var pole_a := 2.0*0.954*cos(TAU*formant_a/RATE)
		var pole_b := 2.0*0.93*cos(TAU*formant_b/RATE)
		var breath := rng.randf_range(0.03,0.12)
		for j in count:
			var u := float(j)/count
			phase = fposmod(phase+(f0+pitch_slide*u)/RATE,1.0)
			var throat := maxf(0.0,1.0-phase*8.0)
			var source := (throat-0.063) + rng.randf_range(-breath,breath)*(1.0-u)
			var a := source + pole_a*a1 - 0.954*0.954*a2
			var b := source + pole_b*b1 - 0.93*0.93*b2
			a2 = a1
			a1 = a
			b2 = b1
			b1 = b
			var env := smoothstep(0,0.12,u)*(1.0-smoothstep(0.57,1.0,u))
			var signal_v := 0.125*a + 0.082*b + 0.045*source
			wall += (signal_v-wall)*(0.21 if distant else 0.35)
			samples[start+j] = 0.68*tanh(1.38*wall)*env
		var gap := rng.randf_range(0.012,0.073)
		if rng.randf()<0.21:
			gap += rng.randf_range(0.08,0.22)
		start += count+maxi(1,roundi(gap*RATE))
	return _wav(samples,false,false)

func _wav(samples: PackedFloat32Array, looped: bool, small_room: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	var n := samples.size()
	data.resize(n*2)
	var reflection_a := roundi(RATE*0.019)
	var reflection_b := roundi(RATE*0.037)
	for i in n:
		var v := float(samples[i])
		if small_room and i >= reflection_a:
			v += samples[i-reflection_a]*0.092
		if small_room and i >= reflection_b:
			v += samples[i-reflection_b]*0.043
		var fade := minf(1.0,minf(float(i)/72.0,float(n-1-i)/72.0))
		data.encode_s16(i*2,roundi(clampf(v*fade,-0.96,0.96)*32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav
