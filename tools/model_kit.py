"""Shapes, weathered paint and texture baking for the realistic units. Used by build_models.py."""
import bpy,bmesh,math,random,os
from mathutils import Matrix,Vector,Euler
# Model space: x right, y forward, z up. save() turns models round so that they face +Z in Godot.
OBJS=[]; CUR=['Body']; M={}; PARTS={}
def R(rot): return Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); OBJS.clear(); M.clear(); PARTS.clear(); part('Body'); random.seed(4)
def part(n,pivot=(0,0,0),parent=None):
    "pivot is where the game turns the part, in model space"
    CUR[0]=n; PARTS[n]=(Vector(pivot),parent)
def put(bm,mat,loc=(0,0,0),rot=(0,0,0),bev=.012,recalc=True):
    if recalc: bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.transform(Matrix.Translation(loc)@R(rot))
    me=bpy.data.meshes.new('m'); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth=True
    me.materials.append(M[mat])
    o=bpy.data.objects.new(CUR[0]+'_'+mat,me); bpy.context.collection.objects.link(o); o['part']=CUR[0]; OBJS.append(o)
    if bev and max(o.dimensions)>.3: # small pieces keep plain edges
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=1; b.limit_method='ANGLE'; b.angle_limit=math.radians(50)
    return o
def box(mat,size,loc,rot=(0,0,0),bev=.012,top=(1,1),shift=(0,0)):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts:
        u=v.co.z>0; v.co=Vector((v.co.x*size[0]*(top[0] if u else 1)+(shift[0] if u else 0),v.co.y*size[1]*(top[1] if u else 1)+(shift[1] if u else 0),v.co.z*size[2]))
    return put(bm,mat,loc,rot,min(bev,min(size)*.35))
AX={'z':(0,0,0),'y':(-90,0,0),'x':(0,90,0)}
def cyl(mat,r,l,loc,axis='z',r2=None,n=None,bev=0,rot=None):
    n=n or (9 if max(r,r2 or 0)<.09 else 12 if max(r,r2 or 0)<.2 else 18)
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=l)
    m=R(AX[axis]); 
    if rot: m=R(rot)@m
    bm.transform(m); return put(bm,mat,loc,(0,0,0),min(bev,l*.3,r*.3))
def side(mat,pts,w,loc=(0,0,0),bev=.015,rot=(0,0,0)):
    "polygon of (y,z) extruded over x, centred"
    bm=bmesh.new(); a=[bm.verts.new((-w/2,y,z)) for y,z in pts]; b=[bm.verts.new((w/2,y,z)) for y,z in pts]; ring(bm,a,b); return put(bm,mat,loc,rot,bev)
def ring(bm,a,b,caps=True):
    n=len(a)
    if caps: bm.faces.new(a); bm.faces.new(b)
    for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
def slab(mat,low,high,z0,z1,loc=(0,0,0),bev=.015,rot=(0,0,0)):
    "plan polygons (x,y) at two heights"
    bm=bmesh.new(); ring(bm,[bm.verts.new((x,y,z0)) for x,y in low],[bm.verts.new((x,y,z1)) for x,y in high]); return put(bm,mat,loc,rot,bev)
def loft(mat,secs,n=32,bev=0,e=2.6):
    "sections (y, half width, half height, z centre[, x])"
    bm=bmesh.new(); rs=[]
    for s in secs:
        y,w,h,zc=s[:4]; x=s[4] if len(s)>4 else 0; r=[]
        for i in range(n):
            a=2*math.pi*i/n; c,q=math.cos(a),math.sin(a)
            r.append(bm.verts.new((x+w*math.copysign(abs(c)**(2/e),c),y,zc+h*math.copysign(abs(q)**(2/e),q))))
        rs.append(r)
    for a,b in zip(rs,rs[1:]): ring(bm,a,b,False)
    bm.faces.new(rs[0]); bm.faces.new(rs[-1]); return put(bm,mat,bev=bev)
