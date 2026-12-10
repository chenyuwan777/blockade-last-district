extends SceneTree
const CombatAudio=preload("res://scripts/combat_audio.gd")
const Main=preload("res://scripts/main.gd")
var checks=0
var failures=0
func _initialize():call_deferred("run")
func check(condition,label):
	checks+=1
	if condition:print("PASS: ",label)
	else:failures+=1;push_error(label)
func event(x=0.0,z=0.0,indoor=""):
	return {"type":"shot","from":Vector2(x,z),"to":Vector2(x+3,z),"from_elevation":0.0,"building_id":indoor,"shooter_id":"alpha_0"}
func run():
	# Dummy is mandatory: allow internal buses to mix without any device output.
	if AudioServer.get_driver_name()!="Dummy":
		push_error("Run audio tests with --audio-driver Dummy; no speaker playback is permitted.");quit(1);return
	AudioServer.set_bus_mute(0,false)
	var bus_count=AudioServer.bus_count
	var mixer=CombatAudio.new();root.add_child(mixer);mixer.set_process(false)
	var camera=Camera3D.new();root.add_child(camera);camera.position=Vector3(0,8,8);camera.look_at(Vector3(0,1,0))
	await process_frame;await physics_frame
	var peaks=[];var hashes=[]
	for stream in mixer.near_streams+mixer.distant_streams:
		check(stream is AudioStreamWAV and stream.format==AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate==48000 and not stream.stereo,"recording uses signed 16-bit 48 kHz mono PCM")
		var peak=0.0;var total=0.0;var bytes=stream.data
		for i in range(bytes.size()/2):
			var value=float(bytes.decode_s16(i*2))/32768.0;peak=maxf(peak,absf(value));total+=value
		peaks.append(peak);hashes.append(hash(stream.data))
		check(peak<=0.631 and peak>0.01 and absf(total/(bytes.size()/2))<0.001,"recording has bounded peak and negligible DC offset")
		check(stream.loop_mode==AudioStreamWAV.LOOP_DISABLED and stream.data.decode_s16(0)==0 and stream.data.decode_s16(stream.data.size()-2)==0,"one-shot sample has silent boundaries and never loops")
	check(hashes[0]!=hashes[1] and hashes[1]!=hashes[2],"near gunshots use three distinct recorded variations")
	check(peaks.max()*db_to_linear(mixer.VOICE_DB)*mixer.VOICE_COUNT<0.71,"worst-case coherent six-voice sum retains at least 3 dB headroom")
	var near=mixer.describe(event(),Vector3(0,1.6,0));var far=mixer.describe(event(45),Vector3(0,1.6,0))
	check(near.db>far.db+10 and not near.distant and far.distant,"distant gunfire is quieter and selects a filtered recording")
	var indoor=mixer.describe(event(0,0,"apartments"),Vector3(0,1.6,0))
	check(indoor.distant and indoor.db<near.db and not mixer.describe(event(100),Vector3(0,1.6,0)).audible,"different-room shots are muffled and out-of-range events are culled")
	mixer.configure(true,1.0,false);mixer._process(0.1)
	var capture=AudioEffectCapture.new();capture.buffer_length=2.0;AudioServer.add_bus_effect(mixer.bus_index,capture)
	var busy=[]
	for i in range(mixer.VOICE_COUNT):
		mixer.elapsed+=0.06;mixer.play_events([event()],camera,Vector3.ZERO,false)
		busy.append(mixer.voices[i].get_playback_position())
	check(mixer.played_count==6 and mixer.voices.all(func(v):return v.playing),"six slots can overlap without cutting off an active voice")
	mixer.elapsed+=0.06;mixer.play_events([event()],camera,Vector3.ZERO,false)
	check(mixer.played_count==6 and mixer.skipped_count==1,"a saturated pool drops new sound instead of restarting an active tail")
	await create_timer(0.22).timeout
	var frames=capture.get_frames_available();var buffer=capture.get_buffer(frames);var mixed_peak=0.0
	for sample in buffer:mixed_peak=maxf(mixed_peak,maxf(absf(sample.x),absf(sample.y)))
	print("CAPTURE frames=",frames," peak=",mixed_peak," bus=",mixer.bus_index," gain_db=",AudioServer.get_bus_volume_db(mixer.bus_index)," playback=",mixer.voices[0].get_playback_position()," listener3d=",root.audio_listener_enable_3d)
	check(frames>1000 and mixed_peak>0.0001 and mixed_peak<0.71,"actual muted-engine capture stays below clipping with six simultaneous shots (peak %.4f)"%mixed_peak)
	mixer.configure(false,1.0,false);mixer._process(0.04)
	check(mixer.voices.all(func(v):return not v.playing) and AudioServer.is_bus_mute(mixer.bus_index),"mute fades and stops all existing voices")
	var count=mixer.played_count;mixer.play_events([event()],camera,Vector3.ZERO,false)
	mixer.configure(true,1.0,false);mixer._process(0.04);mixer.play_events([],camera,Vector3.ZERO,false)
	check(mixer.played_count==count,"unmuting cannot replay discarded events")
	mixer.configure(true,1.0,true);mixer.play_events([event()],camera,Vector3.ZERO,false);mixer._process(0.04)
	check(mixer.played_count==count and mixer.voices.all(func(v):return not v.playing),"pause/menu suppression blocks new shots and clears active audio")
	mixer.configure(true,1.0,false);mixer._process(0.05)
	mixer.play_events([event(35),event(3),event(50)],camera,Vector3.ZERO,false)
	check(mixer.last_mix.position.x==3 and mixer.played_count==count+1,"a burst chooses the nearest relevant sound once per frame")
	mixer.play_events([event()],camera,Vector3.ZERO,false)
	check(mixer.played_count==count+1,"real-time shot budget rejects same-instant repeats")
	check(mixer.listener.global_position.is_equal_approx(Vector3(0,1.6,0)),"tactical listener is at the viewed street rather than above the city")
	mixer.sync_listener(camera,Vector3.ZERO,true)
	check(mixer.listener.global_transform==camera.global_transform,"close-view listener uses the actual camera orientation and position")
	mixer.queue_free();camera.queue_free();await process_frame
	check(AudioServer.bus_count==bus_count,"audio shutdown removes its bus and player streams")
	await integration()
	print("Native audio: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func integration():
	var game=Main.new();game.review_mode=true;root.add_child(game);game.set_process(false)
	game.sim.start();game.sim.paused=false;game.camera_center=Vector3(16,0,43)
	game.sim.effects.append(event(16,43));game._update_effects(0.0)
	var count=game.combat_audio.played_count;game.combat_audio.elapsed+=1.0;game._update_effects(0.0)
	check(count==1 and game.combat_audio.played_count==count,"actual game consumes each shooting effect exactly once")
	game.toggle_pause();game.sim.effects.append(event(16,43));game._update_effects(0.0)
	game.toggle_pause();game._update_effects(0.0)
	check(game.combat_audio.played_count==count,"paused effects cannot burst out on resume")
	game.in_menu=true;var key=InputEventKey.new();key.keycode=KEY_F10;key.pressed=true;game._unhandled_input(key)
	check(not game.sound_enabled,"F10 also mutes from the operation menu")
	game.hud.sound_popup.id_pressed.emit(25)
	check(is_equal_approx(game.sound_level,0.25),"sound menu selects a quiet 25 percent level")
	game.set_sound_level(7.0);check(game.sound_level==1.0,"volume cannot exceed the tested gain ceiling")
	var path=ProjectSettings.globalize_path("res://../artifacts/v081/audio-preferences-fixture.cfg")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var cfg=ConfigFile.new();cfg.set_value("sound","enabled",false);cfg.set_value("sound","volume",0.25);cfg.save(path)
	game.audio_settings_path=path;game._load_audio_preferences()
	check(not game.sound_enabled and game.sound_level==0.25,"preferences load muted state and volume independently of action saves")
	cfg.set_value("sound","enabled","wrong");cfg.set_value("sound","volume",NAN);cfg.save(path);game._load_audio_preferences()
	check(game.sound_enabled and game.sound_level==0.5,"malformed preferences return to finite moderate defaults")
	game.queue_free();await process_frame
