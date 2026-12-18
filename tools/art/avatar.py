"""Run Blender -b -P tools/art/avatar.py from project root. Shares the class bind pose."""
import bpy, sys, math
from mathutils import Vector as V
sys.path.insert(0, "tools/art")
import stylized as s

s.init({name: (rgb, 0, .84) for name, rgb in dict(skin=(.76,.54,.39), hair=(.22,.13,.08),
    ivory=(.76,.66,.54), eye=(.12,.08,.06), linen=(.43,.39,.33), hem=(.32,.27,.22), seam=(.275,.226,.183), lip=(.43,.22,.15)).items()})
C = V((s.MID,-.012,0))
X,Y,Z = s.X,s.Y,s.Z

def group(slot, build):
    start = len(s.PARTS)
    build()
    for part in s.PARTS[start:]:
        part["slot"] = slot

def strand(slot, points, widths, material="hair"):
    s.sweep("lock", [s.hc+V(p)*.001 for p in points], [(r*.001,r*.00075) for r in widths],
            material,"Head",slot,hint=Y,n=10)

for female in (False,True):
    tag = "woman" if female else "man"
    # Facial planes measured from the centre of the cranium in millimetres.
    # Vary the lower jaw, chin, temple, brow ridge and cheekbone independently.
    s.hc.x=s.MID
    rings=[]
    profile=[(-124,19,80,10),(-119,34,93,26),(-108,52,98,44),(-91,71,94,58),
        (-74,78,99,69),(-55,81,104,75),(-39,83,102,80),(-27,87,101,86),
        (-15,91,100,93),(-4,92,98,96),(6,93,96,98),(14,94,100,99),
        (22,95,105,100),(31,96,106,100),(48,95,102,99),(72,88,94,95),
        (95,73,77,74),(114,52,54,51),(125,27,29,25)]
    for z,rx,depth,back in profile:
        ring=[]
        if female:
            rx*=.73+.24*s.smooth((z+120)/110)
        for i in range(48):
            a=math.tau*i/48
            x=rx*math.sin(a)
            f=math.cos(a)
            y=-back*f
            if f>0:
                u=abs(x)
                def bump(cx,cz,w,h):
                    return math.exp(-((u-cx)/w)**2-((z-cz)/h)**2)
                y=-depth*f**.72
                y+=6*bump(34,5,21,11)-8*bump(53,-15,21,15)
                y-= (3 if female else 10)*bump(31,21,31,9)
                y+=5*bump(55,-50,17,22)-4*bump(12,-54,22,18)
                y-=6*bump(0,-102,28,12)
            if female and z<0:
                z_face = z*.90
            else:
                z_face = z
            ring.append(s.hc+V((x,y,z_face))*.001)
        rings.append(ring)
    s.loft("face",rings,"skin","Head",tag,level=1)
    def face_tube(points,widths,mat,sg=1):
        s.sweep("detail",[s.hc+V((x*sg,y,z))*.001 for x,y,z in points],
            [(a*.001,b*.001) for a,b in widths],mat,"Head",tag,hint=Z,n=10)
    s.column("bridge",s.hc,[(1.663,.009,.011,.014,-.106),(1.669,.013,.016,.021,-.11),
        (1.676,.011,.017 if female else .022,.021,-.111),(1.686,.009,.014,.017,-.108),
        (1.711,.009,.009,.015,-.1),(1.725,.013,.008,.015,-.097)],"skin","Head",tag)
    for sg in (-1,1):
        face_tube([(10,-107,-29),(14,-111,-29),(17,-106,-30)],[(6,7),(6,7),(4,5)],"skin",sg)
        face_tube([(86,2,-6),(98,1,1),(102,2,7)],[(22,13),(27,14),(21,8)],"skin",sg)
        face_tube([(18,-96,4),(27,-97,5),(37,-95,5),(49,-90,6),(55,-84,8)],
            [(1,2),(6,5),(7,6),(5,5),(1,2)],"ivory",sg)
        face_tube([(34,-97,5),(35,-101,5)],[(6,6),(5,5)],"eye",sg)
        face_tube([(33,-104,7),(34,-104,7)],[(1,1),(1,1)],"ivory",sg)
        face_tube([(17,-99,5),(30,-101,13 if female else 11),(42,-97,13 if female else 11),(55,-88,10 if female else 7)],
            [(1,1),(2,2),(2,2),(1,1)],"eye",sg)
        face_tube([(15,-109,17),(25,-111,21 if female else 18),(42,-106,27 if female else 24),(54,-97,25),(68,-82,20)],
            [(2,2),(5,5),(4 if female else 7,5),(4,4),(1,1)],"hair",sg)
        face_tube([(0,-108,-54),(8,-109,-52),(18,-105,-55),(28,-99,-54 if female else -58)],
            [(3,4),(4,5),(3,4),(1,1)],"lip",sg)
        face_tube([(0,-109,-59),(12,-108,-59),(27,-100,-58)],[(3,3),(3,3),(1,1)],"lip",sg)
    s.column("neck",C,[(1.434,.16,.086,.084),(1.489,.117,.074,.082),
        (1.515,.083,.061,.071),(1.55,.049 if female else .066,.055,.061),
        (1.635,.049 if female else .066,.056,.061)],"skin",s.NECK_W,tag)
    top = tag+"Top"
    def cloth(slot, rows, mat="linen"):
        s.column("cloth",C,[(h*.001,w*.001,f*.001,b*.001) for h,w,f,b in rows],mat,s.TORSO_W,slot)
    waist = 138 if female else 173
    chest = 181 if female else 214
    cloth(top,[(965,202,143,147),(988,200,142,146),(1030,181,129,132),(1110,waist,110,105),
        (1170,waist,107,103),(1250,chest-8,123,114),(1320,chest,154 if female else 131,120),
        (1370,chest,140,119),(1435,180 if female else 213,106,96),(1475,181 if female else 211,97,96),(1510,125,87,92),(1520,77,69,76)])
    cloth(top,[(1506,125,86,92),(1516,106,82,86),(1524,76,70,76)],"seam")
    cloth(top,[(964,204,145,149),(980,204,145,149),(985,202,144,148)],"seam")
    # Bound opening, stitched placket and drawcord.
    for sign in (-1,1):
        def cord(coords,r,mat):
            s.sweep("thread",[C+V((sign*x,y,z))*.001 for x,y,z in coords],
                [(r*.001,r*.001)]*len(coords),mat,s.TORSO_W,top,hint=X,n=8)
        front=141 if female else 127
        cord([(41,-69,1520),(25,-112,1462),(9,-127,1430),(6,-front-9,1360)],4,"seam")
        for z,y in [(1412,front-5),(1396,front),(1380,front+4)]:
            cord([(-10,-y,z+6),(11,-y-5,z-5)],2,"linen")
    for side in ("L","R"):
        sh,el,wr,axis,u,f,cl = s.arm_joints(side)
        sg=1 if side=="L" else -1
        _,eh,wh,down=s.hanging_arm(side)
        def weights(point,cl=cl,u=u,f=f,sh=sh,eh=eh,sg=sg):
            elbow=.55*s.smooth((eh.z+.05-point.z)/.086)
            shoulder=s.smooth((sh.z+.08-point.z+(point.x-sh.x)*sg*.67)/.145)
            return {cl:1-shoulder,u:shoulder*(1-elbow),f:shoulder*elbow}
        slot=tag+"Arm_"+side
        # The shoulder slopes from the collar into the upper arm in the idle pose.
        def section(x,y,z,rx,ry,angle=0):
            return s.sring(C+V((sg*x,y,z))*.001,X*sg*math.cos(angle)-Z*math.sin(angle),Y,
                           rx*.001,ry*.001,n=20)
        rings=[section(165,9,1484,29,39,.32),section(183,11,1476,46,57,.29),
            section(199,16,1454,56,66,.21),section(210,18,1430,59,68,.10),
            section(217,21,1397,56,66,.05)]
        for t,r in [(.38,51),(.55,53),(.69,51),(.88,42),(1,42),(1.095,39)]:
            center=sh.lerp(eh,t)-X*sg*(.022*(1-t))
            rings.append(s.sring(center,X*sg,Y,r*.001,r*.00114,n=20))
        s.loft("shoulder",rings,"skin",weights,slot)
        if not female:
            rings=[section(135,4,1501,41,57,.22),section(172,9,1486,62,81,.24),
                section(201,14,1460,74,92,.19),section(218,19,1426,76,91,.12),
                section(232,24,1381,72,84,.05),section(238,26,1339,73,82,.01),
                section(239,26,1324,75,82,.01),section(240,26,1321,75,82,.01)]
            s.loft("sleeve",rings,"linen",weights,slot)
            s.loft("cuff",[section(239,26,h,77,84,.01) for h in (1339,1335,1325,1322)],"seam",weights,slot)
        path = [el-axis*.036,el,el.lerp(wr,.27),el.lerp(wr,.52),el.lerp(wr,.87),wr,wr+axis*.018]
        if not female:
            s.sweep("arm",path,[(r*.001,r*.00087) for r in (40,46,54,46,31,29,27)],
            "skin",s.chain([u,f,side+"_Hand"],zone=.052),"wrist_"+side,hint=Y)

