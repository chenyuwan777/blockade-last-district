extends RefCounted
# Immutable generations: interrupted writes never replace a readable save.
# Autosaves and milestone checkpoints retain two generations independently.
const Sim=preload("res://scripts/simulation.gd")
var root_path="user://operations-v1"
var legacy_paths=["user://blockade-v05-save.dat","user://blockade-v04-save.dat","user://blockade-save.dat"]
var fail_before_publish=false # Fault injection; used only by isolated storage tests.

func _directory(kind:String,id:String) -> String:
	if kind not in ["action","trial"] or id.is_empty():return ""
	for ch in id:
		if ch not in "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_-":return ""
	return root_path.path_join(kind).path_join(id)

func _digest(bytes:PackedByteArray) -> PackedByteArray:
	var hash=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);return hash.finish()

func _valid(data) -> bool:
	if not data is Dictionary or data.get("version")!=5 or not data.get("sim") is Dictionary:return false
	if not data.get("generation") is int or data.generation<1:return false
	if not data.get("saved_at") is float or not is_finite(data.saved_at):return false
	if not data.get("checkpoint") is bool or not data.get("reason") is String:return false
	return Sim.new().from_save(data.sim)

func _read(path:String) -> Dictionary:
	var f=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()<44:return {}
	if f.get_buffer(4).get_string_from_utf8()!="BLK8":return {}
	var checksum=f.get_buffer(32);var size=f.get_64()
	if size<4 or size>16000000 or size!=f.get_length()-44:return {}
	var bytes=f.get_buffer(size)
	if checksum!=_digest(bytes):return {}
	var data=bytes_to_var(bytes)
	return data if _valid(data) else {}

func generations(kind:String,id:String) -> Array:
	var directory=_directory(kind,id);var result=[]
	if directory=="" or not DirAccess.dir_exists_absolute(directory):return result
	for name in DirAccess.get_files_at(directory):
		if not name.ends_with(".dat"):continue
		var data=_read(directory.path_join(name))
		if data.is_empty() or data.get("operation_id")!=id or data.get("kind")!=kind:continue
		result.append({"data":data,"path":directory.path_join(name)})
	result.sort_custom(func(a,b):return a.data.generation>b.data.generation)
	return result

func load_operation(kind:String,id:String,previous=false) -> Dictionary:
	var records=generations(kind,id)
	if records.is_empty():return {"ok":false,"message":"这场行动没有可读取的完整存档。"}
	var chosen=records[0]
	if previous:
		var checkpoints=records.filter(func(r):return r.data.checkpoint and r.data.generation<records[0].data.generation)
		if checkpoints.is_empty():return {"ok":false,"message":"尚无更早的行动检查点。"}
		chosen=checkpoints[0]
	var newest=0
	for name in DirAccess.get_files_at(_directory(kind,id)):
		if name.ends_with(".dat"):newest=maxi(newest,int(name.get_slice("-",0)))
	return {"ok":true,"data":chosen.data,"path":chosen.path,"warning":"最新存档不完整，已恢复上一完整记录。" if not previous and newest>chosen.data.generation else ""}

func create(kind:String,payload:Dictionary) -> Dictionary:
	var id="%d-%d"%[int(Time.get_unix_time_from_system()*1000),Time.get_ticks_usec()]
	while DirAccess.dir_exists_absolute(_directory(kind,id)):id+="n"
	return write(kind,id,payload,"建立行动",true)

func write(kind:String,id:String,payload:Dictionary,reason:String,checkpoint=false) -> Dictionary:
	var directory=_directory(kind,id)
	if directory=="":return {"ok":false,"message":"无效的行动存档位置。"}
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:return {"ok":false,"message":"无法建立存档目录。"}
	var sequence=0
	for name in DirAccess.get_files_at(directory):sequence=maxi(sequence,int(name.get_slice("-",0)))
	var data=payload.duplicate(true)
	data.merge({"version":5,"operation_id":id,"kind":kind,"generation":sequence+1,"saved_at":Time.get_unix_time_from_system(),"reason":reason,"checkpoint":checkpoint},true)
	if not _valid(data):return {"ok":false,"message":"当前行动数据未通过校验，原存档已保留。"}
	var target=directory.path_join("%08d-%s.dat"%[sequence+1,"checkpoint" if checkpoint else "auto"])
	var temp=target+".tmp";var bytes=var_to_bytes(data)
	var f=FileAccess.open(temp,FileAccess.WRITE)
	if f==null:return {"ok":false,"message":"无法写入存档，原检查点已保留。"}
	f.store_buffer("BLK8".to_utf8_buffer());f.store_buffer(_digest(bytes));f.store_64(bytes.size());f.store_buffer(bytes);f.flush()
	var error=f.get_error();f.close()
	if error!=OK or _read(temp).is_empty():return {"ok":false,"message":"存档写入不完整，原检查点已保留。"}
	if fail_before_publish:return {"ok":false,"message":"测试：写入发布前中断。"}
	if DirAccess.rename_absolute(temp,target)!=OK:return {"ok":false,"message":"存档发布失败，原检查点已保留。"}
	var counts={true:0,false:0}
	for record in generations(kind,id):
		var category=record.data.checkpoint;counts[category]+=1
		if counts[category]>2:DirAccess.remove_absolute(record.path)
	return {"ok":true,"data":data,"path":target}

func list_operations() -> Array:
	var result=[]
	for kind in ["action","trial"]:
		var folder=root_path.path_join(kind)
		if not DirAccess.dir_exists_absolute(folder):continue
		for id in DirAccess.get_directories_at(folder):
			var records=generations(kind,id)
			if records.is_empty():continue
			var row=records[0].data.duplicate(false)
			row["has_previous"]=records.any(func(r):return r.data.checkpoint and r.data.generation<row.generation)
			result.append(row)
	result.sort_custom(func(a,b):return a.saved_at>b.saved_at)
	return result

func read_legacy(path:String) -> Dictionary:
	if path not in legacy_paths:return {}
	var f=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()<8:return {}
	var length=f.get_32()
	if length<4 or length>16000000 or length!=f.get_length()-4:return {}
	var data=bytes_to_var(f.get_buffer(length))
	if not data is Dictionary or data.get("version") not in [3,4] or not data.get("sim") is Dictionary:return {}
	var candidate=Sim.new()
	if not candidate.from_save(data.sim):return {}
	data.sim=candidate.to_save()
	return data

func legacy_entries() -> Array:
	var result=[]
	for path in legacy_paths:
		if not FileAccess.file_exists(path):continue
		var receipt=_legacy_receipt(path)
		if FileAccess.file_exists(receipt):
			var id=FileAccess.get_file_as_string(receipt)
			if not generations("action",id).is_empty():continue
		var data=read_legacy(path)
		if not data.is_empty():result.append({"path":path,"data":data})
	return result

func _legacy_receipt(path:String)->String:
	return root_path.path_join("legacy-"+FileAccess.get_sha256(path)+".imported")

func imported_operation(path:String)->String:
	if path not in legacy_paths:return ""
	var receipt=_legacy_receipt(path)
	if not FileAccess.file_exists(receipt):return ""
	var id=FileAccess.get_file_as_string(receipt)
	return id if not generations("action",id).is_empty() else ""

func record_legacy_import(path:String,id:String)->bool:
	if path not in legacy_paths or generations("action",id).is_empty():return false
	var f=FileAccess.open(_legacy_receipt(path),FileAccess.WRITE)
	if f==null:return false
	f.store_string(id);f.flush();var error=f.get_error();f.close()
	return error==OK
