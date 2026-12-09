extends SceneTree
var game
var output='/tmp/blockade-anatomy'
func _init():
 var args=OS.get_cmdline_user_args()
 if not args.is_empty():output=args[0]
 DirAccess.make_dir_recursive_absolute(output);call_deferred('run')
func run():
 AudioServer.set_bus_mute(0,true);root.size=Vector2i(1440,900)
 game=load('res://scripts/main.gd').new();game.review_mode=true;root.add_child(game);game.set_process(false);game.ambient.stop()
 game.selected_ids.assign(['alpha']);game.toggle_camera_mode()
 for i in range(30):game._update_actors(1./60);await process_frame
 game.hud.hide();game.overlay.hide()
 var actor=game.soldiers.values()[0]
 var sk=actor.skeleton
 var head=sk.global_transform*sk.get_bone_global_pose(sk.find_bone('Head_2')).origin
 game.camera.projection=Camera3D.PROJECTION_PERSPECTIVE;game.camera.fov=36
 game.camera.position=head+actor.global_basis*Vector3(-.24,.20,.67)
 game.camera.look_at(head+Vector3(0,.10,0))
 await shot('13-face-neutral')
 for face in actor.face_detail.faces:face.set_blend_shape_value(0,1.);face.set_blend_shape_value(1,1.)
 await shot('14-face-blink')
 for face in actor.face_detail.faces:face.set_blend_shape_value(0,0.);face.set_blend_shape_value(1,0.);face.set_blend_shape_value(3,.85)
 await shot('15-face-hit')
 for face in actor.face_detail.faces:face.set_blend_shape_value(3,0.)
 var contact=actor.weapon.global_transform*Vector3(.02,-.03,0)
 game.camera.position=contact+actor.global_basis*Vector3(-.44,.12,.31);game.camera.look_at(contact)
 await shot('16-hand-grip')
 game.camera.position=Vector3(34.7,4.7,9.5);game.camera.look_at(Vector3(36,4.8,9));game.camera.fov=45
 await shot('17-leaf-detail')
 print('ANATOMY REVIEW PASS');game.queue_free();await process_frame;quit()
func shot(name):
 for i in range(20):await process_frame
 RenderingServer.force_draw(false);root.get_texture().get_image().save_png(output.path_join(name+'.png'));print('FRAME ',name)
