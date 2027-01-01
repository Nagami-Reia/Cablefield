import bpy as b, numpy as np, os
from math import *
from mathutils import Vector as V
b.ops.wm.read_factory_settings(use_empty=True)
s=b.context.scene
s.unit_settings.system='METRIC'
s.unit_settings.length_unit='MILLIMETERS'
s.render.engine='CYCLES';s.cycles.samples=6;s.cycles.use_denoising=True
s.render.resolution_x=1200;s.render.resolution_y=900
s.world=b.data.worlds.new('Studio');s.world.color=(.32,.35,.4)
def mat(name,c,rough=.4,metal=0):
 m=b.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1)
 p=m.node_tree.nodes.get('Principled BSDF')
 for k,v in [('Base Color',(*c,1)),('Roughness',rough),('Metallic',metal)]:p.inputs[k].default_value=v
 return m
white=mat('Porcelain polymer',(.86,.87,.85),.27)
steel=mat('Satin nickel',(.61,.63,.66),.235,1)
inside=mat('Socket shadow',(.028,.021,.016))
gold=mat('Contacts',(.72,.39,.09),.27,.85)
yarn=mat('Ivory woven jacket',(.79,.775,.72),.76)
# Interlaced diagonal yarns, periodic tangent-space texture
y,x=np.mgrid[:512,:512]/512*8
a=x+y;d=x-y
def thread(q):
 return np.maximum(0,np.cos(2*pi*q)*.5+.5)**.38*(1+.055*np.cos(8*pi*q))
h=np.where(np.cos(pi*a)*np.cos(pi*d)>0,thread(a),thread(d))
n=np.stack([(np.roll(h,1,i)-np.roll(h,-1,i))*3 for i in [1,0]]+[np.ones_like(h)],2)
n=n/np.linalg.norm(n,axis=2,keepdims=True)
img=b.data.images.new('Interlock',512,512);img.colorspace_settings.name='Non-Color'
img.pixels.foreach_set(np.dstack((n*.5+.5,np.ones_like(h))).astype('f').ravel());img.pack()
nt=yarn.node_tree;t=nt.nodes.new('ShaderNodeTexImage');t.image=img
nm=nt.nodes.new('ShaderNodeNormalMap');nt.links.new(t.outputs[0],nm.inputs['Color']);nt.links.new(nm.outputs[0],nt.nodes.get('Principled BSDF').inputs['Normal'])
def obj(name,verts,faces,m):
 me=b.data.meshes.new(name);me.from_pydata([V(v)*.001 for v in verts],[],faces);me.update()
 o=b.data.objects.new(name,me);s.collection.objects.link(o);me.materials.append(m)
 for p in me.polygons:p.use_smooth=True
 return o
def profile(w,h,y):
 return [(sg*(w-h)/2+h/2*cos(t),y,h/2*sin(t)) for sg in (1,-1) for t in [(k/16-.5)*pi+(0 if sg==1 else pi) for k in range(17)]]
def shell(name,w,h,start,end,m,wall=0,bevel=.08):
 v=profile(w,h,start)+profile(w,h,end);N=34
 f=[]
 def link(i,j):
  for k in range(N):
   l=(k+1)%N;f.append((i+k,j+k,j+l,i+l))
 link(0,N)
 if wall:
  v+=profile(w-wall*2,h-wall*2,end)+profile(w-wall*2,h-wall*2,start)
  link(N,2*N);link(2*N,3*N);link(3*N,0)
 else:f.extend([tuple(range(N)),tuple(reversed(range(N,N*2)))])
 o=obj(name,v,f,m);o.parent=root
 mod=o.modifiers.new('Rolled edge','BEVEL');mod.width=bevel*.001;mod.segments=3
 o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 return o
# Units in mm. Adjust free length and winding radius here.
length=1000;R=52;turns=2.5;radius=1.86
arc=[]
for j in range(601):
 u=j/600;t=u*turns*2*pi;r=R+6.5*(1-2*u)
 arc.append(V((-r*cos(t),-r*sin(t),radius+.15)))
