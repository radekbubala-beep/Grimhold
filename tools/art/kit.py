"""Bake the two early equipment sets. Run from repo root with Python + NumPy,
then godot --headless --script tools/art/bake_kit.gd.
Design coordinates are millimetres: right becomes -Z, depth becomes +X.
"""
from pathlib import Path
import numpy as np

OUT = Path("build/kit")
OUT.mkdir(parents=True, exist_ok=True)
WOOD, BARK, OAK, HIDE = "835030", "613623", "713921", "482826"
CORD, STRAW, BONE = "bd844c", "d9a565", "d3ab73"
IRON, EDGE, BLACK, COPPER = "657689", "ccdce2", "354253", "bf8050"
STONE, CHIP, FLINT = "716b70", "aaa09a", "494550"
METALS = [IRON, EDGE, BLACK, COPPER]
V = np.array
parts = []


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-10)


def mesh(points, faces, colors, smooth=54, grain=0):
    p = V(points, float).reshape(-1, 3)
    f = V(faces)
    tri = p[f]
    n = unit(np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]))
    normals = np.repeat(n[:, None], 3, axis=1)
    if smooth:
        links = [[] for _ in p]
        for j, face in enumerate(f):
            for k in face:
                links[k].append(j)
        for k, ids in enumerate(links):
            local = n[ids]
            weights = local @ local.T > np.cos(np.radians(smooth))
            normals[f == k] = unit(weights @ local)
    rgb = V([list(bytes.fromhex(c)) for c in colors]) / 255.
    rgb *= rng.uniform(1-grain, 1+grain, (len(f), 1))
    attr = np.c_[rgb.clip(0, 1), [c in METALS for c in colors]]
    attributes = np.repeat(attr[:, None], 3, 1)
    # Subtle variation along the fibres and dark seams on the plank edges.
    wood = np.isin(colors,[WOOD,OAK,BARK,"80472b","774126","a36539"])
    attributes[wood,:,:3] *= np.clip(.91+.085*np.sin(tri[wood,:,1:2]*.038 + tri[wood,:,0:1]*.18),.8,1)
    parts.append(np.concatenate([tri, normals, attributes], axis=2))


def loft(rows, color, smooth=54, grain=0, stripes=None, caps=True):
    # Viewed along the increasing axis, each section winds clockwise.
    m, n, _ = np.shape(rows)
    faces, colors = [], []
    for j in range(m-1):
        for i in range(n):
            a, b = j*n+i, j*n+(i+1)%n
            faces.extend([(a, a+n, b), (b, a+n, b+n)])
            c = color[j] if isinstance(color, list) else color
            colors.extend([stripes.get(i, c) if stripes else c]*2)
    if caps:
        for i in range(1, n-1):
            k = (m-1)*n
            faces.extend([(0, i, i+1), (k, k+i+1, k+i)])
            colors.extend([color, color] if isinstance(color, str) else [color[0], color[-1]])
    loft_points = V(rows)
    mesh(loft_points, faces, colors, smooth, grain)


def rod(path, color, n=12, rough=0, stripes=None, smooth=54, axis="y"):
    # Sections: height, radius, optional lateral offsets and depth radius.
    rows = []
    a = (np.arange(n)+.5)*np.pi*2/n
    texture = rng.uniform(1-rough, 1+rough, n)
    for y, r, *extra in path:
        x, z = (extra+[0, 0])[:2]
        depth = extra[2] if len(extra) > 2 else r
        scale = texture*rng.uniform(1-rough*.45, 1+rough*.45, n)
        row = np.c_[x+r*np.cos(a)*scale, np.full(n, y), z+depth*np.sin(a)*scale]
        if axis == "x":
            row = row[:, [1, 0, 2]]*[1, -1, 1]
        elif axis == "z":
            row = row[:, [0, 2, 1]]*[1, -1, 1]
        rows.append(row)
    loft(rows, color, smooth, rough*.32, stripes)


def band(y, r, h, color, x=0, tilt=0, depth=None, z=0):
    rows = []
    for dy, dr in [(-.5, -3), (-.34, 0), (.34, 0), (.5, -3)]:
        rows.append([(x+(r+dr)*np.cos(a), y+h*dy+tilt*np.cos(a), z+((depth or r)+dr)*np.sin(a))
                     for a in np.arange(16)*np.pi/8])
    loft(rows, color, 48, .035 if color in [CORD, STRAW] else 0)


