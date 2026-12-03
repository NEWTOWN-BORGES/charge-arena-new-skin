"""Blender background authoring tool for Castle Siege's NEXUS facility (Godot metres, Y up).

blender -b --python tools/nexus/model_nexus.py
The editable .blend lives outside the game's import tree. Collision and cartography are
exported from the same structural primitives as the artwork.
"""
import json
import math
from collections import defaultdict
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/nexus"
SOURCE = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "NEXUS"
scene.frame_start, scene.frame_end = 1, 145
scene.render.fps = 24
layout = {k: [] for k in ("boxes", "ramps", "covers", "rooms", "sectors")}
layout["cover_size"] = [1, 3, 5]
layout["levels"] = [-5.5, 0, 5.5]
parts = defaultdict(lambda: [[], [], []])
animated = {}
zone = "00 | Envelope"
materials = {}

def mat(name, rgb, rough=.64, metal=0, glow=0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    for key, value in (("Base Color", (*rgb, 1)), ("Metallic", metal), ("Roughness", rough),
                       ("Emission Color", (*rgb, 1)), ("Emission Strength", glow)):
        p.inputs[key].default_value = value
    materials[name] = m

mat("Pavement", (.19, .23, .235), .86)
mat("Cast concrete", (.35, .39, .38), .85)
mat("Board concrete", (.22, .265, .27), .93)
mat("Gunmetal", (.059, .084, .092), .44, .57)
mat("Galvanised", (.28, .34, .35), .41, .68)
mat("Enamel", (.10, .20, .195), .43, .39)
mat("Ochre", (.68, .285, .035), .42, .34)
mat("Insulator", (.027, .039, .05), .48, .3)
mat("Bone", (.72, .74, .66), .63)
mat("Oxide", (.27, .112, .055), .77, .23)
mat("Glass", (.018, .086, .105), .22, .57)
mat("Azure", (.008, .62, .83), .35, .11, 1.2)
mat("Vermilion", (.92, .125, .049), .35, .11, 1.2)
mat("Amber", (.96, .54, .095), .38, .12, 1.7)
mat("Tube", (.64, .9, .8), .3, .15, 2.2)

def godot_to_bl(p):
    return p[0], -p[2], p[1]

def geom(points, faces, material, into=None):
    verts, polys, colors = parts[into or zone]
    base = len(verts)
    verts.extend(godot_to_bl(p) for p in points)
    polys.extend(tuple(base + n for n in f) for f in faces)
    colors.extend([material] * len(faces))

def transform(p, origin, yaw):
    x, y, z = p
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return origin[0]+x*c+z*s, origin[1]+y, origin[2]-x*s+z*c

def box(p, size, material="Cast concrete", solid=False, yaw=0, into=None):
    w, h, d = (v/2 for v in size)
    verts = [(x,y,z) for z in (-d,d) for y in (-h,h) for x in (-w,w)]
    geom([transform(v,p,yaw) for v in verts],
         [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],material,into)
    if solid:
        layout["boxes"].append(dict(p=p,s=size,yaw=yaw))

def tube(a, b, r, material, n=10, into=None, tip=None):
    a,b = Vector(a),Vector(b)
    axis = (b-a).normalized()
    u = axis.cross(Vector((0,1,0)) if abs(axis.y)<.9 else Vector((1,0,0))).normalized()
    v = axis.cross(u)
    points=[]
    for o,rad in ((a,r),(b,tip if tip is not None else r)):
        for i in range(n):
            angle=2*math.pi*i/n
            points.append(o + rad*(math.cos(angle)*u+math.sin(angle)*v))
    faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n))
    geom(points,faces,material,into)

def duct(a,b,r):
    a,b = Vector(a),Vector(b)
    tube(a,b,r,"Galvanised",12)
    d=(b-a).normalized()
    for i in range(1,int((b-a).length/3)+1):
        p=a+d*(i*2.85)
        tube(p-d*.085,p+d*.085,r+.055,"Gunmetal",12)