# Separate fingers follow the same grip poses as the gloves.
for side in ("L","R"):
    w,kn,axis,across,palm = s.hand_frame(side)
    slot="palm_"+side
    hand=side+"_Hand"
    s.sweep("palm",[w-axis*.014,w,w.lerp(kn,.52),kn-axis*.01,kn],
        [(.028,.021),(.031,.023),(.044,.023),(.046,.018),(.041,.015)],"skin",hand,slot,hint=across)
    for finger,r in zip(("Thumb","Index","Mid","Ring","Pinky"),(.014,.011,.0115,.011,.0095)):
        bones=[side+"_"+finger+str(i) for i in (1,2,3)]
        a,b,c=[s.jr(name) for name in bones]
        tip=s.jr(bones[-1],True)
        path=[a.lerp(w,.25),a,a.lerp(b,.55),b,c,tip.lerp(c,.25),tip]
        radii=[(r*k,r*k) for k in (1.42,1.19,1.04,1,.92,.82,.55)]
        s.sweep(finger,path,radii,"skin",s.chain([hand]+bones,zone=.012,raw=True),slot,hint=palm,n=10)

def beard(long=False):
    """One closed strip runs from chin to sideburn to nape and back. The two return edges sit
    inside the head, so smoothing cannot open a skin-coloured crack in front of the ears."""
    sections = []
    for i in range(-48, 48):
        a = math.pi * i / 48
        angle = a - math.pi / 2
        deg = abs(math.degrees(a))
        front = max(0, math.cos(a))
        side = s.smooth((deg - 50) / 25)
        back = s.smooth((deg - 74) / 40)
        top = 1.648 + 0.034 * (1 - front) + 0.066 * side
        bottom = 1.58 + 0.043 * (1 - front ** 2) - back * (0.025 if long else 0.005)
        ripple = math.cos(14 * a) * 0.0025 + math.cos(8 * a) * 0.0015
        drop = (0.068 if long else 0.009) * front ** 5
        def surface(t, out):
            z = bottom + t * (top - bottom)
            p = s.head_point(z, angle, out)
            # Round the underside of the jaw and keep the longer locks out in front of the collar.
            p.y -= (0.038 if long else 0.016) * front ** 4 * (1 - t) ** 2
            p.z -= (drop + ripple * 0.85) * (1 - t) ** 3
            return p
        full = 0.011 + (0.012 if long else 0.007) * front ** 2 + ripple
        sections.append([surface(0, -0.009), surface(0, full * 0.68), surface(0.18, full),
            surface(0.42, full), surface(0.64, full * 0.84), surface(0.85, full * 0.68),
            surface(0.98, 0.005), surface(1, -0.005), surface(0.6, -0.016), surface(0.2, -0.018)])
    s.loft("beard_and_hair", sections, "hair", "Head", "body", loop=True)
    # Paired tapered lobes overlap under the nose, with the tips tucked into the beard.
    for sign in (-1, 1):
        profile = [(0.002, 0.109, 1.653), (0.016, 0.114, 1.654), (0.033, 0.11, 1.646),
            (0.048, 0.1, 1.634), (0.059, 0.09, 1.631 if long else 1.636)]
        s.sweep("moustache", [V((s.MID + sign * x, s.hc.y - y, z)) for x, y, z in profile],
            [(0.009, 0.009), (0.014, 0.013), (0.014, 0.012), (0.01, 0.009), (0.003, 0.003)],
            "hair", "Head", "body", n=10)



