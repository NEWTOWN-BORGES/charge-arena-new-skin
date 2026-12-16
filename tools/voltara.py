"""Reproduce the original Voltara street atlas on the same 2400-unit grid as the game.

Requires Pillow and Shapely 2. Roads and lots are constructed before rasterising.
The game draws all labels, route numbers and mission markers at screen resolution.
"""
from pathlib import Path
from math import cos, sin, radians
import random

from PIL import Image, ImageDraw
from shapely import LineString, Point, Polygon, box, union_all
from shapely.affinity import rotate, translate

ROOT = Path(__file__).resolve().parents[1]
rng = random.Random(248)
S = 2
PAPER = "#efe6ca"
ROAD = "#fffdf1"
BORDER = "#b5aa90"
PARK = "#9ece8d"
SEA = "#61b6c8"
sheet = Image.new("RGB", (2400*S,)*2, SEA)
ink = ImageDraw.Draw(sheet)


def coords(points):
    return [(round(x*S), round(y*S)) for x, y in points]


def pieces(shape):
    if shape.is_empty:
        return
    if hasattr(shape, "geoms"):
        for sub in shape.geoms:
            yield from pieces(sub)
    else:
        yield shape


def fill(shape, color, outline=None, width=1):
    for p in pieces(shape):
        if p.geom_type != "Polygon":
            continue
        path = coords(p.exterior.coords)
        ink.polygon(path, color)
        if outline:
            ink.line(path, outline, width=round(width*S), joint="curve")


def stroke(line, color, width):
    for item in pieces(line):
        if item.geom_type in ("LineString", "LinearRing"):
            ink.line(coords(item.coords), color, width=round(width*S), joint="curve")


