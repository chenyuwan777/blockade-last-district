"""Fetch only the credited raw inputs and verify them before rebuilding."""
from pathlib import Path
import hashlib
import urllib.request
import zipfile
import shutil

cache=Path(__file__).resolve().parents[2]/'tools/assets-downloads/portrait'
cache.mkdir(exist_ok=True,parents=True)
maps='https://threejs.org/examples/models/gltf/LeePerrySmith/'
repo='https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/data/'
inputs={
 'lpshead.zip':('https://casual-effects.com/g3d/data10/research/model/lpshead/lpshead.zip','cc683bb006de4c1770ffbf0ec6da64c02df0173398001013b3782814b6d619ca'),
 'Disp.jpg':(maps+'Disp.jpg','937dea3ab1adea4624c9743ea0653fcb022235e6dcdebfb6e739b93f9d2a5cef'),
 'Map-SPEC.jpg':(maps+'Map-SPEC.jpg','cbb96b60e355b804d9b6c7338372d13ec8cc7adf664f50a00a3d32c66afd293a'),
 'standing.bvh':(repo+'111/111_28.bvh','b44410be23d5895756b97960e0e40e78365f71a00ca4400edec6ea806d1a085d'),
 '77_02.bvh':(repo+'077/77_02.bvh','d6eef8f4ab182bef1bb5db0c46cbec0261b81a63ce1720b8a19777b7e79887a9'),
 '77_03.bvh':(repo+'077/77_03.bvh','c639c5515f8b0c976ee760ff8854cee51598f14eeb1b8cacfe42c0d01885ef83'),
 '77_05.bvh':(repo+'077/77_05.bvh','767a9a7937c8b7631197d68316e92447246f726bf8050394311c167f87516d29')
}

def fetch():
 for filename,(url,digest) in inputs.items():
  target=cache/filename
  if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest()==digest:continue
  tmp=target.with_suffix('.part')
  with urllib.request.urlopen(url,timeout=180) as source,tmp.open('wb') as f:
   shutil.copyfileobj(source,f)
  if hashlib.sha256(tmp.read_bytes()).hexdigest()!=digest:raise ValueError('Unmatched source '+filename)
  tmp.replace(target)
 with zipfile.ZipFile(cache/'lpshead.zip') as archive:
  for name in ('head.OBJ','lambertian.jpg','bump.png','Infinite-Scan_License.txt'):
   archive.extract(name,cache)
 for name in ['lambertian.jpg','Map-SPEC.jpg','Disp.jpg']:
  shutil.copyfile(cache/name,cache.parents[2]/'native/sentinel'/name)
 print('Verified',len(inputs),'sources')

if __name__=='__main__':fetch()
