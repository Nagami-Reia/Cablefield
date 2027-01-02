"""Blender 5.3. Dimensions in millimetres. Origin on finished wall."""
import bpy as b, math
from pathlib import Path
from mathutils import Vector
out=Path(__file__).resolve().parent
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
sc.unit_settings.system='METRIC'
sc.unit_settings.length_unit='MILLIMETERS'
font=b.data.fonts.load('C:/Windows/Fonts/simhei.ttf')
latin=b.data.fonts.load('C:/Windows/Fonts/arialbd.ttf')
def mat(name,c,rough=.39,metal=0,alpha=1):
    m=b.data.materials.new(name)
    m.diffuse_color=(*c,alpha)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    for k,v in [('Base Color',(*c,1)),('Roughness',rough),('Metallic',metal),('Alpha',alpha)]:p.inputs[k].default_value=v
    return m
milk=mat('Ivory ABS',(.86,.85,.803))
white=mat('Porcelain',(.94,.94,.9))
grey=mat('Recess',(.33,.365,.37))
dark=mat('Graphite',(.028,.039,.05))
blue=mat('Handle blue',(.012,.133,.465),.26)
red=mat('Main red',(.61,.034,.014))
steel=mat('Zinc',(.42,.46,.49),.32,.68)
smoke=mat('Smoked polycarbonate',(.045,.088,.12),.19,.08,.42)
rim=mat('Door perimeter',(.052,.085,.103),.27)
yellow=mat('Caution',(.99,.62,.002))
groups={}
pivot={}
part='Housing'
def add(o,material,x,y,z):
    o.data.materials.append(material)
    o.location=Vector((x,-y,z))*.001
    groups.setdefault(part,[]).append(o)
    return o
def box(x,y,z,w,d,h,m,r=.35):
    b.ops.mesh.primitive_cube_add(size=1)
    o=b.context.object
    for v in o.data.vertices:
        v.co.x*=w*.001; v.co.y*=d*.001; v.co.z*=h*.001
    if r:
        mod=o.modifiers.new('Fillet','BEVEL');mod.width=min(r,w*.45,d*.45,h*.45)*.001;mod.segments=3 if r>1 else 2
        mod.harden_normals=True
    return add(o,m,x,y,z)
def disc(x,y,z,r,depth,m,axis='Y'):
    b.ops.mesh.primitive_cylinder_add(vertices=24,radius=r*.001,depth=depth*.001,rotation=(math.pi/2,0,0) if axis=='Y' else (0,math.pi/2,0))
    return add(b.context.object,m,x,y,z)
def text(x,y,z,s,size,m=dark):
    b.ops.object.text_add(rotation=(math.pi/2,0,0))
    o=b.context.object
    o.data.font=latin if s.isascii() else font
    o.data.body=s;o.data.align_x='CENTER';o.data.align_y='CENTER';o.data.size=.001*size;o.data.resolution_u=3
    return add(o,m,x,y,z)
def ring(w,h,iw,ih,y,d,m,r):
    # One continuous rectangular surround with an open centre
    coords=[];faces=[]
    for depth in (y-d/2,y+d/2):
        for a,c in ((w,h),(iw,ih)):
            coords.extend([(sx*a*.0005,-depth*.001,sz*c*.0005) for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)]])
    for i in range(4):
        j=(i+1)%4
        faces.extend([(i,i+8,j+8,j),(i+4,j+4,j+12,i+12),(i+8,i+12,j+12,j+8),(i,j,j+4,i+4)])
    mesh=b.data.meshes.new('Surround');mesh.from_pydata(coords,[],faces)
    o=b.data.objects.new('Frame',mesh);sc.collection.objects.link(o)
    for f in mesh.polygons:f.flip()
    mod=o.modifiers.new('Soft edge','BEVEL');mod.width=r*.001;mod.segments=4;mod.harden_normals=True
    add(o,m,0,0,0)
box(0,-47.1,0,303,94.2,220,steel,2)
for i in [-1,1]:
    for j in range(5):disc(i*151.6,-51,-76+38*j,13,.4,grey,'X')