def wrap(y, r, h, x=0, depth=None):
    for i, t in enumerate([1, -1]):
        band(y, r-7+i*3, h*.27, CORD if i else STRAW, x, t*h*(.41 if i else .51), (depth or r)+5+i*5)


def rivet(x, y, z, r=7, color=COPPER):
    rod([(z-5, r, x, -y), (z+2, r, x, -y), (z+5, r*.62, x, -y)], color, 8, axis="z")


def haft(hammer):
    top = 360 if hammer else 490
    bottom = -245 if hammer else -375
    r = 20 if hammer else 22
    if green:
        rod([(bottom, 25), (bottom+70, r), (80, r), (top-130, 26), (top, 29)],
            OAK, 16, stripes={2: BARK, 8: BARK, 12: BARK})
        band(bottom+16, 29, 38, BLACK)
        band(bottom+32, 30, 8, EDGE)
        for y in range(bottom+48, 85, 24):
            band(y, r+2, 24, HIDE, tilt=5)
        for y in [98, top-129, top-104]:
            band(y, 29, 12, COPPER if y == 98 else IRON)
        rod([(top-99, 28), (top-63, 34), (top-44, 44), (top+46, 43), (top+62, 33)], BLACK, 10)
        for y in [top-49, top+48]:
            band(y, 46, 12, EDGE)
        band(top-70,36,8,COPPER)
        rivet(0, top, 44, 16)
        rivet(0, top, -44, 16)
        rivet(0, top, 49, 8, BLACK)
    else:
        rod([(bottom, 19, -10), (bottom+20, 32, -8), (bottom+52, r),
             (-65, r), (67, r), (top*.42, 28, -29), (top*.57, 25, -9),
             (top*.69, 32, 19), (top*.83, 29, -4), (top, 37),
             (top+82, 35, 4), (top+96, 17, 7)], WOOD, 10, .088,
            {1: "804122", 4: BARK, 6: "ac683b", 9: "824322"})
        for y, x, radius, slope in [(bottom+51, 0, 29, 5), (bottom+70, 0, 27, -4),
                                     (93, -5, 29, -5), (top-87, -4, 36, 7),
                                     (top-66, -3, 38, 4), (top+60, 3, 41, -5)]:
            band(y, radius, 17, CORD, x, slope)


def axe():
    haft(False)
    if green:
        # Swept beard and continuous bright margin along the cutting arc.
        rows = []
        for y, inner, outer, depth in [(350, 174, 175, 3), (372, 145, 192, 13),
                (425, 131, 216, 18), (456, 85, 224, 20), (490, 75, 226, 22),
                (537, 85, 220, 21), (554, 133, 214, 17), (578, 201, 202, 2)]:
            b = outer-min(25, (outer-inner)*.48)
            rows.append([(inner,y,-depth), (b,y,-depth*.69), (outer,y,-1),
                         (outer,y,1), (b,y,depth*.69), (inner,y,depth)])
        loft(rows, IRON, 32, stripes={1: EDGE, 2: EDGE, 3: EDGE})
        rod([(-83,37,-490,0,30), (-72,39,-490,0,31), (-57,33,-490,0,25),
             (34,42,-491,0,29), (85,43,-496,0,21), (119,43,-497,0,12)], IRON, 8, axis="x")
    else:
        # Wind clockwise around the silhouette. The broken border is a
        # separate ring, so the flake scars stop short of the broad cheek.
        outline = [(-83,490),(-63,532),(11,540),(66,553),(113,581),(152,614),
                   (204,568),(221,541),(205,517),(226,490),(211,455),(203,438),
                   (181,443),(196,424),(176,389),(165,384),(156,350),
                   (126,394),(92,419),(42,430),(-20,441),(-64,453)]
        rings = [[],[],[],[],[]]
        for i,(x,y) in enumerate(outline):
            cut = 6 <= i <= 16
            u = rng.uniform(.68,.89) if cut else .8
            vx, vy = 70+(x-70)*u, 490+(y-490)*u
            d = rng.uniform(17,26) if cut else rng.uniform(28,38)
            rings[2].append((x,y,0))
            for s in [-1,1]:
                rings[2+s].append((vx,vy,d*s))
                rings[2+2*s].append((71+(vx-71)*.54,490+(vy-490)*.6,s*36))
        loft(rings,[STONE,CHIP,CHIP,STONE],0,.025,
             {i: STONE for i in [0,1,2,3,4,10,12,15,17,18,19,20,21]})
        # Keep the two flat cheeks continuous across their triangulation.
        parts[-1][-2*(len(outline)-2):,:,6:9] = V([111,104,108])/255
        wrap(488, 50, 132)
        band(417,38,10,BARK,-4,-9)
        band(135,30,15,CORD,-10,5)


