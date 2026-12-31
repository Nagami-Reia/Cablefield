import bpy as b, os
from math import pi
from mathutils import Vector as V
s=b.context.scene;b.context.preferences.filepaths.save_version=0
c=b.data.objects['Braided cable']
a,d=b.data.objects['USB_C_A'],b.data.objects['MagSafe3_B']
def select(items):
 b.ops.object.select_all(action='DESELECT')
 for o in items:o.select_set(True)
def fbx(name):
 b.ops.export_scene.fbx(filepath=os.path.abspath(name+'.fbx'),use_selection=True,object_types={'MESH'},add_leaf_bones=False,mesh_smooth_type='FACE',bake_anim=False,path_mode='RELATIVE')
a.location=(0,0,0);a.rotation_euler.z=-pi/2
d.location=(0,0,0);d.rotation_euler.z=-pi/2;select(d.children);fbx('MagHead')
def line(length,n):
 me=b.data.meshes.new('Woven tube')
 from math import sin,cos
 vs=[];fs=[];uv=[]
 for i in range(n+1):
  for j in range(16):
   t=2*pi*j/16;vs.append((length*i/n,.00186*cos(t),.00186*sin(t)))
   if i:
    k=(i-1)*16+j;l=(i-1)*16+(j+1)%16
    fs.append((k,l,l+16,k+16))
    uv.extend([(u*3/16,length*z/n/.0039) for u,z in [(j,i-1),(j+1,i-1),(j+1,i),(j,i)]])
 me.from_pydata(vs,[],fs);me.update()
 for p in me.polygons:p.use_smooth=True
 layer=me.uv_layers.new()
 for l,x in zip(layer.data,uv):l.uv=x
 me.materials.append(b.data.materials['Ivory woven jacket']);c.data=me
im=b.data.images['Interlock'];im.filepath_raw='//Weave_N.png';im.file_format='PNG';im.save()
line(.12275625,24);select([c]);fbx('Jacket')
line(1.9641,384);c.location=(-.9875,0,.0026)
a.location=(.9766,0,.0026);d.location=(-.9875,0,.0026);d.rotation_euler.z=pi/2
select([a,d,c,*a.children,*d.children])
if not os.environ.get('CF_FBX_ONLY'):
 b.ops.export_scene.gltf(filepath=os.path.abspath('Extended.glb'),export_apply=True,use_selection=True,export_tangents=True)
fbx('Extended')
if not os.environ.get('CF_FBX_ONLY'):
 cam=s.camera;cam.location=(0,-.15,.85);cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=2.12
 b.data.objects['Plane'].scale=(2,2,2);s.render.resolution_x=3200;s.render.resolution_y=320
 b.ops.wm.save_as_mainfile(filepath=os.path.abspath('Extended.blend'))
 s.render.filepath=os.path.abspath('Extended.png');b.ops.render.render(write_still=True)
 for name in ['Extended','MagSafe3']:
  b.ops.wm.read_factory_settings(use_empty=True)
  b.ops.import_scene.gltf(filepath=os.path.abspath(name+'.glb'))
  pts=[o.matrix_world@V(v) for o in b.context.scene.objects if o.type=='MESH' for v in o.bound_box]
  print(name,'dimensions',[max(k)-min(k) for k in zip(*pts)])
