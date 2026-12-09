extends SceneTree
# Short, synthetic rendering review: 15 warm-up frames, 30 measured frames.
# Includes forced draws because macOS may stop drawing an unfocused window.
# The crowd fixture uses real infected rigs; it is not a balanced mission run.
func _init():call_deferred('run')
func run():
 AudioServer.set_bus_mute(0,true)
 root.size=Vector2i(1280,800)
 var game=load('res://scripts/main.gd').new();game.review_mode=true;root.add_child(game);game.set_process(false);game.ambient.stop()
 var samples=[]
 for mode in ['overview','near','busy','crowded']:
  if mode=='near':game.selected_ids.assign(['alpha']);game.toggle_camera_mode()
  if mode=='busy':
   game.camera_home();game.sim.start()
   for i in range(150):game.sim.tick(0.1)
  if mode=='crowded':
   game.sim.enemies.clear();game.sim._pending.clear();game.sim._wave_at=9999
   for i in range(80):game.sim._pending.append({'type':'walker','pos':Vector2(31+(i%4)*0.7,4+int(i/4)*1.2),'trait':'none'});game.sim._spawn_logic(0.5)
   game.sim.paused=true
  samples.clear()
  for i in range(45):
   var start=Time.get_ticks_usec()
   game.sim.tick(1.0/60);game._update_camera(1.0/60);game._update_actors(1.0/60);game._update_effects(1.0/60)
   RenderingServer.force_draw(false)
   await process_frame
   if i>=15:samples.append((Time.get_ticks_usec()-start)/1000.0)
  samples.sort()
  print('PERF ',mode,' median_ms=',samples[15], ' p95_ms=',samples[28], ' enemies=',game.sim.enemies.size(),' draws=',Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),' objects=',Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
 game.queue_free();await process_frame;quit()
