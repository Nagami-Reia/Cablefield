"""Run in Blender background with --disable-autoexec --python-exit-code 1."""
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[2]
models = root / 'Systems' / 'DeviceOS' / 'Models'
art = root / 'UE5' / 'ArtSource'
radio = root / 'UE5' / '.local' / 'ArtSource' / 'Bandline_R02' / 'Bandline_R02.blend'
expected = [models / (name + '.glb') for name in (
    'Notebook', 'WhiteCable', 'WhiteCableExtended', 'MagSafe3', 'MagSafe3Extended')]
for kind, plug in [('WhiteCable', 'Plug'), ('MagSafe3', 'MagHead')]:
    expected.extend(art / kind / f'{name}.blend' for name in (kind, 'Extended'))
    for name in (plug, 'Jacket', 'Extended'):
        fbx = art / kind / f'{name}.fbx'
        if fbx.is_file():
            expected.append(fbx)
        else:
            print('SKIP optional export', fbx.name)
if radio.exists():
    expected.append(radio)
else:
    print('SKIP optional local Bandline radio')
for path in expected:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.suffix == '.blend':
        bpy.ops.wm.open_mainfile(filepath=str(path), load_ui=False, use_scripts=False)
    elif path.suffix == '.glb':
        bpy.ops.import_scene.gltf(filepath=str(path))
    else:
        bpy.ops.wm.fbx_import(filepath=str(path))
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == 'MESH']
    assert meshes and any(len(obj.data.polygons) for obj in meshes), path
    missing = [image.name for image in bpy.data.images
               if image.source == 'FILE' and not image.packed_file and image.filepath
               and not Path(bpy.path.abspath(image.filepath)).is_file()]
    assert not missing, (path, missing)
    print('PASS', path.relative_to(root), len(meshes), 'mesh objects')
print('TOTAL', len(expected))