def lamp(x,y,z,axis="x",col="Tube"):
    along=axis=="x"
    box((x,y,z),(2.8 if along else .32,.19,.32 if along else 2.8),"Gunmetal")
    box((x,y-.105,z),(2.52 if along else .17,.055,.17 if along else 2.52),col)

def label(text,p,size=1,angle=0,material="Bone"):
    font=bpy.data.curves.new("Stencil", "FONT")
    font.body=text
    font.align_x="CENTER"
    font.align_y="CENTER"
    font.size=size
    font.resolution_u=2
    o=bpy.data.objects.new("Marking · "+text,font)
    scene.collection.objects.link(o)
    o.location=godot_to_bl(p)
    o.rotation_euler=(math.pi/2,0,math.radians(angle))
    font.materials.append(materials[material])
    # Bake letters into the sector's static draw batch.
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh=ev.to_mesh()
    verts,polys,colors=parts[zone]
    base=len(verts)
    verts.extend(tuple(o.matrix_world @ v.co) for v in mesh.vertices)
    polys.extend(tuple(base+i for i in f.vertices) for f in mesh.polygons)
    colors.extend([material]*len(mesh.polygons))
    ev.to_mesh_clear()
    bpy.data.objects.remove(o,do_unlink=True)
    bpy.data.curves.remove(font)

def rail(a,b):
    # Rails on exposed sides only; mid-rail leaves the catwalk readable at range.
    a,b=Vector(a),Vector(b)
    for i in range(max(2,round((b-a).length/2.5))+1):
        p=a.lerp(b, i/max(2,round((b-a).length/2.5)))
        box(p+Vector((0,.48,0)),(.095,.96,.095),"Galvanised")
    for y,r,m in ((.52,.04,"Galvanised"),(.99,.068,"Ochre")):
        tube(a+Vector((0,y,0)),b+Vector((0,y,0)),r,m,6)

def stairs(a,b,width):
    """Visual treads with a continuously climbable collision slope."""
    a,b=Vector(a),Vector(b)
    n=math.ceil(abs(b.y-a.y)/.26)
    diff=b-a
    for i in range(n):
        p=a.lerp(b,(i+.5)/n)
        h=a.y+(i+1)*diff.y/n
        size=(abs(diff.x)/n+.025 if diff.x else width,.19,abs(diff.z)/n+.025 if diff.z else width)
        box((p.x,h-.096,p.z),size,"Galvanised")
    delta=Vector((0,0,width/2)) if diff.x else Vector((width/2,0,0))
    rail(a+delta,b+delta)
    layout["ramps"].append(dict(a=list(a),b=list(b),width=width))

def slab(x,z,w,d,y=0,matname="Pavement"):
    box((x,y-.18,z),(w,.36,d),matname,True)

def wall(x,z,w,d,h=5.1,y=0):
    box((x,y+h/2,z),(w,h,d),"Cast concrete",True)
    box((x,y+.42,z),(w+.065,.84,d+.065),"Board concrete")
    box((x,y+h-.23,z),(w+.09,.29,d+.09),"Gunmetal")
    along=w>d
    length=w if along else d
    for i in range(1,math.ceil(length/4.2)):
        t=i*length/math.ceil(length/4.2)-length/2
        box((x+(t if along else 0),y+h/2,z+(0 if along else t)),
            (.045 if along else w+.012,h-.15,d+.012 if along else .045),"Board concrete")

def room(name,x,z,w,d,h=5.2,doors=None,roof=.0):
    """Wall intervals are cut for each doorway, including short corner returns."""
    global zone
    zone=name
    layout["rooms"].append(dict(name=name,p=(x,h/2,z),s=(w,h,d)))
    doors=doors or {k:[(0,5)] for k in "nswe"}
    for side in "nswe":
        along=side in "ns"
        length=w if along else d
        pos= -length/2
        for offset,gap in sorted(doors.get(side,[]))+[(length/2,0)]:
            end=offset-gap/2
            span=end-pos
            if span>.08:
                t=(pos+end)/2
                wx=x+t if along else x+(-w/2 if side=="w" else w/2)
                wz=z+(-d/2 if side=="n" else d/2) if along else z+t
                wall(wx,wz,span if along else .56,.56 if along else span,h)
            if gap and h>4.5:
                wx=x+offset if along else x+(-w/2 if side=="w" else w/2)
                wz=z+(-d/2 if side=="n" else d/2) if along else z+offset
                box((wx,h-.53,wz),(gap if along else .7,1.05,.7 if along else gap),"Gunmetal",True)
                lamp(wx,h-1.10,wz,"x" if along else "z")
            pos=offset+gap/2
    if roof:
        slab(x,z-d/2+roof/2,w,roof,h,"Board concrete")