def disc(x, y, r, color):
    ink.ellipse(((x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S), color)


def curve(points, n=2):
    for _ in range(n):
        points = [points[0]] + [((1-t)*a+t*c, (1-t)*b+t*d)
                                for (a,b),(c,d) in zip(points,points[1:])
                                for t in (0.25, 0.75)] + [points[-1]]
    return LineString(points)


def ring(x, y, r):
    return Point(x,y).buffer(r, quad_segs=32)


def patch(points):
    return Polygon(points).buffer(28).buffer(-18)


# Two rivers meet at the commercial harbour. The eastern islands are linked by bridges.
coast = patch([(-120,-120),(920,-120),(1080,180),(1510,80),(1750,-120),(2560,-120),
               (2530,530),(2200,640),(2010,800),(2040,1020),(1900,1210),(1890,1510),
               (1780,1580),(1830,1760),(1640,1940),(1660,2170),(1770,2550),
               (-100,2550),(-100,1950),(165,1810),(180,1580),(80,1420),(-100,1270)])
river = curve([(430,-100),(700,340),(1040,590),(900,850),(720,1040),(770,1330),
               (1180,1520),(1280,1760),(1100,1910),(1100,2120),(1420,2510)],3)
port = curve([(770,1180),(970,1000),(1300,1040),(1530,1250),(1730,1320),(2050,1270)],3)
lagoon = curve([(-80,420),(210,420),(340,550),(560,530),(645,330),(470,165),(-60,105)])
isles = [patch(points) for points in [
    [(1850,1900),(2070,1740),(2240,1810),(2320,2090),(2170,2220),(1930,2190)],
    [(1940,1430),(2050,1240),(2220,1190),(2360,1370),(2230,1550),(2070,1650)],
    [(2130,910),(2290,760),(2410,1000),(2240,1080)]]]
shore = coast.difference(union_all([river.buffer(47),port.buffer(66),lagoon.buffer(49)]))
quays = [box(815+i*55,1045-i*16,845+i*55,1144-i*11) for i in range(5)]
quays += [box(1810,1360+40*i,1970,1383+40*i) for i in range(4)]
land = union_all([shore, *isles, *quays]).buffer(5).buffer(-5)
for w, color in [(51,"#78c7d3"),(29,"#8ed8de"),(13,"#bdebe2"),(6,"#fff1c7")]:
    fill(land.buffer(w), color, "#95d4d7")
fill(land, PAPER, "#669d98", 2)
for _ in range(650):
    x,y = rng.randrange(2400),rng.randrange(2400)
    if not land.intersects(Point(x,y).buffer(16)):
        stroke(LineString([(x-7,y),(x+8,y)]),"#d0eeee",1.3)

# Angled street grids grow from distinct town centres.
districts = [(505,435,14,92),(1230,350,-12,90),(1840,540,32,104),
             (440,1090,-20,108),(1250,850,12,78),(1750,1030,28,84),
             (415,1550,21,94),(980,1350,-12,75),(1490,1580,-16,82),
             (510,2010,-26,100),(930,1930,16,75),(1450,2110,12,90),
             (2110,1450,32,102),(2110,2050,-19,82)]
greens = union_all([ring(x,y,r) for x,y,r in [
    (130,880,240),(425,815,152),(1030,150,155),(1365,410,96),
    (723,1420,118),(887,1290,106),(1312,1795,100),(1440,1985,92),
    (690,2220,132),(2090,1900,120),(540,610,124),(370,1220,74),
    (1970,480,112),(670,1690,73),(796,255,90),(160,2235,170)]])
greens = greens.intersection(land.buffer(-8))
stadiums = [(821,2020,19),(1420,734,12),(1810,928,28),(434,389,14),(465,1020,-20),
            (1500,328,-12),(1730,1510,-16),(2030,2080,-19),(365,1810,-26)]
def oval(x,y,angle):
    return rotate(LineString([(x-23,y),(x+23,y)]).buffer(48),angle)

main_roads = [
    [(-100,745),(468,725),(970,515),(1350,300),(2010,260),(2500,420)],
    [(90,2500),(475,2150),(705,1890),(650,1400),(501,1000),(650,675),(650,-80)],
    [(-20,1110),(480,950),(920,1120),(1270,1140),(1620,1010),(2170,480)],
    [(-30,1680),(437,1540),(790,1600),(1060,1560),(1600,1640),(2190,1460)],
    [(-60,2200),(470,1950),(890,1900),(1160,1950),(1320,2020),(1660,2080),(2130,1960)],
    [(1080,2510),(1000,2150),(890,1900),(940,1600),(1040,1430),(1240,1210),(1260,790),(1430,380),(1640,-60)],
    [(1600,2480),(1390,2160),(1320,2020),(1500,1650),(1390,1230),(1680,970),(1740,660),(1930,425),(1980,-50)],
    [(140,130),(440,370),(890,500),(1130,770),(1470,870),(1720,970),(1910,1330),(2130,1320)],
    [(245,1820),(490,1640),(650,1400),(940,1130),(940,900),(800,690),(930,560),(1340,330)],
    [(330,800),(280,1250),(340,1610),(460,1900),(700,2140),(690,2510)],
    [(920,1740),(1270,1800),(1650,1780),(2030,2080),(2350,2420)]]
arteries = [curve(path) for path in main_roads]
belt = curve([(420,1450),(387,1120),(520,800),(885,600),(1480,550),(1800,780),
              (1750,1300),(1620,1660),(1370,1850),(1050,1820),(620,1720),(420,1450)],3)
arteries.append(belt)
# Join banks with complete bridges, stopping roads that lead out to sea.
crossings = []
for road in arteries:
    for gap in pieces(road.difference(land)):
        if gap.length < 520 and land.distance(Point(gap.coords[0])) < 1 and land.distance(Point(gap.coords[-1])) < 1:
            crossings.append(gap)
roads = union_all([union_all(arteries).intersection(land), *crossings])
pavement = roads.buffer(14)
for i,(x,y,angle,step) in enumerate(districts):
    # Clip each neighbourhood at the perpendicular bisectors to adjacent centres.
    zone = box(-50,-50,2450,2450)
    for u,v,_,_ in districts:
        if (x,y) == (u,v):
            continue
        a,b = (u+x)/2,(v+y)/2
        dx,dy = (u-x)*6,(v-y)*6
        zone = zone.intersection(Polygon([(a-dy,b+dx),(a+dy,b-dx),(a+dy-dx,b-dx-dy),(a-dy-dx,b+dx-dy)]))
    zone = zone.intersection(land.buffer(-7))
    if zone.is_empty:
        continue
    tint = ["#e6d5bd","#ead6bc","#e5d7c8","#ded3bd","#e6d2b7"][i%5]
    fill(zone, tint, ROAD, 7)
    grid = rotate(zone,-angle,origin=(x,y))
    minx,miny,maxx,maxy = map(round,grid.bounds)
    def turn(obj):
        return rotate(obj,angle,origin=(x,y))
    for a in range(minx,maxx,step):
        for b in range(miny,maxy,step):
            block = turn(box(a,b,a+step,b+step))
            if not zone.intersects(block):
                continue
            stroke(block.exterior.intersection(zone), ROAD, 8)
            if rng.random() < 0.075:
                fill(block.intersection(zone).buffer(-5),"#bbd99e")
                continue
            pitch = (step-11)/3
            tall = (i in (4,7,10))
            for col in range(3):
                for row in range(3):
                    if (col==1 and row==1) or rng.random() < 0.12:
                        continue
                    px,py = a+7+col*pitch,b+7+row*pitch
                    w,h = pitch*rng.uniform(0.65,0.93),pitch*rng.uniform(0.56,0.9)
                    roof = turn(box(px,py,px+w,py+h))
                    if not zone.contains(roof) or pavement.intersects(roof):
                        continue
                    color = rng.choice(["#7797aa","#90abba","#afbdbd","#a0b6c6"] if tall else
                                       ["#c98964","#e89970","#efac7b","#d4ab8d","#b8b8b0","#d99e78"])
                    height = rng.randint(4,9) if tall else 3
                    fill(translate(roof, height*.65, height), "#ae9e8a")
                    fill(roof,color,"#927f71",0.9)
                    vertices = list(roof.exterior.coords)
                    stroke(LineString(vertices[2:5]),"#fce5c5",1.7)
                    if tall:
                        fill(roof.buffer(-5),"#d2dee0")
                    else:
                        stroke(turn(LineString([(px+1,py+h/2),(px+w-1,py+h/2)])),"#fbd0a7",1.3)

# Trees, park trails and a ring railway.
fill(greens,PARK,"#7da976",2)
for i in range(16500):
    x,y = rng.randrange(2400),rng.randrange(2400)
    if not greens.contains(Point(x,y)):
        continue
    r = rng.randint(4,10)
    disc(x+2,y+3,r,"#69986c")
    disc(x,y,r,rng.choice(["#62a975","#509879","#87bb71","#7ab079"]))
    disc(x-2,y-2,r*.46,"#9fcb78")
for w,col in [(24,"#a5947b"),(20,ROAD),(14,"#ffc967"),(1.5,"#ffeda1")]:
    stroke(roads,col,w)
for w,col in [(26,"#bb956b"),(22,"#fffbea"),(16,"#f6a05f"),(2,"#fff2bb")]:
    stroke(belt,col,w)
rail = curve([(-5,1825),(410,1880),(690,1810),(900,1780),(1010,1820),
              (1140,1990),(1340,2230),(1890,2360),(2120,2450)],3)
stroke(rail,"#f9f2d8",9)
stroke(rail,"#877e7d",6)
for i in range(0,int(rail.length),12):
    stroke(LineString([rail.interpolate(i),rail.interpolate(i+6)]),"#faf1dc",3)
for p in [(432,1855),(885,1795),(1325,2210)]:
    disc(*p,9,"#625964")
    disc(*p,5,"#fff5ed")
# Stadium seating, grounds and surrounding paths.
# The two western forts have bastions. Factories, the launch site and island
# gardens have different footprints so they can be recognised without labels.
for index,(x,y,a) in enumerate(stadiums):
    def local_rect(dx,dy,w,h,color,outline=None):
        footprint = box(x+dx-w/2,y+dy-h/2,x+dx+w/2,y+dy+h/2)
        fill(rotate(footprint,a,origin=(x,y)),color,outline,2)
    if index in (3,4):
        local_rect(0,0,108,100,"#88bb85",ROAD)
        local_rect(0,0,76,68,"#afafa9","#677f85")
        local_rect(0,0,56,48,"#ebd3a6",ROAD)
        for u in (-37,37):
            for v in (-33,33):
                local_rect(u,v,23,23,"#8a6c58","#556771")
                local_rect(u,v,15,15,"#d78050",ROAD)
        local_rect(0,0,29,25,"#b95642",ROAD)
        continue
    if index in (1,5):
        for r,col in [(63,ROAD),(59,"#b0c1c3"),(51,"#788a98"),(46,"#ccd4d0"),(34,"#6691a9"),(25,"#e7e5df")]:
            disc(x,y,r,col)
        local_rect(0,0,7,48,"#e48b68")
        for u in (-1,1):
            local_rect(u*78,0,33,68,"#556e92",ROAD)
            for v in range(-2,3):
                local_rect(u*78,v*12,32,1,"#d8ddeb")
        continue
    if index in (6,8):
        local_rect(0,0,142,102,"#d6cbb7",ROAD)
        for u in (-45,0,45):
            local_rect(u,0,34,81,"#8c8d86","#675e59")
            for v in range(3):
                local_rect(u,v*23-23,30,18,"#b5c5ce",ROAD)
            local_rect(u,-33,32,8,"#ba6e4a")
        continue
    if index == 7:
        for r,col in [(85,ROAD),(80,"#86bf80"),(64,ROAD),(59,"#61a878")]:
            disc(x,y,r,col)
        for angle in range(0,360,45):
            u,v = cos(radians(angle)),sin(radians(angle))
            stroke(LineString([(x,y),(x+80*u,y+80*v)]),ROAD,4)
            disc(x+46*u,y+46*v,10,"#fbd687")
        disc(x,y,30,ROAD)
        disc(x,y,26,SEA)
        disc(x,y,8,ROAD)
        continue
    for size,color in [(10,ROAD),(5,"#87ad87"),(0,"#796f68"),(-3,"#f8eaca"),(-9,"#c07c55"),
                       (-15,"#f9d895"),(-18,"#faf5d8"),(-20,"#6daf8e")]:
        fill(oval(x,y,a).buffer(size),color)
    fill(rotate(box(x-36,y-20,x+36,y+20),a),None,ROAD,1.5)
    fill(ring(x,y,9),None,ROAD,1.5)
    stroke(rotate(LineString([(x,y-20),(x,y+20)]),a),ROAD,1.5)
for x,y,angle in [(2305,1650,20),(1800,1890,-10),(1180,1025,75),(1154,1897,38),
                  (1940,1190,-35),(2080,1030,25),(2230,620,30),(1960,2240,-40)]:
    hull = Polygon([(x-7,y+16),(x-7,y-7),(x,y-18),(x+7,y-7),(x+7,y+16)])
    fill(rotate(hull,angle),ROAD,"#377b94",2)
    fill(rotate(box(x-4,y-5,x+4,y+7),angle),"#d87958")

sheet.resize((2048,2048),Image.Resampling.LANCZOS).save(
    ROOT / "voltara-2d.jpg",quality=95,subsampling=0)