def crop_hair(receding=False):
    """Continuous cap with a shaped fringe. Also visible in skins without headgear."""
    rings = [[] for _ in range(7)]
    for i in range(-32, 32):
        a = math.pi * i / 32
        angle = a - math.pi / 2
        lock = math.cos(12 * a) + 0.65 * math.cos(7 * a)
        if receding:
            edge = 1.762 - 0.033 * s.smooth((abs(a) - 0.5) / 0.9)
        else:
            edge = 1.747 - 0.085 * s.smooth((abs(a) - 0.65) / 0.9) - 0.005 * lock
        for row, (z, r) in enumerate(((edge, -0.006), (edge, 0.004), (edge + 0.012, 0.009),
                ((edge + 1.8) * 0.5, 0.01), (1.797, 0.009), (1.811, 0.007))):
            rings[row].append(s.head_point(z, angle, r + lock * 0.001))
        rings[-1].append(V((s.MID + 0.032 * math.cos(angle), s.hc.y + 0.034 * math.sin(angle), 1.828)))
    s.loft("hair_cap", rings + [[V((s.MID, s.hc.y, 1.835))]], "hair", "Head", "body")


group("crop",crop_hair)
group("shortBeard",beard)
group("longBeard",lambda:beard(True))
for sign in (-1,1):
    for i in range(6):
        x=sign*(25+12*i)
        strand("waves",[(x//3+17,-24,131),(x,-73,124-i*6),(x+sign*24,-99,77-i*8),
            (sign*106,-38,46-i*15),(sign*108,7,-10-i*13)],[9,24,17,15,1])
    strand("knot",[(sign*72,-57,75),(sign*98,-38,32),(sign*91,-52,-44),(sign*106,-35,-101)],[9,15,12,1])
for i in range(6):
    strand("waves",[(24,-27,116),(35-i*10,-96,99),(-15-i*12,-107,70),(-44-i*9,-95,30+i*6)],
        [15,20,16,1])
s.column("bun",s.hc+Y*.093,[(1.749,.026,.027,.027),(1.77,.061,.061,.061),(1.82,.064,.057,.057),
    (1.859,.036,.038,.038)],"hair","Head","knot",top=1.868)
for i in range(7):
    a=(i-3)*.43
    strand("waves",[(0,42,105),(76*math.sin(a),80*math.cos(a),57),(98*math.sin(a),107*math.cos(a),-22),
        (105*math.sin(a),112*math.cos(a),-101),(113*math.sin(a),121*math.cos(a),-146+10*abs(i-3))],[10,36,32,28,2])

for i in range(10):
    sg=1 if i%2 else -1
    x=sg*(14+(i//2)*13)
    strand("knot",[(x*.42,16,124),(x*.77,-58,113),(sg*(57+i*2),-91,60-i*2),(sg*99,-16,14-i*3)],
        [13,23,17,1])
# A tied braid behind the shoulder.
for i in range(8):
    z=37-26*i
    x=55+5*i
    r=27-i
    for sg in (-1,1):
        strand("knot",[(x+sg*14,81,z+21),(x+sg*22,89,z),(x-sg*7,99,z-26)],[9,r,7])
s.column("shorts",C,[(.833,.172,.095,.102),(.89,.201,.117,.127),(.96,.202,.132,.138),
    (1.03,.168,.113,.117)],"seam",s.skirt_weights(),"baseLegs")
def leg():
    hp,kn,an = [s.j("L_"+b) for b in ("Thigh","Calf","Foot")]
    w=s.chain(["L_Thigh","L_Calf","L_Foot"],zone=.065)
    path=[hp.lerp(kn,t) for t in (.16,.35,.52,.79,.96,1)]+[kn.lerp(an,t) for t in (.15,.34,.54,.85,1,1.12)]
    s.sweep("leg",path,[(r*.001,r*.00106) for r in (91,91,89,70,60,58,55,67,55,36,39,36)],
        "skin",w,"baseLegs",hint=X)
    path=[hp.lerp(kn,t)-X*.026 for t in (-.07,.08,.34,.49,.52)]
    for mat,pts,r in [("seam",path,109),("hem",path[-2:],110)]:
        s.sweep("hem",pts,[(r*.001,.123)]*len(pts),mat,"L_Thigh","baseLegs",hint=X,cap=False,p=2.6)
    forward=s.j("L_ToeBase")-an
    forward.z=0
    forward.normalize()
    base=V((an.x,an.y,0))
    fw=s.chain(["L_Foot","L_ToeBase"],zone=.04)
    s.sweep("foot",[base+forward*d*.001+Z*h*.001 for d,h in [(-55,52),(-30,60),(0,72),(50,49),(113,31),(150,28)]],
        [(h*.001,r*.001) for h,r in [(28,25),(58,38),(77,40),(49,40),(30,51),(25,48)]],"skin",fw,"baseLegs",hint=Z)
    for i in range(5):
        c=base+forward*.137+V((-forward.y,forward.x,0))*(i-2)*.019+Z*.018
        s.sweep("toe",[c,c+forward*(.053-i*.006)],[(.019,.012),(.014,.011)],"skin",fw,"baseLegs",hint=Z,n=8)
s.mirrored_left(leg)

slots={}
for part in s.PARTS:
    o,w=part["o"],part["w"]
    for v in o.data.vertices:
        for b,val in ({w:1.} if isinstance(w,str) else w(v.co)).items():
            (o.vertex_groups.get(b) or o.vertex_groups.new(name=b)).add([v.index],val,"REPLACE")
    # Narrow folds along the grain and broad compression folds at the waist.
    if o.name.startswith(("cloth","hem","sleeve")):
        for v in o.data.vertices:
            p=v.co
            a=math.atan2(p.y-C.y,p.x-C.x)
            t=math.exp(-((p.z-1.11)/.137)**2)
            d=.002*math.sin(13*a+p.z*8)+.002*math.cos(19*a-p.z*4)
            d+=t*(.006*math.sin(p.z*92+4*math.sin(a*3))+.004*math.cos(a*11-p.z*31))
            p.x+=d*math.cos(a)
            p.y+=d*math.sin(a)
            p.z+=.003*math.sin(a*6+p.z*6)
    for face in o.data.polygons:
        face.use_smooth=True
    slots.setdefault(part["slot"],[]).append(o)
for slot,objects in slots.items():
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    o=objects[0]
    bpy.context.view_layer.objects.active=o
    if len(objects)>1:
        bpy.ops.object.join()
    o.name=slot
    o.data.name=slot
    # Bind-space coordinates keep the fabric grain stable while moving.
    uv=o.data.uv_layers.new(name="Tailoring")
    for loop in o.data.loops:
        p=o.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv=((p.x+.53*p.y)*3,(p.z+.28*p.y)*3)
    o.data.transform(s.arm.matrix_world.inverted())
    o.parent=s.arm
    o.matrix_world=s.arm.matrix_world.copy()
    o.modifiers.new("arm","ARMATURE").object=s.arm
    if "Arm_" in slot:
        s.bind_in(o,s.idle_pose())
bpy.ops.export_scene.gltf(filepath="models/avatar.glb",export_format="GLB",export_animations=False,export_all_influences=False)