def crate(x,z,y=0,w=3.0,d=2.1,h=2.2):
    box((x,y+h/2,z),(w,h,d),"Enamel",True)
    for side in (-1,1):
        for i in range(1,6):
            box((x-w/2+i*w/6,y+h/2,z+side*d/2),(.08,h-.24,.055),"Gunmetal")
        for t in (-1,1):
            box((x+side*(w/2-.08),y+h/2,z+t*(d/2-.055)),(.14,h+.04,.14),"Ochre")
    for height in (.11,h-.11):
        box((x,y+height,z),(w+.1,.18,d+.1),"Gunmetal")

def fan(x,y,z,r,tag):
    name="Rotor_"+tag
    animated[name]=(x,y,z)
    tube((x,y-.12,z),(x,y+.12,z),r+.15,"Gunmetal",20)
    # Rotor geometry stored around its local origin for runtime animation.
    for i in range(8):
        angle=i*45
        p=transform((r*.48,0,0),(0,0,0),angle)
        box(p,(r*.69,.075,r*.20),"Galvanised",yaw=angle+19,into=name)
    tube((0,-.09,0),(0,.14,0),r*.20,"Ochre",10,into=name)
    for i in range(-2,3):
        length=2*math.sqrt(max(.01,r*r-(i*r/3)**2))
        box((x+i*r/3,y+.48,z),(.04,.04,length),"Gunmetal")

def machine(x,z,team,tag):
    box((x,1.18,z),(4.1,2.36,3.8),"Gunmetal",True)
    box((x,2.47,z),(3.8,.26,3.5),"Enamel")
    fan(x,2.71,z,1.25,tag)
    for i in range(6):
        box((x-1.3+i*.46,1.25,z+1.91),(.19,1.45,.09),"Galvanised")
    box((x,2.02,z+1.94),(2.7,.09,.04),team)
    duct((x-1.6,.6,z-1.1),(x-1.6,3.4,z-1.1),.24)
    duct((x-1.6,3.4,z-1.1),(x+.6,3.4,z-1.1),.24)


# Perimeter and slab openings. The slab over the service gallery stays walkable above.
shafts=[-60,-16,16,60]
edges=sorted({-90,90}|{x+d for x in shafts for d in (-2,2)})
for a,b in zip(edges,edges[1:]):
    mid=(a+b)/2
    if mid in shafts:
        slab(mid,-54.25,b-a,21.5)
        slab(mid,17,b-a,96)
    else:
        slab(mid,0,b-a,130)
for x in (-89.7,89.7):
    wall(x,0,.6,130,7)
for z in (-64.7,64.7):
    wall(0,z,180,.6,7)
for z in (-60,60):
    box((0,.013,z),(177,.021,.12),"Bone")
for p in ((0,-35),(0,0),(0,35)):
    x,z=p
    for i in range(8):
        ang=i*45
        cx,cy,cz=transform((0,0,2.1),(x,.016,z),ang)
        box((cx,cy,cz),(.68,.021,.22),"Ochre",yaw=ang)

zone="UG | Cable gallery"
slab(0,-45.5,124,4,-5.5,"Gunmetal")
wall(0,-47.6,124,.32,4.35,-5.5)
for a,b in zip(edges,edges[1:]):
    mid=(a+b)/2
    if mid not in shafts and a>=-62 and b<=62:
        wall(mid,-43.5,b-a,.28,4.35,-5.5)
