"""Run with UE PythonScript commandlet in a clean checkout without the generated map."""
import unreal as u
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assets=u.EditorAssetLibrary
path='/Game/Cablefield/Maps/Classroom'
if assets.does_asset_exist(path):
    raise RuntimeError('Refusing to overwrite an existing map')
assert level.new_level(path)
mesh=u.load_asset('/Engine/BasicShapes/Cube')
base=u.AssetToolsHelpers.get_asset_tools().create_asset('M_Classroom','/Game/Cablefield/Materials',u.Material,u.MaterialFactoryNew())
node=u.MaterialEditingLibrary.create_material_expression(base,u.MaterialExpressionVectorParameter,-300,0)
node.set_editor_property('parameter_name','Color')
node.set_editor_property('default_value',u.LinearColor(.5,.5,.5,1))
assert u.MaterialEditingLibrary.connect_material_property(node,'',u.MaterialProperty.MP_BASE_COLOR)
u.MaterialEditingLibrary.recompile_material(base)
assets.save_loaded_asset(base)
palette={}
def mat(name,r,g,b):
    folder='/Game/Cablefield/Materials'
    m=u.load_asset(folder+'/'+name) if assets.does_asset_exist(folder+'/'+name) else u.AssetToolsHelpers.get_asset_tools().create_asset(name,folder,u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew())
    u.MaterialEditingLibrary.set_material_instance_parent(m,base)
    u.MaterialEditingLibrary.set_material_instance_vector_parameter_value(m,'Color',u.LinearColor(r,g,b,1))
    u.MaterialEditingLibrary.update_material_instance(m)
    assets.save_loaded_asset(m)
    palette[name]=m
for entry in [('Oak',.63,.35,.15),('Chalk',.8,.82,.72),('Slate',.038,.09,.13),('Board',.026,.155,.13),('Sky',.28,.65,.82),('Terrazzo',.36,.41,.42),('Amber',1,.42,.04)]:
    mat(*entry)
def spawn(cls,pos):
    return actors.spawn_actor_from_class(cls,u.Vector(*pos))
def box(label,col,x,y,z,w,d,h):
    a=spawn(u.StaticMeshActor,(x,y,z))
    a.set_actor_label(label)
    c=a.static_mesh_component
    c.set_static_mesh(mesh)
    c.set_material(0,palette[col])
    a.set_actor_scale3d(u.Vector(w/100,d/100,h/100))
    return a
box('Floor','Terrazzo',0,0,-6,920,900,12)
box('Front','Chalk',455,0,165,10,900,330)
box('Board','Board',446,0,168,8,500,130)
box('Rail','Oak',438,0,100,16,508,6)
box('Podium','Oak',335,0,49,60,130,98)
box('Podium top','Slate',335,0,101,70,140,6)
for side in [-445,445]:
    box('Wall','Chalk',0,side,165,900,10,330)
    box('Trim','Board',0,side*.985,42,900,3,84)
for x in [-280,-70,140,350]:
    box('Glass','Sky',x,-437,184,158,5,142)
    box('Mullion','Chalk',x,-433,184,5,4,142)
    box('Sill','Oak',x,-431,110,170,15,6)
box('Door','Oak',340,433,110,100,6,220)
box('Door glass','Sky',340,428,160,62,4,66)
box('Outlet','Amber',-65,432,25,15,8,12)
for x,y in [(x,y) for x in [-280,-110,60,230] for y in [-306,306]]+[(-235,0)]:
    box('Desk','Oak',x,y,74,60,112,4)
    for dx in [-24,24]:
        for dy in [-49,49]:
            box('Desk leg','Slate',x+dx,y+dy,36,4,4,72)
    box('Seat','Board',x-61,y,44,40,44,4)
    box('Seat back','Board',x-83,y,64,4,44,44)
    box('Seat post','Slate',x-61,y,21,6,6,42)
    box('Seat foot','Slate',x-61,y,2,34,36,4)
light=spawn(u.DirectionalLight,(0,0,550))
light.set_actor_rotation(u.Rotator(roll=0,pitch=-58,yaw=32),False)
light.light_component.set_mobility(u.ComponentMobility.MOVABLE)
light.light_component.set_intensity(2.0)
for y in [-190,190]:
    a=spawn(u.PointLight,(0,y,310))
    a.light_component.set_mobility(u.ComponentMobility.MOVABLE)
    a.light_component.set_intensity(12)
    a.light_component.set_cast_shadows(False)
spawn(u.PlayerStart,(-160,0,100))
a=spawn(u.NavMeshBoundsVolume,(0,0,110))
origin,ext=a.get_actor_bounds(False)
assert min(ext.x,ext.y,ext.z)>0
a.set_actor_scale3d(u.Vector(450/ext.x,450/ext.y,160/ext.z))
assert level.save_current_level()
u.log('CF_CLASSROOM_SAVED')
