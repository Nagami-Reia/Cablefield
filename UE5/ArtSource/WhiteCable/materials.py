import unreal as u
dest='/Game/Cablefield/Infrastructure/WhiteCable'
tools=u.AssetToolsHelpers.get_asset_tools()
lib=u.MaterialEditingLibrary
for name,color,metal,rough in [('Gold',(.72,.39,.09),.85,.27),('White',(.86,.87,.85),0,.27),('Dark',(.028,.021,.016),0,.4),('Nickel',(.61,.63,.66),1,.235),('Braid',(.79,.775,.72),0,.76)]:
 m=tools.create_asset(name,dest,u.Material,u.MaterialFactoryNew())
 def link(cls,prop,y):
  node=lib.create_material_expression(m,cls,-400,y)
  assert lib.connect_material_property(node,'',getattr(u.MaterialProperty,'MP_'+prop))
  return node
 link(u.MaterialExpressionConstant3Vector,'BASE_COLOR',0).set_editor_property('constant',u.LinearColor(*color,1))
 link(u.MaterialExpressionConstant,'METALLIC',220).set_editor_property('r',metal)
 link(u.MaterialExpressionConstant,'ROUGHNESS',370).set_editor_property('r',rough)
 if name=='Braid':
  tex=u.load_asset(dest+'/Weave_N')
  tex.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_NORMALMAP)
  tex.set_editor_property('srgb',False)
  u.EditorAssetLibrary.save_loaded_asset(tex)
  n=link(u.MaterialExpressionTextureSample,'NORMAL',520)
  n.set_editor_property('texture',tex)
  n.set_editor_property('sampler_type',u.MaterialSamplerType.SAMPLERTYPE_NORMAL)
  m.set_editor_property('used_with_spline_meshes',True)
 lib.recompile_material(m)
 u.EditorAssetLibrary.save_loaded_asset(m)
for name,slots in [('Plug',['Gold','White','Dark','Nickel']),('Jacket',['Braid'])]:
 o=u.load_asset(dest+'/'+name)
 for i,slot in enumerate(slots):o.set_material(i,u.load_asset(dest+'/'+slot))
 u.EditorAssetLibrary.save_loaded_asset(o)