for x in shafts:
    stairs((x,-5.5,-43.5),(x,0,-31),3.88)
    for sign in (-1,1):
        wall(x+sign*2.08,-37.25,.25,12.5,5.4,-5.5)
    lamp(x,-1.34,-45.3)
    box((x,-1.4,-47.25),(2.5,.55,.09),"Ochre")
for x in range(-60,61,6):
    lamp(x,-1.4,-45.5)
    box((x,-3.40,-47.4),(.16,3.8,.29),"Gunmetal")
duct((-60,-2.1,-47.1),(60,-2.1,-47.1),.18)
# Cap both ends so the player cannot leave the authored underground.
for x in (-62,62):
    wall(x,-45.5,.3,4.1,5.4,-5.5)

for sign,team,unit in ((-1,"Azure","WEST"),(1,"Vermilion","EAST")):
    def X(n):
        return sign*n
    # Generator hall A. Wide inward portal, service stair to the cable gallery,
    # and access beneath an exposed maintenance catwalk.
    room(unit+" A / SHIELD GENERATOR",X(54),-35,25,26,8.2,roof=3.0)
    label("A   /   FIELD DYNAMO",(X(54),6.8,-21.65),1.28)
    machine(X(47),-39,team,unit+"_generator")
    machine(X(63),-26.8,team,unit+"_pump")
    slab(X(47),-36,4,18,5.5,"Galvanised")
    rail((X(45),5.5,-44.5),(X(45),5.5,-28))
    stairs((X(58),0,-28),(X(49),5.5,-28),3)
    for z in (-41,-34,-29):
        tube((X(46),0,z),(X(46),5.38,z),.22,"Gunmetal",8)
    for z in (-46,-43):
        duct((X(42),7.14,z),(X(66),7.14,z),.36)
    # Reactor B. Faceted circular hall, four door sectors, two stairs,
    # upper ring and a third-level inspection bridge.
    cx,cz=X(54),0
    zone=unit+" B / REACTOR"
    layout["rooms"].append(dict(name=zone,p=(cx,6,0),s=(25,12,25)))
    for i in range(16):
        deg=i*22.5
        a=math.radians(deg)
        xx,zz=cx+12.6*math.sin(a),12.6*math.cos(a)
        if i%4:
            box((xx,4.8,zz),(5.13,9.6,.62),"Board concrete",True,deg)
            box((xx,8.85,zz),(5.12,.42,.8),"Gunmetal",yaw=deg)
        if i%2==1:
            tube((xx,0,zz),(xx,9.8,zz),.54,"Gunmetal",10)
            box((xx,4.75,zz),(.75,1.3,.75),team)
        # Ring uses 16 tangent segments, exposing only a portion of the floor.
        px,pz=cx+9.4*math.sin(a),9.4*math.cos(a)
        box((px,5.31,pz),(4.38,.38,2.15),"Galvanised",True,deg)
        if i not in (0,4,8,12):
            xx,_,zz=transform((0,0,-1.02),(px,5.5,pz),deg)
            vx,vz=math.cos(a)*1.8,-math.sin(a)*1.8
            rail((xx-vx,5.5,zz-vz),(xx+vx,5.5,zz+vz))
    label("B   /   REACTOR  02",(cx,9,12.96),1.15)
    for dx in (-6.5,6.5):
        stairs((cx+dx,0,-6.8),(cx+dx,5.5,6.65),2.6)
    stairs((cx-8.8,5.5,-4),(cx+3,11,-4),2.4)
    slab(cx+4.4,-4.0,3.4,6,11,"Gunmetal")
    rail((cx+6.05,11,-7),(cx+6.05,11,-1))
    # Overhead coolant manifolds hang above the clear installation ring.
    for y,r in ((8.8,1.42),(9.2,1.75),(10.2,1.38),(10.65,1.75)):
        tube((cx,y,0),(cx,y+.25,0),r,team if y in (8.8,10.2) else "Galvanised",20)
    duct((cx,10.15,0),(cx,10.15,9.8),.45)
    # Control C, four approaches, black server aisles, mezzanine and partial partitions.
    room(unit+" C / OPERATIONS",cx,35,25,24,7.3,roof=3.8)
    label("C   /   SIGNAL CONTROL",(cx,5.7,47.33),1.21)
    for off in (-7.8,7.8):
        for dz in (-6.6,3.6):
            xx,zz=cx+off,35+dz
            box((xx,1.75,zz),(2.2,3.5,3.7),"Insulator",True)
            for u in (-1,1):
                for i in range(6):
                    box((xx, .55+i*.47,zz+u*1.86),(1.85,.29,.06),"Galvanised")
                    box((xx-.62,.55+i*.47,zz+u*1.91),(.25,.066,.036),team)
    for dz,dx in ((-4.1,-4.0),(5.8,4.0)):
        wall(cx+dx,35+dz,5.2,.35,2.85)
    slab(cx,43,9.6,3.1,5.5,"Gunmetal")
    rail((cx-4.7,5.5,41.45),(cx+3.1,5.5,41.45))
    stairs((cx+5.9,0,31.8),(cx+5.9,5.5,43),2.85)
    for i in range(3):
        box((cx-3+i*1.5,2.65,45.8),(1.38,.9,.20),"Glass")
        box((cx-3+i*1.5,2.44,45.67),(.96,.04,.05),team)
    # Small adjoining chambers each have a relation to a larger hall.
    for idx,(title,x,z,w,d) in enumerate((
        ("Compressors",32,-38,12,14),("Switchgear",31,-15,13,11),
        ("Machine shop",31,13,15,12),("Data annex",34,38,12,15),
        ("Receiving",15,41,12,14),("Stores",13,-17,13,11),
        ("Calibration",14,18,12,12),("Control relay",55,54,19,9),
        ("Observation",78,30,13,12),("Auxiliary coolant",79,-29,13,12),
        ("Transit",77,48,13,11),("Filter bank",35,-55,16,9))):
        xx=X(x)
        room(unit+" "+title,xx,z,w,d,5.45,roof=d*.30)
        lamp(xx,4.93,z-d/2+1.5)
        label(f"{idx+4:02d}",(xx+w*.32,3.5,z+d/2+.29),1.25)
        if idx in (0,1,3,9):
            machine(xx+w*.24,z-d*.20,team,unit+"_"+str(idx))
        elif idx in (4,5,6,10,11):
            crate(xx+w*.23,z+d*.24,w=2.7,d=2.15,h=2.2)
            if idx in (4,5):
                crate(xx+w*.23,z+d*.24,y=2.24,w=2.2,d=1.8,h=1.55)
        else:
            box((xx-w*.22,1,z+d*.19),(3.1,2.0,1.2),"Enamel",True)
        if idx==8:
            slab(xx,z,4.0,6.4,5.5,"Galvanised")
            stairs((xx-1.6,0,z-12),(xx-1.6,5.5,z-.8),2.3)
    # Three spawn exit chicanes. Exterior baffles keep enemy castles out of sight.
    zone=unit+" | Blast baffles"
    for z in (-13,13):
        wall(X(78),z,9,.76,4.75)
        wall(X(69),z+math.copysign(2.7,z),.8,5,5.0)
    wall(X(65),0,1.05,7.6,5.6)
    box((X(65),4.3,0),(1.18,.44,7.7),team)
    # Optional shutters are actual missing wall spans occupied by dynamic objects.
    for site,(x,z) in enumerate(((41.5,-35),(41.4,0),(41.5,35))):
        layout["sectors"].append(dict(team=0 if sign<0 else 1,site=site,p=(X(x),1.9,z),s=(.55,3.8,4.9)))
    # These side doors are independent of the above shortcuts and can be reopened by powers.
    for x,z in ((66.5,-35),(66.5,35),(38,-38),(40,38),(20,41),(20.5,-17),(20,18)):
        layout["covers"].append([X(x),1.5,z])

