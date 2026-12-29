"""Build a separate single-threaded web pack. Never import or change native/."""
import gzip, shutil, subprocess, sys, zipfile, os
from pathlib import Path
here=Path(__file__).resolve().parent
root=here.parent
stage=root/'dist/web-godot'
out=root/'dist/iphone-sites/blockade/dist'
editor=root/'tools/Godot.app/Contents/MacOS/Godot'
template=root/'tools/templates/web_nothreads_release.zip'
if not template.exists():
    with zipfile.ZipFile(root/'tools/downloads/Godot_v4.7.2-stable_export_templates.tpz') as z:
        template.write_bytes(z.read('templates/web_nothreads_release.zip'))
def copy(src,dst):
    dst.parent.mkdir(parents=True,exist_ok=True)
    if not dst.exists() or src.read_bytes()!=dst.read_bytes():shutil.copyfile(src,dst)
for name in ['simulation','world_data','command_rules','escort_scenario','street_life','field_medicine','actor_visual']:
    f=Path('scripts',name+'.gd')
    copy(root/'native'/f,stage/f)
for name in ['Character_Soldier.gltf','Zombie.glb','Zombie_Zombie_Atlas.png','infected.gdshader']:
    f=Path('assets/characters',name)
    copy(root/'native'/f,stage/f)
for name in ['Godot-LICENSE','Godot-COPYRIGHT','Characters-CC0','Characters-SOURCES']:
    copy(root/'native/assets/licenses'/(name+'.txt'),out/(name+'.txt'))
for f in (here/'blockade').iterdir():
    if f.suffix in ('.godot','.gd','.tscn','.cfg'):copy(f,stage/f.name)
    elif f.suffix in ('.js','.html','.css'):copy(f,out/f.name)
copy(root/'docs/封锁线-操作指南-v0.9.0.html',out/'guide.html')
if 'shell' in sys.argv:sys.exit()
def run(*args):
    logs=stage.parent/'phone-review'
    logs.mkdir(exist_ok=True)
    cmd=[str(editor),'--headless','--audio-driver','Dummy','--path',str(stage),'--log-file',str(logs/'run.log'),*args]
    p=subprocess.run(cmd,env={**os.environ,'HOME':str(logs)},stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=90)
    if p.returncode or any(x in p.stdout for x in ['SCRIPT ERROR:', 'ERROR:', 'Parse Error:']):
        print("\n".join(l for l in p.stdout.splitlines() if "ERROR:" in l or " at:" in l or "GDScript" in l)[:2900] or p.stdout[-800:])
        sys.exit(1)
    print(p.stdout[-190:])
run('--editor','--import')
if 'import' in sys.argv: sys.exit()
run('--script','res://review.gd','--','--review-mode')
run('--export-pack','Web',str(out/'district.pck'))
with zipfile.ZipFile(template) as z:
    # Match the Web runtime and asset export versions. A compressed wasm file
    # avoids the per-file hosting limit, even on hosts without Content-Encoding.
    for name in ('js','audio.worklet.js','audio.position.worklet.js'):
        (out/('district.'+name)).write_bytes(z.read('godot.'+name))
    wasm=z.read('godot.wasm')
    (out/'district.wasm.bin').write_bytes(gzip.compress(wasm,compresslevel=6,mtime=0))
print('Package bytes',sum(f.stat().st_size for f in out.iterdir()))