def dist(path):return sum((a-b).length for a,b in zip(path,path[1:]))
L=(length-2*23.4-dist(arc))/2
assert L>40
def tail(side):
 p=arc[0 if side==0 else -1];out=[]
 for j in range(81):
  u=j/80
  z=p.z+.59*u**6
  if side:z+=4.55*exp(-((L*u-28)/21)**4)*min(1,u*7)
  out.append(V((p.x,L*u,z)))
 return out
path=tail(0)[:0:-1]+arc+tail(1)[1:]
# Compensate for rise above the inner loop
L-=(dist(path)+46.8-length)/2
path=tail(0)[:0:-1]+arc+tail(1)[1:]
pts=np.array(path);print('Clearance',min(np.linalg.norm(pts[i+12:]-p,axis=1).min() for i,p in enumerate(pts[:-12]))-2*radius);print('Measured length',dist(path)+46.8)
for tag,P in zip('AB',[path[0],path[-1]]):
 root=b.data.objects.new('USB_C_'+tag,None);s.collection.objects.link(root);root.location=P*.001;root.empty_display_size=.005
 shell('Unibody',10.6,5.2,-.08,16.8,white,0,.19)
 shell('Shield',8.25,2.4,16.76,23.4,steel,.17,.045)
 shell('Insulator',7.92,2.07,16.8,23.32,white,.37,.05)
 shell('Recess',7.2,1.35,16.8,20.2,inside)
 for z in [-.63,.63]:
  for k in range(12):
   o=shell('Contact',.23,.1,20.18,22.72,gold,0,.015);o.location=((k-5.5)*.0005,0,z*.001)
 tip=b.data.objects.new('Tip_'+tag,None);s.collection.objects.link(tip);tip.parent=root;tip.location.y=.0234;tip.empty_display_size=.001
v=[];f=[];uv=[];N=24;total=0
for i,p in enumerate(path):
 tangent=(path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
 normal=tangent.cross(V((0,0,1))).normalized();up=tangent.cross(normal)
 prev=total
 if i:total+=(path[i]-path[i-1]).length
 for j in range(N):
  t=2*pi*j/N;v.append(p+radius*(normal*cos(t)+up*sin(t)))
  if i:
   q=(i-1)*N+j;r=(i-1)*N+(j+1)%N
   f.append((q,r,r+N,q+N))
   uv.extend([(u*3,z/3.9) for u,z in [(j/N,prev),((j+1)/N,prev),((j+1)/N,total),(j/N,total)]])
cable=obj('Braided cable',v,f,yarn);layer=cable.data.uv_layers.new()
for l,a in zip(layer.data,uv):l.uv=a
b.ops.object.select_all(action='SELECT')
b.ops.export_scene.gltf(filepath=os.path.abspath('WhiteCable.glb'),export_apply=True,use_selection=True,export_tangents=True)
b.ops.mesh.primitive_plane_add(size=3);b.context.object.data.materials.append(mat('Slate',(.045,.065,.09)))
for pos,power,size in [((-.1,.07,.17),.65,.14),((.18,-.1,.13),.55,.12),((0,.24,.055),.3,.09)]:
 b.ops.object.light_add(type='AREA',location=pos);o=b.context.object;o.data.energy=power;o.data.size=size;o.rotation_euler=(-V(pos)).to_track_quat('-Z','Y').to_euler()
b.ops.object.camera_add();cam=s.camera=b.context.object;cam.data.type='ORTHO';cam.data.clip_start=.0001
def view(target,dir,width):
 cam.location=V(target)+V(dir);cam.rotation_euler=(-V(dir)).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=width
def render(file):
 s.render.filepath=os.path.abspath(file+'.png');b.ops.render.render(write_still=True)
view((0,.018,0),(.017,-.09,.35),.261)
b.ops.object.select_all(action='DESELECT')
b.context.preferences.filepaths.save_version=0;b.ops.wm.save_as_mainfile(filepath=os.path.abspath('WhiteCable.blend'))
render('Overview')
view(path[0]*.001+V((0,.008,0)),(.057,.071,.058),.047)
render('Detail')
view(path[0]*.001+V((0,.023,0)),(.012,.1,.027),.016)
render('Tip')