zone="Spine | Interchange"
# Staggered concrete doglegs at each neutral station; courtyards between indoor sectors.
for s in (-1,1):
    for z in (-35,0,35):
        xx=s*5.7
        wall(xx,z+s*2.8,.9,8.8,5.65)
        box((xx,4.35,z+s*2.8),(1.02,.52,8.85),"Ochre")
    for x in (24,42):
        zz=s*53
        crate(x,zz,w=4.3,d=2.2,h=2.6)
        crate(-x,zz,w=4.3,d=2.2,h=2.6)
for i,z in enumerate((-35,0,35)):
    # Low lane markings, independent from the pickup.
    for s in (-1,1):
        box((s*2.9,.013,z),(.14,.02,6.2),"Bone")
    for s in (-1,1):
        xx=s*6.2; zz=z+s*2.8
        label("N  /  0"+str(i+1),(xx,3.3,zz+4.45),.70)

# Elevated transfer bridge. The stairwells sit in the open between the service buildings.
zone="L1 | North transfer"
slab(0,-7,51,3.8,5.5,"Galvanised")
for edge in (-8.86,-5.14):
    rail((-22.0,5.5,edge),(22.0,5.5,edge))
    box((0,5.08,edge),(51,.45,.16),"Ochre")
for side in (-1,1):
    stairs((24*side,0,-20),(24*side,5.5,-7.2),3.0)
    for x in (8,21):
        for z in (-8.7,-5.3):
            box((side*x,2.52,z),(.32,5.04,.32),"Gunmetal",True)
    label("NEXUS   /   TRANSIT",(side*11,5.04,-5.03),.36)
