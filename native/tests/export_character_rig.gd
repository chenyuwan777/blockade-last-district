extends SceneTree
func _init():call_deferred('run')
func run():
 var actor=load('res://assets/characters/adult/Adult_Male.gltf').instantiate();root.add_child(actor)
 var rig=actor.find_child('Skeleton3D',true,false);var result=[]
 for i in range(rig.get_bone_count()):
  var t=rig.get_bone_global_rest(i);var b=t.basis
  result.append({'name':rig.get_bone_name(i),'parent':rig.get_bone_parent(i),'origin':[t.origin.x,t.origin.y,t.origin.z],'basis':[[b.x.x,b.y.x,b.z.x],[b.x.y,b.y.y,b.z.y],[b.x.z,b.y.z,b.z.z]]})
 FileAccess.open(ProjectSettings.globalize_path('res://../tools/assets-downloads/v07/target-rig.json'),FileAccess.WRITE).store_string(JSON.stringify(result))
 actor.free();quit()