def pick():
    haft(False)
    path = [(-258, 3,-417),(-207,18,-461),(-143,28,-493),(-74,35,-507),
            (0,42,-511),(87,35,-511),(161,29,-501),(229,18,-482),(288,1,-455)]
    if not green:
        path = [(-218,24,-446),(-183,46,-472),(-121,55,-493),(-61,56,-506),
                (6,62,-496),(84,54,-509),(159,47,-489),(213,34,-482),(288,2,-455)]
        path.insert(-2,(251,23,-467))
        wrap(490, 58, 145, depth=65)
    rod(path, ([EDGE]+[IRON]*(len(path)-3)+[EDGE]) if green else [STONE]*(len(path)-2)+[CHIP],
        8, 0 if green else .15, {1: EDGE, 5: BLACK} if green else None, 48 if green else 0, "x")


def hammer():
    rod([(-248,19,-6),(-224,27),(-160,20),(70,20),(192,24,7),(272,30,-5),
         (367,33),(463,27,6),(474,14,9)],WOOD,10,.1,{2:BARK,6:BARK})
    rows = []
    for x,y,h,d in [(-141,353,49,41),(-121,361,73,58),(-68,355,78,67),
                    (31,365,79,63),(111,354,85,72),(151,349,64,55)]:
        rows.append([(x,y+a*h,b*d) for a,b in
                     [(-1,-.63),(-1,.72),(-.78,1),(.67,1),(1,.65),(.93,-.7),(.64,-1),(-.72,-1)]])
    loft(rows,[CHIP,STONE,STONE,STONE,CHIP],0,.11)
    wrap(360,69,177,depth=85)
    for y in [244,263,-196]:
        band(y,34 if y>0 else 28,16,CORD,tilt=y%13-6)


def sword():
    rod([(-110, 21),(-80,18),(75,17),(151,25)], OAK if green else WOOD)
    for y in range(-73, 79, 17):
        band(y,19,17,HIDE if green else CORD,tilt=5)
    rod([(-124, 9),(-103,32),(-86,30),(-76,17)], BLACK if green else STONE,8,.03)
    if green:
        band(-88,31,9,COPPER)
        band(73,24,10,COPPER)
        rod([(-139,7,-147),(-124,18,-143),(-81,12,-114),(0,24,-104),
             (81,12,-114),(124,18,-143),(139,7,-147)],IRON,8,axis="x")
        start = len(parts)
        rod([(80,24),(110,43),(154,42),(655,30),(710,20),(798,.4)],
            BLACK,8,stripes={0:EDGE,1:IRON,2:IRON,3:EDGE,4:EDGE,5:IRON,6:IRON,7:EDGE})
        parts[start][:,:,2] *= .32
        parts[start][:,:,5] /= .32
        parts[start][:,:,3:6] = unit(parts[start][:,:,3:6])
        rod([(82,28),(110,47),(142,38),(183,4)],BLACK, 6)
        rivet(0,115,41,13)
        for side in [-1,1]:
            rivet(side*117,137,14,7)
    else:
        rod([(-108,14,-99),(-91,20,-103),(-15,24,-108),(65,19,-101),
             (97,12,-95)],BARK,8,.12,axis="x")
        # A broad, off-centre flake with a broken shoulder and a blunt tip.
        rows = []
        for y,left,right in [(98,-28,31),(143,-58,51),(188,-74,65),(259,-66,72),
                 (283,-53,69),(307,-64,74),(411,-59,82),(452,-69,76),(469,-67,64),
                 (489,-72,73),(580,-65,81),(635,-51,72),(689,-23,54),(731,18,42),(742,30,35)]:
            d = min(32,(right-left)*.42)
            ridge = (left+right)*.5+rng.uniform(-.19,.19)*d
            rows.append([(right,y,0),(right-d*.7,y,d*.77),(ridge,y,d),
                         (left+d*.82,y,d*.68),(left,y,0),(left+d*.61,y,-d*.76),
                         (ridge,y,-d),(right-d*.73,y,-d*.74)])
        loft(rows,FLINT,0,.115,{0:CHIP,3:STONE,4:CHIP,7:STONE})
        wrap(129,52,86)
        band(78,29,14,CORD)
        band(171,74,14,CORD,-4,-12,34)