# Suspended, sagging cable bundles in the underground service corridor.
zone="UG | Cable gallery"
for k in range(3):
    for x in range(-60,60,8):
        pts=[(x+j*2,-1.58-k*.12-.30*math.sin(math.pi*j/4),-46.84+k*.1) for j in range(5)]
        for a,b in zip(pts,pts[1:]):
            tube(a,b,.038,"Oxide" if k==1 else "Insulator",5)
# Chevrons and direction signs on the floor, spaced beyond the capture rings.
zone="Spine | Interchange"
for sign in (-1,1):
    for lane in (-35,0,35):
        for x in (10,22):
            for dz in (-1,1):
                box((sign*x,.018,lane+dz*.37),(.84,.018,.13),"Ochre",yaw=sign*dz*36)

def flush():
    rotor_objects=[]
    for group,(vertices,faces,face_materials) in parts.items():
        mesh=bpy.data.meshes.new(group)
        mesh.from_pydata(vertices,[],faces)
        palette=list(dict.fromkeys(face_materials))
        for key in palette:
            mesh.materials.append(materials[key])
        mesh.polygons.foreach_set("material_index",[palette.index(k) for k in face_materials])
        mesh.update()
        obj=bpy.data.objects.new(group,mesh)
        scene.collection.objects.link(obj)
        if group in animated:
            x,y,z=animated[group]
            obj.location=godot_to_bl((x,y+.24,z))
            rotor_objects.append(obj)
    for obj in rotor_objects:
        for frame,angle in ((1,0),(37,math.pi/2),(73,math.pi),(109,3*math.pi/2),(145,2*math.pi)):
            obj.rotation_euler[2]=angle
            obj.keyframe_insert(data_path="rotation_euler",frame=frame,index=2)
        action=obj.animation_data.action
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for k in curve.keyframe_points:
                            k.interpolation="LINEAR"
    scene.frame_set(1)

flush()
OUT.mkdir(parents=True,exist_ok=True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/"Complexo NEXUS.blend"),compress=True)
bpy.ops.export_scene.gltf(filepath=str(OUT/"nexus.glb"),export_format="GLB",export_animation_mode="ACTIVE_ACTIONS",
                         export_nla_strips_merged_animation_name="Facility",export_frame_range=True)
(OUT/"nexus_layout.json").write_text(json.dumps(layout,ensure_ascii=False,separators=(",",":"))+"\n",encoding="utf-8")
print("NEXUS:",len(layout["rooms"]),"rooms,",len(layout["boxes"]),"colliders,",len(animated),"animated rotors")
