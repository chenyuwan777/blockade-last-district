extends Node
# Six bounded one-shot voices. The tactical listener follows the viewed street,
# not the elevated orthographic camera. No generated noise or ambience loop.
const VOICE_COUNT=6
const VOICE_DB=-15.0
const MAX_DISTANCE=85.0
const SHOT_GAP=0.045
const FADE_SECONDS=0.035
var assets_valid=false
var near_streams:Array=[]
var distant_streams:Array=[]
var voices:Array=[]
var listener:AudioListener3D
var bus_name=""
var bus_index=-1
var enabled=true
var suspended=true
var level=0.5
var gain=0.0
var elapsed=0.0
var next_shot_at=0.0
var cursor=0
var previous_variant=-1
var played_count=0
var skipped_count=0
var last_mix={}

func _ready():
	for i in range(3):
		near_streams.append(load("res://assets/audio/rifle-near-%d.wav"%i))
		distant_streams.append(load("res://assets/audio/rifle-distant-%d.wav"%i))
	assets_valid=(near_streams+distant_streams).all(func(stream):return stream is AudioStreamWAV and stream.format==AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate==48000 and not stream.stereo)
	if not assets_valid:push_error("Combat audio assets are missing or incompatible.");return
	bus_name="BlockadeCombat_%d"%get_instance_id()
	AudioServer.add_bus();bus_index=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus_index,bus_name);AudioServer.set_bus_send(bus_index,"Master")
	AudioServer.set_bus_mute(bus_index,true)
	listener=AudioListener3D.new();add_child(listener);listener.make_current()
	for i in range(VOICE_COUNT):
		var player=AudioStreamPlayer3D.new()
		player.bus=bus_name;player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.max_db=VOICE_DB;player.volume_db=VOICE_DB
		player.max_polyphony=1;player.panning_strength=0.65
		player.attenuation_filter_cutoff_hz=20500;player.attenuation_filter_db=0
		player.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(player);voices.append(player)

func configure(sound_on:bool,volume:float,blocked:bool):
	enabled=sound_on;level=clampf(volume,0,1);suspended=blocked

func _process(delta):
	elapsed+=delta
	var target=level if enabled and not suspended else 0.0
	gain=move_toward(gain,target,delta/FADE_SECONDS)
	bus_index=AudioServer.get_bus_index(bus_name)
	if bus_index<0:return
	AudioServer.set_bus_volume_db(bus_index,linear_to_db(maxf(gain,0.00001)))
	AudioServer.set_bus_mute(bus_index,gain<=0.00001)
	if gain<=0.00001:
		for voice in voices:
			if voice.playing:voice.stop()

func sync_listener(camera:Camera3D,focus:Vector3,close_view:bool):
	if not is_instance_valid(listener):return
	listener.global_transform=camera.global_transform
	if not close_view:listener.global_position=Vector3(focus.x,1.6,focus.z)

func describe(event:Dictionary,focus:Vector3,inside_building:String="")->Dictionary:
	var p:Vector2=event.get("from",Vector2.ZERO)
	var position=Vector3(p.x,1.48+event.get("from_elevation",0.0),p.y)
	var distance=position.distance_to(focus)
	var indoors=event.get("building_id","")!="" and event.get("building_id","")!=inside_building
	var falloff=1.0/(1.0+pow(distance/17.0,1.5))
	var db=VOICE_DB+linear_to_db(maxf(falloff,0.0001))-(5.0 if indoors else 0.0)
	return {"position":position,"distance":distance,"db":db,"distant":distance>24 or indoors,"audible":distance<MAX_DISTANCE,"shooter":event.get("shooter_id","")}

func play_events(events:Array,camera:Camera3D,focus:Vector3,close_view:bool,inside_building:String=""):
	sync_listener(camera,focus,close_view)
	# Discard muted/menu/paused events. They must never form a replay backlog.
	if not assets_valid or not enabled or suspended or level<=0:return
	var candidates=[]
	for event in events:
		if event.get("type")!="shot":continue
		var mix=describe(event,listener.global_position,inside_building)
		if mix.audible:candidates.append(mix)
	candidates.sort_custom(func(a,b):return a.db>b.db)
	if candidates.is_empty():return
	if elapsed<next_shot_at:skipped_count+=candidates.size();return
	var player=null
	for offset in range(voices.size()):
		var slot=voices[(cursor+offset)%voices.size()]
		if not slot.playing:player=slot;cursor=(cursor+offset+1)%voices.size();break
	if player==null:skipped_count+=candidates.size();return
	var mix=candidates[0]
	var variant=played_count%near_streams.size()
	player.stream=distant_streams[variant] if mix.distant else near_streams[variant]
	player.global_position=mix.position;player.volume_db=mix.db;player.pitch_scale=1.0
	player.play();played_count+=1;previous_variant=variant;last_mix=mix
	next_shot_at=elapsed+SHOT_GAP;skipped_count+=maxi(0,candidates.size()-1)

func stop_all():
	for voice in voices:voice.stop()
	next_shot_at=elapsed

func _exit_tree():
	for voice in voices:
		if is_instance_valid(voice):voice.stop();voice.stream=null
	var index=AudioServer.get_bus_index(bus_name)
	if index>=0:AudioServer.remove_bus(index)
