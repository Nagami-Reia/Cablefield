"""Use Blender --disable-autoexec --python-exit-code 1. Node 24 reads Zstd blends."""
import bpy, csv, struct, hashlib, subprocess, sys, re, gzip
from pathlib import Path
from mathutils import Vector
root = Path(__file__).resolve().parents[1]
src = root.parent
assert (src/'project.godot').exists()
report = Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else root/'Saved'/'ASSET_INVENTORY.csv'
report.parent.mkdir(exist_ok=True,parents=True)
paths = subprocess.check_output(
    ['git','ls-files','-cz','--others','--exclude-standard','--',
     'assets','presentation','systems','Systems','addons','Standalone','UE5/ArtSource','UE5/Content'],cwd=src
).decode('utf8').split('\0')

def has_home_path(data):
    if data.startswith(b'\x28\xb5\x2f\xfd'):
        # Inspect the full file, including Blender's stored file-browser history.
        data = subprocess.check_output([
            'node','-e',"process.stdout.write(require('node:zlib').zstdDecompressSync(require('node:fs').readFileSync(0)))"
        ], input=data)
    elif data.startswith(b'\x1f\x8b'):
        data = gzip.decompress(data)
    pattern = rb'(?i)[\\/](?:Users|home)[\\/][^\\/\x00\r\n]{1,128}(?:[\\/]|\x00)'
    return bool(re.search(pattern, data) or re.search(pattern, data.replace(b'\0', b'')))

flagged = []
with report.open('w',newline='',encoding='utf8') as out:
    w = csv.writer(out)
    w.writerow('source_path bytes sha256 origin license resolution bounds_m axes meshes materials uv_missing pivot_off_center collision_named armatures actions home_path_detected'.split())
    for name in sorted(set(filter(None,paths))):
        p = src/name
        ext=p.suffix.lower()
        if not p.is_file() or ext not in ('.glb','.blend','.blend1','.png','.svg','.gdshader','.tscn','.dll','.so','.dylib','.html','.uasset','.umap','.fbx'): continue
        data = p.read_bytes()
        if data.startswith(b'version https://git-lfs.github.com/spec/'):
            raise RuntimeError('Missing LFS object: ' + name)
        private = has_home_path(data)
        if private:
            flagged.append(name)
        row=[name,len(data),hashlib.sha256(data).hexdigest(),'PlayableRounds working tree','unverified']
        if ext=='.png': row.append('%dx%d'%struct.unpack('>II',data[16:24]))
        else: row.append('')
        if ext in ('.glb','.blend','.blend1'):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            if ext=='.glb': bpy.ops.import_scene.gltf(filepath=str(p))
            else: bpy.ops.wm.open_mainfile(filepath=str(p),load_ui=False,use_scripts=False)
            objects=list(bpy.context.scene.objects)
            ms=[o for o in objects if o.type=='MESH']
            pts=[o.matrix_world @ Vector(v) for o in ms for v in o.bound_box]
            row+=['x'.join('%.3f'%(max(a)-min(a)) for a in zip(*pts)),'Blender Z-up',len(ms),len(bpy.data.materials),
                sum(not o.data.uv_layers for o in ms),sum((sum(map(Vector,o.bound_box),Vector())/8).length>0.001 for o in ms),
                sum(o.name.lower().startswith(('ucx','collision','ubx')) for o in ms),len(bpy.data.armatures),len(bpy.data.actions)]
        w.writerow(row+['']*(15-len(row))+[private])
print('Inventory:',report)
for name in flagged:
    print('Home path detected:',name)
