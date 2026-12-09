extends SceneTree
var output_path='/tmp/blockade-field-review'
func _init():
 var args=OS.get_cmdline_user_args()
 if not args.is_empty():output_path=args[0]
 DirAccess.make_dir_recursive_absolute(output_path)
 call_deferred('run')
func run():
 AudioServer.set_bus_mute(0,true);root.size=Vector2i(1440,900)
 var game=load('res://scripts/main.gd').new();game.review_mode=true;root.add_child(game);game.set_process(false);game.ambient.stop()
 game.selected_ids.assign(['delta']);game.toggle_camera_mode();game.camera_goal_angle=game.sim.squads[3].members[0].heading+PI+0.55;game.close_goal_distance=2.4;game.close_goal_pitch=.14
 for i in range(45):game._update_camera(1./60);game._update_actors(1./60);await process_frame
 await shot('10-equipment-detail')
 game.camera_goal_angle=game.sim.squads[3].members[0].heading+.5
 for i in range(45):game._update_camera(1./60);game._update_actors(1./60);await process_frame
 await shot('11-uniform-front')
 game.hud.hide();game.overlay.hide()
 for kind in range(3):
  var x=[4.,27.,36.][kind]
  game.camera.position=Vector3(x-2.6,4.0,3. if kind!=1 else 5.)
  game.camera.look_at(Vector3(x,3.8,10. if kind!=1 else 12.))
  game.camera.fov=58;game.camera.projection=Camera3D.PROJECTION_PERSPECTIVE
  for i in range(15):await process_frame
  await shot('12-tree-'+str(kind))
 game.queue_free();await process_frame;quit()
func shot(label):
 RenderingServer.force_draw(false);await process_frame;root.get_texture().get_image().save_png(output_path.path_join(label+'.png'))
 print('FRAME ',label)