def tube(mat,pts,rad,n=12,flat=1.0):
    "swept tube; rad is one radius or a list"
    pts=[Vector(p) for p in pts]; rad=rad if isinstance(rad,(list,tuple)) else [rad]*len(pts); bm=bmesh.new(); rs=[]
    up=Vector((0,0,1)); t0=(pts[1]-pts[0]).normalized()
    s=t0.cross(up); s=s.normalized() if s.length>.1 else Vector((1,0,0))
    for i,p in enumerate(pts):
        t=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); s=(s-t*s.dot(t)).normalized(); q=t.cross(s)
        rs.append([bm.verts.new(p+(s*math.cos(2*math.pi*k/n)+q*math.sin(2*math.pi*k/n)*flat)*rad[i]) for k in range(n)])
    for a,b in zip(rs,rs[1:]): ring(bm,a,b,False)
    bm.faces.new(rs[0]); bm.faces.new(rs[-1]); return put(bm,mat,bev=0)
def ball(mat,r,loc,sc=(1,1,1),rot=(0,0,0),cut=None):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=12,v_segments=8,radius=r)
    if cut is not None: bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z<cut*r],context='VERTS')
    bm.transform(Matrix.Diagonal((*sc,1))); return put(bm,mat,loc,rot,0,recalc=cut is None)
def both(f):
    for k in (-1,1): f(k)
def spline(pts,n=8):
    pts=[Vector(p) for p in pts]; P=[pts[0]]+pts+[pts[-1]]; out=[]
    for i in range(1,len(P)-2):
        for j in range(n):
            t=j/n; a,b,c,d=P[i-1:i+3]; out.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return out+[pts[-1]]

# ---------- materials ----------
def lin(h): h=h.lstrip('#'); return tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
class N:
    def __init__(s,name):
        s.m=bpy.data.materials.new(name); s.m.use_nodes=True; s.t=s.m.node_tree; s.b=next(n for n in s.t.nodes if n.type=='BSDF_PRINCIPLED'); s.pos=s.n('ShaderNodeNewGeometry')
    def n(s,k,**p):
        x=s.t.nodes.new(k)
        for a,v in p.items(): setattr(x,a,v)
        return x
    def l(s,a,b):
        if hasattr(a,'node'): s.t.links.new(a,b)
        else: b.default_value=a
    def math(s,op,a,b=0.,clamp=False):
        x=s.n('ShaderNodeMath',operation=op,use_clamp=clamp); s.l(a,x.inputs[0]); s.l(b,x.inputs[1]); return x.outputs[0]
    def mix(s,f,a,b,mode='MIX'):
        x=s.n('ShaderNodeMix',data_type='RGBA',blend_type=mode); s.l(f,x.inputs[0]); s.l(a,x.inputs[6]); s.l(b,x.inputs[7]); return x.outputs[2]
    def rng(s,v,a,b,c=0.,d=1.):
        x=s.n('ShaderNodeMapRange'); s.l(v,x.inputs[0])
        for i,q in enumerate((a,b,c,d)): x.inputs[i+1].default_value=q
        return x.outputs[0]
    def noise(s,scale,detail=4,vec=None,sc=None,rough=.55):
        v=vec or s.pos.outputs['Position']
        if sc: q=s.n('ShaderNodeVectorMath',operation='MULTIPLY'); s.l(v,q.inputs[0]); q.inputs[1].default_value=sc; v=q.outputs[0]
        x=s.n('ShaderNodeTexNoise'); s.l(v,x.inputs['Vector']); x.inputs['Scale'].default_value=scale; x.inputs['Detail'].default_value=detail; x.inputs['Roughness'].default_value=rough; return x.outputs[0]