box(0,.8,0,326,1.6,256,grey,.65)
ring(330,259.7,274,153,9,16,milk,3.8)
box(0,2,0,277,3,155,grey,1)
box(0,4,0,270,2,149,white,1)
box(0,5.25,2,220,.7,53,dark)
for x in [-125,125]:
    for z in [-50,50]:
        disc(x,5.25,z,4.2,1,grey);disc(x,5.85,z,3.3,.5,steel)
        for angle in [0,math.pi/2]:
            box(x,6.16,z,4,.2,.7,dark,0).rotation_euler.y=angle+.35
text(-91,17.2,102,'教室照明配电箱',12)
text(107,17.2,102,'AL - 03',11,grey)
box(0,17.2,-103,111,.45,18,yellow)
text(0,17.5,-103,'当心触电   严禁私拉乱接',8)
for x in [-105,105]:
    disc(x,17,76,5,32,milk,'X')
    disc(x,17,76,3.1,34,steel,'X')
box(0,5.3,-43,220,1,18,grey)
box(0,6,-43,218,.5,16,white)
left=-108
for i,(units,label,code) in enumerate([(2,'总闸','2P'),(1,'前灯','01'),(1,'后灯','02'),(1,'板灯','03'),(1,'备用','04'),(2,'插座','05'),(2,'多媒体','06'),(2,'备用','07')]):
    w=units*18
    x=left+w/2
    box(x,7,2,w-.45,4.5,50,milk,.65)
    box(x,9.5,2,w-3,1,21,dark,.4)
    box(x,9.56,20,w-2,.7,1.6,blue if i else red)
    text(x,9.5,15,code,5)
    text(x,9.5,-15,'O  OFF',4)
    text(x,9.5,24,'I  ON',3.6)
    if i:box(left,6.35,-43,.38,.2,16,grey,0)
    text(x,6.48,-43,label,7.3)
    part='Lever_%02d'%i
    pivot[part]=(x,10,2)
    box(x,13,2,w-7,6,6,dark,.65)
    box(x,17,2,w-4,4,6.6,blue if i else red,.75)
    for offset in [-1.6,0,1.6]:box(x,19.1,2+offset,w-6,.45,.5,blue if i else red,.15)
    part='Housing'
    left+=w
part='Door'
pivot[part]=(0,17,76)
box(0,21,0,269,2.4,147,smoke,1.1)
ring(273,150,264,141,21,4,rim,1)
for x in [-79,79]:disc(x,17,76,4.65,18,rim,'X')
box(0,21,-74,53,6,10,rim,1)
for i in range(-5,6):box(i*2.7,23.8,-74,.75,.4,5,grey,.15)
b.ops.object.select_all(action='SELECT')
b.ops.object.convert(target='MESH')
b.ops.object.select_all(action='DESELECT')
for key,objects in groups.items():
    for o in objects:o.select_set(True)
    b.context.view_layer.objects.active=objects[0]
    b.ops.object.join()
    o=b.context.object;o.name=key
    b.ops.object.transform_apply(location=False,rotation=True,scale=True)
    x,y,z=pivot.get(key,(0,0,0))
    sc.cursor.location=(x*.001,-y*.001,z*.001)
    b.ops.object.origin_set(type='ORIGIN_CURSOR')
    if key.startswith('Lever'):o.rotation_euler.x=math.radians(-32)
    b.ops.object.select_all(action='DESELECT')
sc.cursor.location=(0,0,0)
for area in b.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_distance=.61
        area.spaces.active.region_3d.view_rotation=(.793,.608,.025,.032)
        area.spaces.active.shading.color_type='MATERIAL'
b.ops.wm.save_as_mainfile(filepath=str(out/'ClassroomPanel.blend'),compress=True)
b.ops.export_scene.gltf(filepath=str(out.parents[2]/'assets/models/gltf/ClassroomPanel.glb'),export_format='GLB',export_yup=True)
