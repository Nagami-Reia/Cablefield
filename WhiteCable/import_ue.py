import unreal as u
from pathlib import Path
src=Path(__file__).parent
dest='/Game/Cablefield/Infrastructure/WhiteCable'
tools=u.AssetToolsHelpers.get_asset_tools()
for name in ['Plug','Jacket','Weave_N']:
 task=u.AssetImportTask()
 task.filename=str(src/(name+('.png' if name=='Weave_N' else '.fbx')))
 task.destination_path=dest
 task.destination_name=name
 task.automated=True
 task.replace_existing=True
 task.save=True
 if name!='Weave_N':
  opt=u.FbxImportUI()
  opt.import_materials=False
  opt.import_textures=False
  opt.import_as_skeletal=False
  opt.static_mesh_import_data.combine_meshes=True
  opt.static_mesh_import_data.generate_lightmap_u_vs=False
  opt.static_mesh_import_data.auto_generate_collision=False
  opt.static_mesh_import_data.transform_vertex_to_absolute=True
  task.options=opt
 tools.import_asset_tasks([task])
 for o in task.get_objects():
  if isinstance(o,u.StaticMesh):u.log('CF_MESH '+str(o.get_bounding_box())+str([str(x.material_slot_name) for x in o.static_materials]))