def surf(name,cols,camo='solid',wear=.3,dust=.3,rough=.6,metal=0.,bare='#6d6a64',dustc='#a98f69',scale=1.,bump=.12,grain=60,height=1.5,ao=.25,sheen=0):
    n=N(name); P=n.pos.outputs['Position']; c=lin(cols[0])
    if camo!='solid':
        v=P
        if camo=='digital': q=n.n('ShaderNodeVectorMath',operation='SNAP'); n.l(P,q.inputs[0]); g=.085/scale; q.inputs[1].default_value=(g,g,g); v=q.outputs[0]
        for i,col in enumerate(cols[1:]):
            o=n.n('ShaderNodeVectorMath',operation='ADD'); n.l(v,o.inputs[0]); o.inputs[1].default_value=(7.3*i+3,2.1*i+1,4.7*i)
            f=n.noise((.95 if camo=='blobs' else 1.5)*scale*(1+.35*i),2 if camo=='blobs' else 3,o.outputs[0]); t=.53+.035*i
            c=n.mix(n.rng(f,t-.006,t+.006) if camo=='blobs' else n.math('GREATER_THAN',f,t),c,lin(col))
    big=n.noise(1.7,5); c=n.mix(1.,c,n.mix(big,(.72,.72,.72,1),(1.22,1.2,1.16,1)),'MULTIPLY')
    nz=n.n('ShaderNodeSeparateXYZ'); n.l(n.pos.outputs['Normal'],nz.inputs[0]); z=n.n('ShaderNodeSeparateXYZ'); n.l(P,z.inputs[0])
    # rain streaks on upright faces
    st=n.rng(n.noise(5,3,sc=(3,3,.22)),.5,.75); st=n.math('MULTIPLY',st,n.rng(n.math('ABSOLUTE',nz.outputs[2]),.7,.2)); c=n.mix(n.math('MULTIPLY',st,.25+.5*wear),c,n.mix(.7,c,lin('#241d14')))
    # grime in corners
    a=n.n('ShaderNodeAmbientOcclusion'); a.samples=8; a.inputs['Distance'].default_value=ao
    g=n.math('MULTIPLY',n.rng(a.outputs['AO'],.85,.25),.45+.5*wear); c=n.mix(g,c,lin('#1d1812'))
    # worn edges
    bv=n.n('ShaderNodeBevel'); bv.samples=8; bv.inputs['Radius'].default_value=.018+.02*wear
    d=n.n('ShaderNodeVectorMath',operation='DOT_PRODUCT'); n.l(bv.outputs[0],d.inputs[0]); n.l(n.pos.outputs['True Normal'],d.inputs[1])
    e=n.rng(d.outputs['Value'],.995,.93); hl=n.math('MULTIPLY',e,.16+.2*wear); c=n.mix(hl,c,n.mix(.6,c,(.75,.72,.65,1)))
    ch=n.math('MULTIPLY',e,n.rng(n.noise(9,8,rough=.7),.62-.2*wear,.68-.2*wear)); sp=n.math('MULTIPLY',n.rng(n.noise(16,9,rough=.75),.745-.1*wear,.76-.1*wear),wear); ch=n.math('MAXIMUM',ch if wear>.05 else 0.,sp)
    c=n.mix(ch,c,lin(bare))
    # dust: low down, on flat tops
    dn=n.rng(n.noise(3.2,7,rough=.65),.3,.72); low=n.rng(z.outputs[2],height,0.05); up=n.math('MULTIPLY',n.rng(nz.outputs[2],.6,1.),.38)
    du=n.math('MULTIPLY',n.math('ADD',n.math('MULTIPLY',low,1.15),up),n.math('ADD',dn,.18)); du=n.math('MULTIPLY',du,min(1.25*dust,1.6),True)
    c=n.mix(du,c,lin(dustc))
    r=n.math('ADD',rough-.12,n.math('MULTIPLY',big,.24)); r=n.math('ADD',r,n.math('MULTIPLY',du,.35),True); r=n.math('SUBTRACT',r,n.math('MULTIPLY',ch,.15),True)
    mt=n.math('MULTIPLY',n.math('MAXIMUM',ch if not metal else 0.,metal),n.math('SUBTRACT',1.,du),True)
    n.l(c,n.b.inputs['Base Color']); n.l(r,n.b.inputs['Roughness']); n.l(mt,n.b.inputs['Metallic'])
    bp=n.n('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=.01; n.l(n.math('SUBTRACT',n.noise(grain,3),n.math('MULTIPLY',ch,.6)),bp.inputs['Height']); n.l(bp.outputs[0],n.b.inputs['Normal'])
    return n.m
def glass(name='glass',c='#10181c',r=.08):
    n=N(name); n.b.inputs['Base Color'].default_value=lin(c); n.b.inputs['Roughness'].default_value=r; n.b.inputs['Metallic'].default_value=0; n.b.inputs['Specular IOR Level'].default_value=.9
    return n.m
def materials(paint,camo='solid',wear=.3,dust=.3,cloth=None,ccamo='digital',tan='#7d7156'):
    k=dict(wear=wear,dust=dust)
    M['paint']=surf('paint',paint,camo,rough=.58,**k)
    M['team']=surf('team',['#808080'],rough=.5,wear=wear*.8,dust=dust*.55)
    M['metal']=surf('metal',['#3a3b3c'],rough=.45,metal=.75,wear=wear*.6,dust=dust,bare='#8b8780')
    M['dark']=surf('dark',['#1d1e1f'],rough=.55,wear=wear*.5,dust=dust*.7,bare='#6b6862')
    M['track']=surf('track',['#38322c'],rough=.6,metal=.45,wear=.6,dust=min(1,dust*1.25+.1),bare='#8d867a',height=1.6)
    M['rubber']=surf('rubber',['#1b1a19'],rough=.85,wear=0,dust=dust*1.15,height=1.4)
    M['canvas']=surf('canvas',[tan],rough=.92,wear=0,dust=dust*.6,bump=.5,grain=90)
    M['glass']=glass(); M['lens']=glass('lens','#3a1408',.05)
    M['lamp']=glass('lamp','#b9b5a5',.15)
    M['cloth']=surf('cloth',cloth or paint,ccamo,rough=.92,wear=0,dust=dust*.75,scale=5.5,bump=.55,grain=140,height=.55,ao=.08)
    M['gear']=surf('gear',[tan],rough=.9,wear=0,dust=dust*.5,bump=.6,grain=170,height=.5,ao=.05)
    M['boot']=surf('boot',['#5a4631'],rough=.85,wear=0,dust=dust,height=.25,ao=.05)
    M['skin']=surf('skin',['#a77a5c'],rough=.5,wear=0,dust=0,ao=.04,bump=.05)
    M['gun']=surf('gun',['#232425'],rough=.42,metal=.4,wear=.25,dust=dust*.2,ao=.05,bare='#77736b')

# ---------- sides ----------
SIDES={
 'usa':dict(paint=['#3f474c'],camo='solid',cloth=['#4a5359','#343b40','#5e686d'],tan='#3b4043'),
 'china':dict(paint=['#36452a','#1d2418','#4a3826'],camo='blobs',cloth=['#3d4a2c','#252c1c','#54482f'],tan='#33361f')}
def start(side):
    reset(); materials(wear=.5,dust=.14,**SIDES[side])

# ---------- baking ----------
AWAY=Vector((30,0,0)) # upgrade parts are baked apart, so they leave no shade on the body
def _collect():
    "one mesh of everything, with the part number on each face"
    dg=bpy.context.evaluated_depsgraph_get(); dg.update(); bm=bmesh.new(); mats=list(M.values()); names=list(PARTS); tag=bm.faces.layers.int.new('part')
    for o in OBJS:
        me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),depsgraph=dg); me.transform(o.matrix_world)
        if o['part'].startswith('Up_'): me.transform(Matrix.Translation(AWAY))
        k=mats.index(o.data.materials[0]); old=len(bm.faces); bm.from_mesh(me); bm.faces.ensure_lookup_table()
        for f in bm.faces[old:]: f.material_index=k; f[tag]=names.index(o['part'])
    me=bpy.data.meshes.new('all'); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    o=bpy.data.objects.new('all',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; o.select_set(True)
    return o,mats,names
def save(name,out,scale,size,limit):
    o,mats,names=_collect(); me=o.data; me.calc_loop_triangles(); tri=len(me.loop_triangles)
    if tri>limit: raise SystemExit(f'{name}: {tri} triangles, the limit is {limit}')
    me.set_sharp_from_angle(angle=math.radians(44)); team=mats.index(M['team'])
    uv=me.uv_layers.new(name='UVMap')
    for p in me.polygons: p.select=p.material_index!=team
    bpy.context.tool_settings.mesh_select_mode=(False,False,True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.002); bpy.ops.object.mode_set(mode='OBJECT')
    uv=me.uv_layers[0].data
    for p in me.polygons:
        if p.material_index==team:
            for l in p.loop_indices: uv[l].uv=(0,0)
    sc=bpy.context.scene; sc.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences
    pr.compute_device_type='OPTIX'; pr.get_devices()
    for d in pr.devices: d.use=d.type=='OPTIX'
    sc.cycles.device='GPU'; sc.cycles.samples=16; sc.cycles.use_denoising=False; sc.render.bake.margin=4
    def bake(kind,data):
        i=bpy.data.images.new(name+'_'+kind,size,size,is_data=data)
        for m in mats:
            nt=m.node_tree; n=nt.nodes.get('BK') or nt.nodes.new('ShaderNodeTexImage'); n.name='BK'; n.image=i; nt.nodes.active=n
        bpy.ops.object.bake(type='NORMAL' if kind=='nrm' else 'EMIT'); i.pack(); return i
    img={'nrm':bake('nrm',True)}; glow=[]
    for m in mats:
        nt=m.node_tree; b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'); end=next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL')
        em=nt.nodes.new('ShaderNodeEmission'); cc=nt.nodes.new('ShaderNodeCombineColor'); cc.inputs[0].default_value=1
        for s,d in ((b.inputs['Roughness'],cc.inputs[1]),(b.inputs['Metallic'],cc.inputs[2]),(b.inputs['Base Color'],em.inputs[0])):
            if s.is_linked: nt.links.new(s.links[0].from_socket,d)
            else: d.default_value=s.default_value
        nt.links.new(em.outputs[0],end.inputs[0]); glow.append((nt,em,cc))
    img['col']=bake('col',False)
    for nt,em,cc in glow: nt.links.new(cc.outputs[0],em.inputs[0])
    img['orm']=bake('orm',True)
    n=N('Baked'); tx={}
    for k,i in img.items(): tx[k]=n.n('ShaderNodeTexImage'); tx[k].image=i
    s=n.n('ShaderNodeSeparateColor'); nm=n.n('ShaderNodeNormalMap')
    for a,b in ((tx['col'].outputs[0],n.b.inputs['Base Color']),(tx['orm'].outputs[0],s.inputs[0]),(s.outputs[1],n.b.inputs['Roughness']),(s.outputs[2],n.b.inputs['Metallic']),(tx['nrm'].outputs[0],nm.inputs['Color']),(nm.outputs[0],n.b.inputs['Normal'])): n.t.links.new(a,b)
    flat=bpy.data.materials.new('Team'); flat.use_nodes=True
    turn=Matrix.Rotation(math.pi,4,'Z')@Matrix.Scale(scale,4); made={}
    for k,p in enumerate(names):
        bm=bmesh.new(); bm.from_mesh(me); tag=bm.faces.layers.int['part']
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if f[tag]!=k],context='FACES')
        used=sorted({f.material_index==team for f in bm.faces})
        for f in bm.faces: f.material_index=used.index(f.material_index==team)
        bm.faces.layers.int.remove(tag); pivot,parent=PARTS[p]
        bm.transform(turn@Matrix.Translation(-pivot-(AWAY if p.startswith('Up_') else Vector())))
        q=bpy.data.meshes.new(p); bm.to_mesh(q); bm.free()
        for t in used: q.materials.append(flat if t else n.m)
        made[p]=bpy.data.objects.new(p,q); bpy.context.collection.objects.link(made[p])
        made[p].location=turn@(pivot-(PARTS[parent][0] if parent else Vector()))
        if parent: made[p].parent=made[parent]
    bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out,name+'.glb'),export_format='GLB',export_image_format='JPEG',export_image_quality=88)
    print('MODEL',name,tri,'triangles')
