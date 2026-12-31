import unreal as u
from pathlib import Path
src=Path(__file__).parent
dest='/Game/Cablefield/Infrastructure/MagSafe3'
tools=u.AssetToolsHelpers.get_asset_tools()
for name in ['MagHead','Jacket']:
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

import unreal as u
dest='/Game/Cablefield/Infrastructure/MagSafe3'
tools=u.AssetToolsHelpers.get_asset_tools()
lib=u.MaterialEditingLibrary
for name,color,metal,rough in [('Alloy',(.64,.65,.68),.8,.36),('Off',(.47,.46,.43),0,.3),('Amber',(3,.62,.01),0,.25),('Green',(.08,2.4,.15),0,.25)]:
 m=tools.create_asset(name,dest,u.Material,u.MaterialFactoryNew())
 def link(cls,prop,y):
  node=lib.create_material_expression(m,cls,-400,y)
  assert lib.connect_material_property(node,'',getattr(u.MaterialProperty,'MP_'+prop))
  return node
 link(u.MaterialExpressionConstant3Vector,'BASE_COLOR',0).set_editor_property('constant',u.LinearColor(*color,1))
 link(u.MaterialExpressionConstant,'METALLIC',220).set_editor_property('r',metal)
 link(u.MaterialExpressionConstant,'ROUGHNESS',370).set_editor_property('r',rough)
 if name in ['Green','Amber']:
  link(u.MaterialExpressionConstant3Vector,'EMISSIVE_COLOR',600).set_editor_property('constant',u.LinearColor(*color,1))
 lib.recompile_material(m)
 u.EditorAssetLibrary.save_loaded_asset(m)
for name,slots in [('MagHead',['Alloy','Dark','Nickel','Gold','Off']),('Jacket',['Braid'])]:
 o=u.load_asset(dest+'/'+name)
 for i,slot in enumerate(slots):
  folder=dest if slot in ['Alloy','Off'] else '/Game/Cablefield/Infrastructure/WhiteCable'
  o.set_material(i,u.load_asset(folder+'/'+slot))
 u.EditorAssetLibrary.save_loaded_asset(o)