def staff():
    if green:
        rod([(-1150,18),(-975,22),(-830,17),(170,18),(458,26),(620,29)], OAK,16,
            stripes={1:BARK,5:BARK,9:BARK,13:BARK})
        rod([(-1160,9),(-1105,26),(-1023,23)],IRON)
        rod([(444,25),(516,36),(588,33),(637,58),(661,33)],BLACK)
        for y, r in [(-1040,25),(456,31),(518,39),(583,38),(633,57)]:
            band(y,r,12,COPPER)
        for s in [-1,1]:
            rod([(575,12,23*s),(635,21,53*s),(692,16,87*s),(757,12,91*s),
                 (812,8,70*s),(844,1,45*s)],IRON,8,stripes={1:EDGE,5:EDGE})
            rivet(53*s,635,18,8)
        rivet(0,610,46,14)
        band(551,37,8,EDGE)
        for angle in range(0,360,90):
            a = np.radians(angle)
            rod([(601,12,32*np.cos(a),32*np.sin(a)),(665,9,49*np.cos(a),49*np.sin(a)),
                 (698,1,53*np.cos(a),53*np.sin(a))],EDGE,6)
    else:
        rod([(-1150,11,-24),(-1100,24,-11),(-876,18,11),(-706,22,-14),(-410,17,9),
             (-105,18),(87,18),(238,23,-12),(375,21,14),(481,31,-12),(612,37)],WOOD,10,
            .08,{2:BARK,7:BARK})
        rod([(565,31),(624,34,-8),(682,26,-4),(704,18)],BARK,9,.13)
        rod([(580,17,-16),(646,14,-42),(719,8,-48)],WOOD,8,.12)
        for y,x,r in [(482,-11,35),(606,-13,40),(624,-14,41),(676,-6,32)]:
            band(y,r,15,CORD,x,y%17-8)
    for y in range(-97,103,21):
        band(y,21,20,HIDE if green else BARK,tilt=6)
    for y in [-111,112]:
        band(y,24,12,IRON if green else CORD)


