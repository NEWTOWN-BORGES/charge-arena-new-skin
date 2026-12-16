"""Voltara. Static terrain only, with paths, fog and text drawn by Godot."""
import math
import random
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector
from story_scenes import light, mat, reset, world_color

root = Path(__file__).resolve().parents[2]
rng = random.Random(72)
reset()
world_color("95bded", 0.6)
def primitive(loc, material, bevel=0, size=None, **cone):
    mesh = bpy.data.meshes.new("Voltara")
    bm = bmesh.new()
    if size:
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=size, verts=bm.verts[:])
    else:
        bmesh.ops.create_cone(bm, cap_ends=True, **cone)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Voltara", mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    mesh.materials.append(material)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 3

def box(loc, size, material, bevel=0):
    primitive(loc, material, bevel, size)

def cylinder(loc, radius, depth, material, verts, offset):
    primitive((loc[0],loc[1],loc[2]+offset), material, radius1=radius, radius2=radius, depth=depth, segments=verts)

sea = mat("mar", "1789ae")
shore = mat("praia", "eebe76")
grass = mat("prado", "79bf72")
pines = mat("bosque", "248977")
rock = mat("serra", "69798a")
road = mat("rua", "566479")
rim = mat("pedra", "e9e9d4")
box((0,0,-0.5), (110,110,1), sea)
def island(x,y,r,z,c):
    # Offset overlapping terraces to avoid coplanar faces at the junctions.
    base = 0.001 * (x + 1.71*y) + 0.075
    for dz, scale, material in [(0.01,1.08,shore),(0.14,1.02,rock),(z,1,c)]:
        cylinder((x,y,dz*0.5-0.18),r*scale,dz+0.36,material,verts=12, offset=base*0.2)

for x,y,r in [(0,0,19),(-9,-16,11),(2,-19,8),(10,-10,10),(-13,10,9),(9,14,12),(-3,19,8),(-17,-2,7)]:
    island(x,y,r,0.42,grass)
for x,y in [(-17,20),(18,-19),(23,-6),(-22,-17)]:
    island(x,y,4.2,0.36,pines)
for i in range(72):
    x,y=rng.uniform(-25,25),rng.uniform(-26,26)
    if math.hypot(x,y)>18:
        box((x,y,0.04),(rng.uniform(0.35,1.7),0.07,0.02),rim)
for i in range(36):
    x,y=rng.uniform(-4,15),rng.uniform(15,25)
    r=rng.uniform(1,3)
    primitive((x,y,r*0.8),rock if i%3 else pines,segments=6,radius1=r,radius2=0.25,depth=r*1.6)
for i in range(145):
    x,y=rng.uniform(-20,17),rng.uniform(-20,18)
    if (x<-10 or y>10 or y<-9) and math.hypot(x,y)<21:
        primitive((x,y,1.05),pines,segments=7,radius1=0.52,radius2=0,depth=rng.uniform(1.0,2.4))
blocks = [mat("tinta",v) for v in ("2576a4","ca6853","e2a35a","5b6296","428994")]
for x,y,n in [(0,0,3),(-7,-11,2),(11,6,2),(-9,9,1),(8,-10,2)]:
    for i in range(-n,n+1):
        for j in range(-n,n+1):
            u,v=x+i*1.8,y+j*1.8
            box((u,v,0.44),(1.8,1.8,0.08),road)
            h=rng.uniform(0.6,3.8) if n==3 else rng.uniform(0.45,1.6)
            box((u,v,0.5+h/2),(1.25,1.23,h),rng.choice(blocks),0.08)
            box((u,v,0.52+h),(1.29,1.28,0.12),rim,0.04)
            box((u+0.14,v,0.69+h),(0.62,0.5,0.25),road)
# Windows facing the camera, solar collectors on the rooftops.
            for floor in range(int(h/0.55)):
                box((u,v-0.619,0.77+floor*0.55),(1.08,0.03,0.21),sea if floor%2 else shore)
            box((u+0.14,v,0.823+h),(0.52,0.42,0.025),sea)
# Landmarks from the shipped environments, fitted by their world-space bounds.
for name,x,y,width in [('siege_ilhas',-17,20,8),('jardim',18,-19,8),('siege_floresta',-14,4,10),
                        ('brawl_scrapyard',-14,-14,9),('siege_espaco',10,18,8),('siege_submarina',21,-6,8)]:
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=str(root/'art/worlds'/(name+'.glb')))
    items=list(bpy.context.selected_objects)
    bpy.context.view_layer.update()
    pts=[o.matrix_world@Vector(v) for o in items if o.type=='MESH' for v in o.bound_box]
    lo,hi=[Vector([op(p[k] for p in pts) for k in range(3)]) for op in (min,max)]
    origin=(lo+hi)/2
    origin.z=lo.z
    scale=width/max((hi-lo).x,(hi-lo).y)
    for o in items:
        if not o.parent:
            o.location=Vector((x,y,0.55))+(o.location-origin)*scale
            o.scale*=scale
light("AREA",(-16,-20,42),35000,"fff0d0",24,(0,0,0))
sun=light("SUN",(20,-30,42),2.2,"fff4d8",target=(0,0,0))
sun.data.angle=0.16
scene=bpy.context.scene
cam=bpy.data.objects.new("Voltara",bpy.data.cameras.new("Cidade"))
scene.collection.objects.link(cam)
cam.data.type="ORTHO"
cam.data.ortho_scale=52
cam.location=(0,-29,72)
cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler()
scene.camera=cam
scene.render.engine='CYCLES'
scene.cycles.samples=3
scene.render.threads_mode="FIXED"
scene.render.threads=2
scene.cycles.use_denoising=True
scene.render.resolution_x=scene.render.resolution_y=1600
scene.render.image_settings.file_format='JPEG'
scene.render.image_settings.quality=91
scene.view_settings.look="AgX - Medium High Contrast"
scene.render.filepath=str(root/'art/story/voltara.jpg')
bpy.ops.render.render(write_still=True)