def shield():
    # Shield uses the game's XY plane directly, front faces positive design depth.
    rod([(-91,16),(91,16)],HIDE)
    for y in [-81,81]:
        rod([(0,17,0,-y),(48,24,0,-y)],BARK,axis="z")
    for i in range(-4,5):
        x = i*65
        rows = []
        for dx in [-31,-27,0,27,31]:
            u = x+dx
            h = np.sqrt(298**2-u*u)
            if not green:
                h += [5,-17,13,-8,9,-14,11,-7,4][i+4]+dx*.12
            d = (64 if abs(dx)<30 else 60) + (0 if green else (i*7)%9)
            rows.append([(u,-h,35),(u,-h,d),(u,h,d),(u,h,35)])
        loft(rows, [OAK,BARK,"80472b"][i%3] if green else [WOOD,"774126","a36539"][i%3],30, stripes={0:BARK,2:BARK})
    for y in [-135,135]:
        rod([(-235,12,-y,32,8),(-216,19,-y,32,10),(216,19,-y,32,10),(235,12,-y,32,8)],
            IRON if green else BARK,8,axis="x")
    n = 48
    for radius,z,rx,rz,c in ([(290,51,21,24,IRON),(269,69,6,6,EDGE),(303,53,9,22,BLACK)]
            if green else []):
        rows = []
        for a in np.linspace(0,2*np.pi,n+1):
            rows.append([((radius+rx*np.cos(t))*np.cos(a),(radius+rx*np.cos(t))*np.sin(a),z+rz*np.sin(t))
                         for t in np.arange(10)*np.pi/5])
        loft(rows,c,58,caps=False)
    for a in np.arange(16)*np.pi/8:
        x,y = np.cos(a),np.sin(a)
        if green:
            rivet(288*x,288*y,75,11)
            rivet(287*x,287*y,27,9)
        else:
            for offset in [-9,9] if x*y != 0 else [0]:
                rod([(v,7,269*x-offset*y,-269*y-offset*x) for v in [28,76]],CORD,7,axis="z")
                for z in [29,73]:
                    start = len(parts)
                    rod([(247,7,-offset,z),(292,7,-offset,z)],CORD,7,axis="x")
                    rotate(start,a)
    if green:
        for i in range(4):
            start = len(parts)
            rod([(62,32,0,70,10),(135,22,0,70,10),(238,6,0,70,5)],BLACK,6)
            rivet(0,139,79,9)
            rotate(start,i*np.pi/2)
        rod([(60,116),(73,116),(81,101),(84,83),(116,66),(137,32),(142,16)],
            [BLACK,EDGE,IRON,BLACK,IRON,EDGE],16,axis="z")
        for a in np.arange(8)*np.pi/4:
            rivet(96*np.cos(a),96*np.sin(a),81,8)
    else:
        rod([(58,93),(86,83),(117,51),(121,23)],STONE,9,.15,smooth=0,axis="z")
        for a in [-.76,.76]:
            start = len(parts)
            rod([(-150,8,0,64),(-78,9,0,100),(-47,10,0,123),(0,10,0,131),(47,10,0,123),(78,9,0,100),(150,8,0,64)],CORD,8)
            rotate(start,a)


def rotate(start,a):
    c,s = np.cos(a),np.sin(a)
    for part in parts[start:]:
        for k in [0,3]:
            part[:,:,k:k+2] = part[:,:,k:k+2] @ V([[c,s],[-s,c]])


def bow():
    rod([(-86,18),(86,18)],OAK if green else WOOD)
    for y in range(-63,70,18 if green else 31):
        band(y,18,18,HIDE if green else BARK,tilt=4)
    for s in [-1,1]:
        band(s*78,24,17,IRON if green else BARK)
    rod([(-22,6,-93,-31,17),(22,6,-93,-31,17)],IRON if green else STONE,8,axis="x")


def limb(j):
    r = (26 if green else 21)-j*2
    path = [(-50,r),(0,r-1,0 if green else (-1)**j*5),(50,r-2)]
    if j == 5:
        path = [(-50,r),(13,r-2),(39,r+1,4),(50,4,9)]
    rod(path, OAK if green else WOOD,12,.015 if green else .065,
        {0:BLACK,5:BLACK,2:"a2552a",9:"a2552a"} if green else {2:BARK,8:BARK})
    if green and j in [0,2,5]:
        rod([(-41,r+3),(-23,r+5),(18,r+3),(36,r)], BLACK,10)
        band(-34,r+6,10,EDGE)
        band(19,r+4,8,COPPER)
        band(7,r+5,5,EDGE)
        rivet(0,-6,r+4,7)
    if not green and j in [0,3,5]:
        for y in [-17,1]:
            band(y,r+4,15,CORD if y else STRAW,tilt=5)
        if j==0:
            rod([(-45,9,0,21),(-12,13,0,22),(28,2,0,18)],STONE,6,.1,smooth=0)


def save(name):
    data = np.concatenate(parts).reshape(-1,10)
    p = data[:,:3]
    if name not in ("shield", "staff"):
        for k in [0,3]:
            data[:,k:k+3] = data[:,[k+2,k+1,k]]*[1,1,-1]
    elif name == "shield":
        data[:,[0,2,3,5]] *= -1
    if name.startswith("limb"):
        p[:,1] *= 10
        data[:,4] *= .1
        data[:,3:6] = unit(data[:,3:6])
    p *= .001
    data.astype("<f4").tofile(OUT / (name+("_iron" if green else "_raw")+".bin"))
    parts.clear()


for green in [False, True]:
    for make in [axe, pick, hammer, sword, staff, shield, bow]:
        if green and make is hammer:
            continue
        rng = np.random.default_rng(42)
        make()
        save(make.__name__)
    for j in range(6):
        limb(j)
        save(f"limb{j}")
