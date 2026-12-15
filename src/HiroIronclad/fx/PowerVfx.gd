# Appended to the ordinary effect primitives for the power renderer only.
# All paths are in the actual mixed Spine pose's local screen units, y down.
const VERMILION=Color("#fa2b48")
const GILT=Color("#ffd18a")
const AMBER=Color("#ff8939")
const PLUM=Color("#50153c")
const AUBERGINE=Color("#200e28")
const VIOLET=Color("#935ed7")
const MILK=Color("#fff3ea")
const LAPIS=Color("#24567e")
const TEAL=Color("#58e6d8")
var plane:String
var brow:Vector2
var mantle_pin:Vector2
var at_enemy:Vector2
var at_base:Vector2
var ui_point:Vector2
var anchor_fixed:bool=false
var refresh_at:float=-2.
var echo_count:int=0
var transition:bool=false
var style:float=1.
func configure_power(actor:Node2D,key:String,layer:String,form:String,speed:float,moment:float,finish:float,plus:bool,receiver:Control,step:int):
    configure(actor,key,key,step,form,speed,false,Vector2.ZERO,Vector2.ZERO,0.,false)
    power_visual=true
    plane=layer
    upgraded=plus
    victim=receiver
    cue=moment
    life=finish
    units=step
    style=1.06 if plus else 1.
    edge=GILT if plus or form=="strength" else Color("#f598c2") if form=="witch" else PALE
    var k=key.trim_prefix("power_")
    if k in ["inferno","inflame","pyre"]:tint=AMBER if k=="pyre" else BLAZE
    if k in ["glass","anchor","stone"]:tint=SKY if k!="stone" else Color("#e4a07a")
    if k in ["embrace","crown","crown_reveal"]:tint=VIOLET if k=="embrace" else ROSE
    if k=="juggle":tint=GOLD
func accent(step:int)->bool:
    if clock>life*.69:return false
    refresh_at=clock
    units=maxi(units,step)
    echo_count=mini(3,echo_count+1)
    return true
# The Spine binding allocates and connects a native handle on find_bone.
# Keep handles only for the lifetime of this node, and read fresh transforms.
# No cached TrackEntry can outlive its animation. Echoes are stopped by the
# owning C# context, and do not need any track or animation wrappers.
var tracked_skeleton:Object
var tracked_bones:Dictionary={}
func marker(key:String,at:Vector2=Vector2.ZERO)->Vector2:
    var b: Object=tracked_bones.get(key)
    if not is_instance_valid(b):
        b=tracked_skeleton.call("find_bone",key)
        if not b:return Vector2.ZERO
        tracked_bones[key]=b
    var tr:Transform2D=b.call("get_global_transform")
    return to_local(tr*at)
func _exit_tree():
    tracked_bones.clear()
    tracked_skeleton=null
func read_power_pose():
    if not is_instance_valid(hero) or not hero.is_inside_tree():return
    var sk: Object=hero.call("get_skeleton")
    if not sk:return
    if tracked_skeleton!=sk:
        tracked_bones.clear()
        tracked_skeleton=sk
    var now:float=clock
    var cast:bool=plane!="echo"
    if cast:
        var state=hero.call("get_animation_state")
        if not state:return
        var tr=state.call("get_current",0)
        if not tr:return
        var anim=tr.call("get_animation")
        var active:String=anim.call("get_name") if anim else ""
        now=tr.call("get_track_time")
        if active in ["die","relaxed_loop"]:
            visible_after=maxf(.001,clock)
            life=minf(life,clock+.06)
            return
        transition=(art=="power_crown" and active=="witch_transform")
        if not transition and (not active.ends_with("_"+phase) or (last_time>0. and now<last_time-.012)):
            if clock>.04:
                visible_after=clock
                life=minf(life,clock+.085)
            return
    global_transform=hero.global_transform.scaled_local(Vector2.ONE/NATIVE)
    body=marker("pelvis")
    if cast:
        heel=marker("front_foot")
        palm=marker("free_hand",Vector2(-55,-24))
        bloom=marker("free_hand",Vector2(-98,-46))
    if cast or art=="crown":
        eyes=marker("eye_attachment")
    if cast or art in ["juggle","juggle_pip","crown","crown_reveal"]:
        brow=marker("head",Vector2(2,-218))
    if cast or art=="rupture":
        chest=marker("torso",Vector2(8,-155))
    if cast or art=="inflame":
        shoulder=marker("sword_upper",Vector2(-12,-6))
    if cast or art in ["mantle","pyre"]:
        mantle_pin=marker("free_cast_shoulder",Vector2(21,5))
    if cast or art in ["inferno","stone","stampede","crown_reveal"]:
        ground=marker("root",Vector2(0,-15))
    if cast or art in ["inflame","rupture"]:
        grip=marker("sword",Vector2(74,16))
    if not anchor_fixed:
        ui_point=body+Vector2(95,119)
        if art=="pyre":ui_point=body+Vector2(-65,114)
        if art=="glass":ui_point=body+Vector2(112,99)
        at_enemy=body+Vector2(158,-9)
        at_base=ground+Vector2(158,0)
    if is_instance_valid(victim) and victim.is_inside_tree() and victim.is_visible_in_tree():
        var r=victim.get_global_rect()
        var pos=r.get_center()
        if art in ["vicious","cruelty","inferno","stampede"]:
            at_enemy=to_local(pos)
            at_base=to_local(Vector2(pos.x,r.end.y))
        else:
            # A card and the energy counter may be drawn in a separate canvas.
            var screen_pt=victim.get_global_transform_with_canvas()*(victim.size*.5)
            var q=get_global_transform_with_canvas().affine_inverse()*screen_pt
            if q.is_finite() and q.y>body.y+24. and q.y<660. and absf(q.x)<2100.:ui_point=q
    anchor_fixed=true
    last_time=now

# Double-edged calligraphic silk, tapered at both ends. Width and twist vary
# along a cubic so the outside of a moving fold catches the highlight.
func silk(p0:Vector2,p1:Vector2,p2:Vector2,p3:Vector2,w:float,c:Color,hi:Color,a:float,twist:float=0.,shine:float=.8,steps:int=18):
    if a<.008 or w<.1:return
    var lx=p0
    var rx=p0
    var before=0.
    for j in range(1,steps+1):
        var s=j/float(steps)
        var p=p0.bezier_interpolate(p1,p2,p3,s)
        var normal=p0.bezier_derivative(p1,p2,p3,s).normalized().orthogonal()
        var f=sin(PI*s)
        var side=normal*w*(.75+.25*cos(s*TAU+twist))*pow(maxf(0.,f),.77)
        var l=p+side
        var rr=p-side
        var z=a*smoothstep(0.,.1,s)*(1.-smoothstep(.8,1.,s))
        var mid=c.lerp(hi,.11+.12*sin(twist+5.8*s))
        strip(lx,rx,rr,l,fade(c,before*.7),fade(mid,before),fade(mid,z),fade(c,z*.68))
        if j>1:
            draw_line(rx,rr,fade(hi,z*shine),maxf(.8,w*.10),true)
            if w>5.:draw_line(lx,l,fade(edge,z*.52),.88,true)
        lx=l
        rx=rr
        before=z

func starflower(pos:Vector2,r:float,theta:float,a:float,c:Color,full:bool=true):
    if r<1. or a<.01:return
    glow(pos,Vector2.ONE*r*1.3,c,.44*a)
    for j in 6:
        var ang=theta+j*PI/3.
        var x=along(ang)*r
        var y=x.orthogonal()
        var n=pos+x*.12
        var end=pos+x+y*.071
        var m=pos+x*.48-y*.064
        var l=pos+x*.52+y*.22
        var rr=pos+x*.53-y*.23
        poly([n,l,end,m],fade(c,a*.93))
        poly([n,m,end,rr],fade(c.lerp(INK,.61),.95*a))
        ward_line([n,l,end,rr],fade(edge,.67*a),1.)
        if full:
            draw_line(n,m,fade(GILT,a*.8),.99,true)
            var fleck=pos+x*.58+y*.31
            draw_line(pos,fleck,fade(GILT,a*.73),1.,true)
            draw_circle(fleck,maxf(1.,r*.042),fade(LIGHT,.89*a),true,-1.,true)
    star(pos,r*.46,theta,a,GILT)
func motes(p:Vector2,r:Vector2,t:float,n:int,a:float,c:Color,wind:float=0.):
    for i in n:
        var q=nrand(i+3.)
        var h=unit((t-.21*nrand(i+17.5))/.75)
        if h<=0. or h>=1.:continue
        var phi=TAU*q
        var k=p+Vector2((q-.5)*2.*r.x+h*wind+sin(phi+7.*h)*10.,-h*r.y*(.56+.51*nrand(i+.7)))
        var e=sin(PI*h)*a
        if i%3==0:petal(k,3.+3.*nrand(i),phi+h*6.,e,c)
        else:
            diamond(k,4.+3.*q,1.1,1.49+q*.42,fade(c,.93*e))
            glow(k,Vector2(6,9),c,.72*e)
func aureole(p:Vector2,r:float,a:float,offset:float,c:Color):
    if r<2. or a<.008:return
    ring(p,r,1.,0.,TAU,fade(c,.49*a),1.3)
    ring(p,r*.94,1.,0.,TAU,fade(c,.35*a),1.)
    for i in 12:
        var q=offset+i*TAU/12.
        var v=along(q)
        var pos=p+v*r
        ring(p,r*1.028,1.,q+.044,.43,fade(c,a*.81),1.8)
        var s=1. if i%3==0 else .56
        diamond(pos,r*.185*s,r*.032*s,q,fade(c,a))
        diamond(pos,r*.135*s,r*.016*s,q,fade(MILK,a*.94))
        var m=p+along(q+.255)*r
        draw_circle(m,1.8,fade(LIGHT,a*.92),true,-1.,true)
        if i%3==0:star(pos,r*.126,q,.85*a,GILT)


# Five flowing panels with a bias-cut hem and a moving band of embroidery.
# The near edge follows the collar. The outer edge lags the turn of the torso.
func cape(t:float,a:float,short:bool):
    var sweep=out(clock/(.23 if short else .36))
    var gather=smoothstep(.35,.97,t)
    var z=sweep*(1.-gather*.67)
    var p=shoulder.lerp(mantle_pin,.35)+Vector2(-12.,-8.)
    var size=(.69 if short else 1.)*z
    if size<.025:return
    var hems:Array=[]
    for j in 6:
        var u=j*.2
        var h=sin(1.1+u*5.-t*7.)
        var q=p+Vector2(-245.+u*312.,83.+145.*sin(.7+u*2.16)-75.*(1.-u)+18.*h)*size
        q.y-=54.*sin(t*5.+u)*size
        hems.append(q)
    for j in 5:
        var hot=Color("#ba133f") if j%2==0 else Color("#6f0c30")
        var prev_l=p
        var prev_r=p
        var u=j*.2
        var origin=p+Vector2(61.*(u-.4),-9.*u)
        var left=hems[j]
        var right=hems[j+1]
        for i in range(1,13):
            var v=i/12.
            var bias=Vector2(-47.*sin(4.*t+u*2.-v*3.),-43.+u*38.)*sin(PI*v)*size
            var l=origin.lerp(left,v)+bias
            var rr=(origin+Vector2(12.2,-1.8)).lerp(right,v)+bias+Vector2(0,9.*sin(PI*v))
            var c=hot.lerp(WINE,.3+.26*sin(6.*v-13.*t))
            strip(prev_l,prev_r,rr,l,fade(INK,.93*a),fade(c,.97*a),fade(c,.97*a),fade(INK.lerp(hot,.18),a))
            if i>2:
                draw_line(prev_r,rr,fade(ROSE,.56*a),1.25,true)
                if j==0:draw_line(prev_l,l,fade(GILT,a),1.65,true)
            if i==11:draw_line(l,rr,fade(GOLD,.82*a),1.22,true)
            prev_l=l
            prev_r=rr
        draw_line(left,right,fade(GILT,.91*a),1.55,true)
        if size>.3:
            var knot=left.lerp(right,.5)
            diamond(knot,6.*size,3.7*size,1.57,fade(GILT,a))
            star(left,10.*size,0.,.8*a)
    motes(hems[0],Vector2(42.,132.),t,10,a,ROSE,-47.)
func shadow_fan(t:float,a:float):
    var unfold=smoothstep(.008,.21,t)*(1.-.59*smoothstep(.24,.6,t))
    var base=body+Vector2(0,-35)
    for side in [-1.,1.]:
        for j in range(6,-1,-1):
            var f=j/6.
            var end=base+Vector2(side*(104.+108.*unfold+32.*sin(4.*t+f)),-211.+271.*f+38.*sin(5.*t-2.*f))*unfold
            var mid=base+Vector2(side*(93.+101.*unfold),76.-83.*(1.-f))
            var high=base+Vector2(side*(137.+82.*unfold),-103.+179.*f)
            silk(base,mid,high,end,25.-f*10.,AUBERGINE,ROSE if j%2==1 else IRIS,a,5.*t+j,.86)
            var tip_pt=base.bezier_interpolate(mid,high,end,.84)
            star(tip_pt,(6.+3.*f)*unfold,.4,a*.87,IRIS)
    aureole(chest,147.*unfold,.72*a,-.6+t,IRIS)
# A narrow moving crest drags the smaller tongues behind it. Vertex
# colours fade both edges. The offset depends on time, never gameplay RNG.
func fire_wisp(p:Vector2,width:float,height:float,t:float,seed:float,lean:float,a:float,hot:bool=false):
    if width<.22 or height<1. or a<.012:return
    var count=16 if height>70. else 10
    var core=Color("#fff5ca") if hot else Color("#ffc149")
    var edge_col=Color("#ff822d") if hot else Color("#ef1845")
    var tip_col=Color("#fff6a5") if hot else Color("#fc4b33")
    var prev=[]
    var prior=[]
    for j in count+1:
        var u=float(j)/count
        var bend=sin(u*8.7-11.6*t+seed)*.81+sin(u*13.1-t*16.3+seed*2.)*.31
        var center=p+Vector2(width*(lean*u*u+bend*u*.95),-height*u)
        var r=width*pow(maxf(.0004,1.-u),.88)*(.63+.52*sin(u*PI))*(1.+.21*sin(u*12.6-16.*t+seed))
        var mid=center+Vector2(r*.22*sin(7.*u+2.*seed-t*10.),0.)
        var pts=[center-Vector2(r,0.),mid,center+Vector2(r,0.)]
        var alpha=a*(.55+.45*smoothstep(0.,.11,u))*(1.-smoothstep(.48,1.,u))
        var side=fade(edge_col,alpha*(.31 if hot else .24))
        var here=[side,fade(core.lerp(tip_col,u*.91),alpha),side]
        if j:
            for k in 2:strip(prev[k],prev[k+1],pts[k+1],pts[k],prior[k],prior[k+1],here[k+1],here[k])
        prev=pts
        prior=here
func ember_cluster(p:Vector2,r:float,ht:float,t:float,j:float,lean:float,a:float):
    if ht<1. or r<.3:return
    var h=ht*(.90+.14*sin(t*16.2+j*1.8))
    glow(p+Vector2(0.,-h*.21),Vector2(r*2.1,h*.69),BLAZE,a*.59)
    fire_wisp(p,r*1.33,h,t,j,lean,a)
    var q=p+Vector2(r*.52,-h*.1)
    fire_wisp(q,r*.62,h*(.46+.26*nrand(j+.31)),t+.173,j+2.1,lean+1.1,.87*a)
    var pt=p+Vector2(-r*.27,-h*.022)
    fire_wisp(pt,r*.72,h*.7,t+.03,j,lean*1.26,a,true)
    fire_wisp(p+Vector2(r*.12,0.),r*.27,h*.39,t+.05,j+.2,lean,a,true)
    glow(p+Vector2(0.,-h*.12),Vector2(r*1.14,h*.32),GILT,a*.64)
    for k in 2:
        var f=fposmod(t*1.42+nrand(j+float(k)*2.3),1.)
        var s=f*(1.-f)*4.
        var pos=p+Vector2(r*(f*lean+sin(7.*f+j+4.*k)*.8),-h*(.3+f*.78))
        var b=Vector2(r*(.17+lean*.13),-ht*(.035+.052*nrand(j+3.4)))*s
        draw_line(pos,pos+b,fade(GILT,s*a),1.8,true)
func sun_arch(t:float,a:float):
    var d=unit((clock-.08)/.42)
    var r=out(d)*style
    var p=ground+Vector2(0,-23)
    sigil(p,153.*r,.112,-.29+t*.91,a*.96,AMBER)
    for j in range(-4,5):
        var h=unit((d-.055*absf(j))/.76)
        var v=(1.-smoothstep(.53,1.,t))*out(h)
        var q=p+Vector2(j*37.*r,7.*cos(float(j)))
        var ht=(177.+46.*sin(j*2.34)+33.*cos(21.*t+j))*(1.39-absf(j)*.11)*v
        var width=(29.+13.*nrand(j+.6))*r
        ember_cluster(q,width,ht,t*1.14,j*1.67,-.48+j*.18,a)
    glow(p-Vector2(0,9),Vector2(185.,44.),BLAZE,a*.66)
    motes(p,Vector2(159,343),t,31,a,GOLD,-23.)
func stone_shard(p:Vector2,r:float,h:float,ang:float,a:float,lava:float):
    if h<1. or r<1.:return
    var x=along(ang)*r
    var y=along(ang-PI*.5)*h
    var v=[p-x*.66,p-x+y*.74,p-x*.22+y,p+x*.64+y*.92,p+x+y*.66,p+x*.8]
    var apex=p+x*.29+y*.69
    for i in 5:
        var col=[Color("#361d30"),Color("#855163"),Color("#bc806b"),Color("#43212a"),Color("#201728")][i]
        poly([v[i],v[i+1],apex],fade(col,.96*a))
    poly([v[0],apex,v[5]],fade(INK,.97*a))
    ward_line(v+[v[0]],fade(AMBER,a*.92),1.48)
    ward_line([v[2],apex,p+y*.51-x*.23,p+y*.24+x*.17,v[0]],fade(GOLD,a*lava),2.15)
    draw_line(apex,v[4],fade(ROSE,a*.8),1.9,true)
    glow(apex,Vector2(17.,21.),AMBER,.71*a*lava)
func basalt(t:float,a:float):
    var v=out((clock-.083)/.244)
    var k=v*(1.-smoothstep(.6,1.,t))
    for j in range(-3,4):
        var q=ground+Vector2(42.*j,-4.)
        var size=(189.+39.*sin(2.9*j+1.1))*k
        stone_shard(q,33.*k,size,j*.12,a,1.-.6*t)
        for i in 2:
            var s=unit((clock-.11-.061*i)/.51)
            var d=Vector2(31.*sin(j+i*8.),-size-54.*sine(s))
            diamond(q+d,9.*sine(s),5.*sine(s),j+t*7.,fade(GILT if i==1 else ROSE,a*.9))
    motes(ground,Vector2(143,206),t,18,a,AMBER)
func raised_wall(t:float,a:float):
    var z=out(clock/.236)*(1.-.36*smoothstep(.58,1.,t))
    var p=chest+Vector2(13.,29.)
    for i in 7:
        var v=(i-3)/3.
        var h=z*(148.-38.*absf(v))
        var base=p+Vector2(v*141.,62.)
        var u=Vector2(0,-h)
        var x=Vector2(19.,0.)
        var pts=[base-x,base-x+u*1.23,base+u*1.41,base+x+u*1.23,base+x,base-u*.17]
        if h>3.:
            poly(pts,fade(LAPIS,a*.42))
            ward_line(pts+[pts[0]],fade(SKY,a*.86),1.7)
            quartz(base+u*.94,7.*z,19.*z,0.,a,GILT)
    aureole(p,133.*z,a*.68,-.18+t*.48,SKY)
func power_back(t:float,a:float):
    match art:
        "power_mantle":cape(t,a,false)
        "power_embrace":shadow_fan(t,a)
        "power_inferno":sun_arch(t,a)
        "power_anchor":raised_wall(t,a)
        "power_bastion":bastion_raised(t,a)
        "power_stone":basalt(t,a)
        "power_inflame":
            for side in [-1.,1.]:
                var z=out((clock-.047)/.22)*(1.-smoothstep(.5,1.,t))
                var p=ground+Vector2(side*64.,-39.)
                fire_wisp(p,22.*z,188.*z,t,side,side*1.61,a*.57)
                fire_wisp(p+Vector2(side*18.,-21.),8.*z,103.*z,t,side*2.,side*2.,a*.51,true)
            motes(ground-Vector2(0,26),Vector2(94.,259.),t,20,a,GOLD,12.)
        "power_crown":
            var z=out(clock/.28)
            aureole(chest+Vector2(0,-30),145.*z,a,t*.71,GILT)
            aureole(chest+Vector2(0,-30),116.*z,a*.9,-t*.59,ROSE)
            for i in 9:
                var q=i*TAU/9.+.86*t
                var e=along(q)
                var p=chest+Vector2(0,-30)
                silk(p,p+e*87.*z,p+along(q-.4)*132.*z,p+e*186.*z,17.*z,WINE,ROSE,.84*a,t*3.,.91,11)


# Hero foreground. Most features occupy the silhouette edge, leaving the face clear.
func coronet(p:Vector2,r:float,a:float,theta:float):
    if a<.01 or r<1.:return
    ring(p,r,.17,theta,TAU,fade(GILT,a),2.1)
    ring(p+Vector2(0,5),r*.87,.165,theta,TAU,fade(ROSE,a*.8),1.6)
    for j in 9:
        var q=TAU*j/9.+theta
        var v=along(q)
        var k=p+v*Vector2(r,.17*r)
        var h=(.38+.17*sin(q*3.+.71))*r
        var s=Vector2(r*.126,0.)
        var top=k+Vector2(v.x*.14*r,-h)
        var g=a*(.79+.19*v.y)
        poly([k-s,k+Vector2(0,5.),k+s,top],fade(WINE,.78*g))
        ward_line([k-s,top,k+s],fade(GILT,g),1.45)
        quartz(top,3.2,6.5,.18*v.x,g,ROSE)
        if j%3==0:star(top,r*.19,.2,g)
    glow(p,Vector2(1.3,.31)*r,GOLD,a*.46)
func rift(p:Vector2,r:float,a:float,u:float,n:int):
    if r<1.:return
    for j in n:
        var rot=j*TAU/n+.38
        var x=along(rot)*r
        var y=x.orthogonal()
        var pts=[p,p+x*.27+y*.068,p+x*.42-y*.046,p+x*.64+y*.093,p+x*(.9+.26*nrand(j))]
        var col=ROSE if j%2 else PALE
        ward_line(pts,fade(WINE,.93*a),4.5)
        ward_line(pts,fade(col,a),1.55)
        ward_line([pts[2],p+x*.53-y*.24,p+x*.77-y*.27],fade(col,a*.76),1.14)
        diamond(pts[4],4.7*sine(u),1.6,rot,fade(GILT,a))
func red_iris(p:Vector2,z:float,a:float,u:float):
    var x=Vector2(59.,-9.)*z
    var y=x.orthogonal()*.49
    for s in [-1.,1.]:
        silk(p-x,p-x*.29+y*s,p+x*.18+y*s,p+x,4.*z,INK,ROSE,a,s,.97)
    ring(p,17.*z,1.,0.,TAU,fade(VERMILION,.86*a),1.8)
    diamond(p,21.*z,7.*z,1.415,fade(WINE,.94*a))
    diamond(p,17.*z,2.8*z,1.415,fade(GILT,a))
    glow(p,Vector2(45.,22.)*z,RUBY,.53*a)
    star(p+Vector2(3.,-5.)*z,12.*z,u*.18,a)
func clasp(p:Vector2,z:float,a:float,u:float,iron:bool):
    if z<.025:return
    var c=GILT if iron else TEAL
    for sg in [-1.,1.]:
        var x=sg*(66.-44.*out(u))*z
        var k=p+Vector2(x,0.)
        var v=Vector2(24.*z*sg,0.)
        var h=Vector2(0.,62.*z)
        var shape=[k-v-h*.84,k+v-h*1.19,k+v*1.27+h*.21,k-v+h]
        poly(shape,fade(INK if iron else LAPIS,.48*a))
        ward_line(shape+[shape[0]],fade(c,a),2.*z)
        draw_line(k-v-h*.55,k+v*.84-h*.74,fade(MILK,.91*a),1.4,true)
        diamond(k,18.*z,5.*z,1.6,fade(edge,a))
    quartz(p,11.*z,26.*z,.0,a,GILT)
    star(p,32.*sine(u)*z,.19,.95*a,MILK)
func lantern(k:Vector2,z:float,a:float,u:float):
    if z<.025:return
    var p=k+Vector2(0.,6.*sin(8.*u))
    glow(p,Vector2(56.,71.)*z,AMBER,a*.87)
    for s in [-1.,1.]:
        var q=Vector2(s*26.,0.)*z
        var h=Vector2(0.,45.)*z
        var outline=[p-h,p-h*.48+q,p+h*.58+q*.83,p+h,p+h*.57+q*.6,p-h*.47+q*.73,p-h]
        ward_line(outline,fade(GILT,a),1.65)
        diamond(p+q*.99,10.*z,3.*z,1.57,fade(GILT,a))
        quartz(p+q-h*.47,3.7*z,7.*z,.07*s,a,ROSE)
    ring(p+Vector2(0,24)*z,24.*z,.22,0.,TAU,fade(AMBER,a),1.7)
    ring(p-Vector2(0,22)*z,25.*z,.22,0.,TAU,fade(GILT,a),1.7)
    var base=p+Vector2(0,18)*z
    flame(base,16.*z,51.*z,u,0.,BLAZE,a)
    flame(base,9.*z,33.*z,u,0.,MILK,a)
    star(base,14.*z,0.,a)
    star(p-Vector2(0.,45.)*z,13.*z,.1,a,GILT)


func draw_invocation(t:float,a:float):
    var v=unit((clock-cue)/maxf(.1,life-cue))
    var z=out(clock/(cue+.025))*style
    var p=unit(clock/cue)
    match art:
        "power_bastion":
            var point=chest+Vector2(59.,36.)
            guard_plate(point,.98*z,a,t,true)
            starflower(point,20.*z,t*.72,a,ROSE,true)
            for i in [-1,1]:
                var f=point+Vector2(97.*i,-84.*z)
                comet(point,point+Vector2(93.*i,38.),f,p,3.4,SKY,a)
                star(f,15.*pulse,.31,a,LIGHT)
        "power_vicious":
            var pos=palm.lerp(bloom,.64)+Vector2(48.+37.*out(v),-12.+v*14.)
            var reach=pos+Vector2(81.,-43.)
            var s=clock*2.32
            starflower(pos,(20.+12.*pulse)*z,s,a,RUBY)
            ring(pos,41.*z,.98,s,4.88,fade(GILT,.86*a),1.3)
            ring(pos,45.*z,.98,s+1.,3.94,fade(ROSE,.83*a),2.1)
            for j in 5:
                var u=unit((v-.047*j)/.68)
                var end=reach+Vector2(j*15.,(j-1.)*28.)
                var k=arc_path(pos,pos+Vector2(76.,-91.+35.*j),end,out(u))
                petal(k,10.*sine(u),s+1.3*j+u*4.4,a,VERMILION)
            star(eyes,24.*pulse,-.09,a,PALE)
            spray(pos,v,13,75.,a,GILT,53.)
        "power_rupture":
            var pos=chest+Vector2(1.,16.)
            var r=33.*z*(1.-.52*out(v))
            glow(pos,Vector2(55.,62.),RUBY,.76*a)
            starflower(pos,r,-.4+t*.6,a,WINE)
            rift(pos,55.*out(v*3.5),a*(1.-.69*v),v,7)
            for s in [-1.,1.]:
                var k=pos+Vector2(s*118.,50.-128.*out(v))
                silk(pos,pos+Vector2(s*31.,-46.),k+Vector2(s*17.,82.),k,5.*z*maxf(.01,sine(v)),WINE,ROSE,a,t*6.)
            star(pos,39.*pulse,-.63,a)
            spray(pos,v,17,101.,a,ROSE)
        "power_inferno":
            var pos=ground+Vector2(0.,-26.)
            var rise=out((clock-.12)/.39)
            for j in 3:
                var q=pos+Vector2(-147.+26.*j,-53.*rise-27.*j)
                silk(q,q+Vector2(47.,79.-19.*j),pos+Vector2(162.,43.-37.*j),pos+Vector2(146.-15.*j,-23.-(89.+45.*j)*rise),(.9+j*1.85)*z*rise,VERMILION,GILT,.94*a,3.*t+j,1.)
            ring(pos,141.*z,.109,-.05,3.38,fade(GILT,a),2.1)
            for j in range(-2,3):
                var u=unit(v*1.65-.074*absf(j))
                var at=pos+Vector2(j*56.,17.-2.*j*j)
                var h=(46.+27.*nrand(j))*sine(u)
                fire_wisp(at,15.*z,h,v,j,-.68,a*.83,true)
                star(at,13.*z,.24,a)
            motes(pos,Vector2(152.,104.),v,20,a,GOLD,6.)
        "power_mantle":
            var pos=mantle_pin+Vector2(12.,13.)
            var low=body+Vector2(57.+143.*(1.-out(p)),-24.+101.*out(v))
            silk(pos,pos+Vector2(92.*z,22.),low+Vector2(101.*z,15.),low,17.*z,WINE,ROSE,a,t*6.,.82)
            var end=shoulder+Vector2(-163.*z,15.-84.*v)
            silk(shoulder,shoulder+Vector2(-69.,59.),end+Vector2(52.,43.*sin(7.*t)),end,12.*z,WINE,GILT,a,t*7.)
            starflower(pos,19.*z,.22+t,a,VERMILION)
            for i in 2:
                var q=pos+Vector2(4.-i*7.,15.)
                silk(q,q+Vector2(-9.,39.+i*9.),shoulder+Vector2(26.,40.+17.*i),shoulder,1.53*z,GOLD,MILK,.91*a,t)
            spray(pos,v,12,81.,a,ROSE,-25.)
        "power_inflame":
            var pos=palm+Vector2(38.,4.)
            var lit=out(clock/.21)
            var base=pos.lerp(grip+Vector2(-39.,2.),smoothstep(.31,.96,v))
            for j in 3:
                var k=base+Vector2((j-1)*14.,7.*absf(1.-j))
                var h=lit*(66.-absf(j-1.)*27.)*(1.+.23*sin(t*21.+j))
                ember_cluster(k,16.*z,h*(1.25+.15*j),t,1.+j,(j-1.)*.66,a)
            glow(base-Vector2(0.,7.),Vector2(44.,49.),BLAZE,a*.68)
            silk(pos+Vector2(61.,-17.),pos+Vector2(31.,59.),shoulder+Vector2(-66.,62.),shoulder+Vector2(-38.,-43.),7.*z,RUBY,AMBER,a,t*5.)
            star(pos,32.*pulse,-.17,a)
            motes(pos,Vector2(36.,105.),t,13,a,GOLD,-34.)
        "power_anchor":
            var h=out((clock-.114)/.213)
            var pos=body+Vector2(106.+13.*h,-24.)
            clasp(pos,z*1.04,a,h,false)
            ring(ground+Vector2(12.,-20.),132.*z,.115,0.,TAU,fade(GILT,.8*a),2.7)
            ring(ground+Vector2(12.,-25.),148.*z,.125,0.,TAU,fade(SKY,.81*a),1.5)
            for side in [-1.,1.]:
                var f=ground+Vector2(side*98.+15.,0.)
                var lock=pos+Vector2(side*26.,27.)
                comet(f,Vector2(f.x,-129.),lock,h,3.,TEAL,a)
            spray(pos,v,15,82.,a,SKY)
        "power_glass":
            var pos=bloom+Vector2(78.,11.)
            var r=65.*z
            var angle=-.18+.58*t
            for j in 8:
                var q=j*TAU/8.+angle
                var move=out((clock-.011*j)/.32)
                var f=pos+along(q)*r*(1.54-.83*move+.26*v)
                quartz(f,12.*move,24.*move,q-1.57,a,SKY if j%2==0 else IRIS)
                if move>.12:
                    var l=pos+along(q-.3927)*r*1.04
                    var rr=pos+along(q+.3927)*r*1.04
                    poly([pos,l,rr],fade(LAPIS if j%2 else TEAL,a*.14*move))
                    ward_line([l,rr],fade(MILK,a*.77*move),1.4)
            ring(pos,r,1.,angle,TAU,fade(GILT,.85*a),1.45)
            lily(pos,r*.45,-angle,.91*a,SKY)
            spray(pos,v,11,86.,a,TEAL)
        "power_cruelty":
            var k=eyes+Vector2(113.*z,17.-19.*v)
            var vg=smoothstep(.03,.24,clock)
            red_iris(k,z*.94,a,t)
            var turn=.37-t*1.28
            for i in 4:
                var q=turn+i*PI*.5
                ring(k,46.*z,.98,q,.78,fade(GOLD,a*.91),1.59)
                var start=k+along(q)*46.*z
                var end=k+along(q+.47)*116.*z
                silk(start,k+along(q-.45)*63.,k+along(q)*83.,end,5.*vg,WINE,ROSE,a,q,.94,11)
            star(eyes,31.*pulse,-.12,a,ROSE)
            if v>0.:rift(k,64.*out(v*3.4),.68*a*sine(v),v,4)
        "power_pyre":
            var pos=palm.lerp(bloom,.85)+Vector2(38.+43.*out(p),-28.-63.*out(v*2.))
            lantern(pos,z,a,t)
            ring(pos+Vector2(0,26),51.*z,.21,-t*4.,TAU*.91,fade(AMBER,.77*a),1.7)
            for i in 3:
                var q=t*7.+i*TAU/3.
                var f=pos+along(q)*Vector2(54.,15.)*z+Vector2(0,25)
                star(f,10.*z,q,a,GILT)
            motes(pos,Vector2(28,89),t,15,a,GILT,0.)
        "power_embrace":
            for s in [-1.,1.]:
                var h=out((clock-.1)/.34)
                var p0=chest+Vector2(s*(199.-46.*h),-44.)
                var end=chest+Vector2(-9.*s,22.+8.*sin(t*9.))
                silk(p0,p0+Vector2(16.*s,186.),end+Vector2(87.*s,91.),end,16.*z,AUBERGINE,IRIS,.97*a,s*5.*t,.8)
                var cardpos=arc_path(p0,p0+Vector2(57.*s,154.),end,h)
                leaf_card(cardpos,.94*z,s*(.8-t),a,IRIS,unit(v*3.7))
                comet(p0,p0+Vector2(99.*s,117.),end,h,2.8,ROSE,a)
            starflower(chest+Vector2(0,24.),31.*out(v*3.),t*1.21,a,PLUM)
            spray(chest,v,12,74.,a,IRIS)
        "power_stampede":
            var h=out((clock-.04)/.38)
            var pos=ground+Vector2(-156.+330.*h,-22.)
            for j in 4:
                var start=body+Vector2(-189.,-46.+j*56.)
                var end=pos+Vector2(74.-14.*j,-143.+52.*j)
                silk(start,start+Vector2(114.,-15.-27.*j),end+Vector2(-52.,65.-j*17.),end,(7.-j)*z,WINE,ROSE if j%2 else GILT,a,t*4.+j)
            for j in 14:
                var s=unit((t-.19*nrand(j))/.72)
                var k=body+Vector2(-148.+344.*s,109.-146.*nrand(j+.15)-76.*sine(s)+21.*cos(j*1.9+s*5.))
                petal(k,(5.+6.*nrand(j*3.))*sine(s),-3.*s+j*.67,a,VERMILION)
            spray(heel,v,17,87.,a,GILT,88.)
        "power_crown":
            var h=unit(clock/.49)
            var pos=brow-Vector2(0,18.-11.*h)
            coronet(pos,(42.+29.*h)*z,a*(1.-.75*smoothstep(.36,.6,clock) if transition else 1.),t*.85)
            for side in [-1.,1.]:
                var q=ground+Vector2(91.*side,0.)
                silk(q,q+Vector2(119.*side,-116.),pos+Vector2(side*109.,37.),pos,5.*z,RUBY,GILT,a,side+t*5.)
            motes(ground,Vector2(142.,324.),t,24,a,ROSE,0.)
        "power_stone":
            var pos=ground+Vector2(0,-24.)
            var spread=out((clock-.113)/.23)
            for j in range(-2,3):
                var f=unit(v*2.-.083*absf(j))
                var k=pos+Vector2((73.+j*19.)*spread,-31.*f+18.*cos(j*.52))
                stone_shard(k,(14.+absf(j))*spread,(116.-27.*absf(j))*spread,.17*j,a,1.-.59*v)
            ring(pos,144.*spread,.111,0.,TAU,fade(GILT,a),1.7)
            motes(pos,Vector2(107.,119.),v,18,a,AMBER,9.)
        "power_juggle":
            var center_pt=palm+Vector2(107.,-36.)
            for j in 3:
                var h=unit((clock-.017*j)/(.70-j*.038))
                var theta=j*TAU/3.+h*TAU-.91
                var pos=center_pt+along(theta)*Vector2(68.,44.)*z+Vector2(0.,-28.*sin(PI*h))
                var k=sin(h*PI)
                var sz=style*(.64+.22*sin(theta)+.15*k)
                ring(center_pt+Vector2(0.,-28.*k),68.*z,.65,theta-.91,.83,fade(GILT,a*.85),2.)
                var c=[ROSE,GILT,TEAL][j]
                leaf_card(pos,sz,theta*.61,a,c)
                star(pos+Vector2(12.,-7.),12.*sine((clock-.09-j*.155)/.21),-.28,a,c)
            comet(palm,palm+Vector2(97.,-11.),center_pt,unit(clock/.43),2.6,GILT,a)


func draw_response(t:float,a:float):
    var h=out(t)
    var z=sin(PI*t)
    var kick=sin(PI*unit((clock-refresh_at)/.139))
    var k=minf(1.16,1.+kick*.15)
    var p=chest+Vector2(11.,18.)
    match art:
        "vicious":
            var seal=at_enemy+Vector2(-18.,-2.)
            starflower(seal,24.*z,-.91*t,.87*a,VERMILION)
            for j in 3:
                var u=unit(t*1.3-.12*j)
                var dest=body+Vector2(131.+12.*j,134.)
                var control=seal.lerp(dest,.58)+Vector2(16.,124.+19.*j)
                var f=arc_path(seal,control,dest,u)
                petal(f,(7.+.94*j)*sine(u),2.1*j+5.4*t,a,RUBY)
                if j==0:comet(seal,control,dest,u,1.4,ROSE,.85*a)
        "rupture":
            rift(p,43.*h,a*.86,t,5)
            starflower(p,17.*z,t*1.6,a,RUBY,false)
            var pos=grip+Vector2(0.,-9.)
            comet(p,p+Vector2(-54.,-45.),pos,t,2.8,RUBY,a)
            spray(p,t,7,48.,a,ROSE)
        "inferno":
            var pos=at_base+Vector2(0.,-14.)
            var src=ground+Vector2(42.,-7.)
            var u=unit(t*2.81)
            comet(src,src.lerp(pos,.5)+Vector2(0.,-31.),pos,u,2.4,ROSE,a)
            var f=unit((t-.081)*1.103)
            var r=out(f*2.)*k
            ring(pos,74.*r,.17,0.,TAU,fade(GILT,a),1.45)
            for j in range(-2,3):
                var hot=sine(pow(f,.82))*(114.-26.*absf(j))
                var q=pos+Vector2(j*25.*r,0.)
                fire_wisp(q,23.*r,hot*1.13,f,j,-.91+j*.15,a)
                fire_wisp(q,11.*r,hot*.81,f+.016,j,-1.38+j*.22,a,true)
                glow(q-Vector2(0.,15.),Vector2(27.*r,hot*.64),BLAZE,a*.74)
            motes(pos,Vector2(54.,74.),f,10,a,AMBER)
        "mantle":
            var pos=mantle_pin
            var end=body+Vector2(87.,9.)
            silk(pos,pos+Vector2(131.,5.),end+Vector2(57.,79.),end,12.*z,WINE,ROSE,a,t*6.)
            starflower(pos,13.*z,-.36+t,a,RUBY,false)
            petal(pos+Vector2(-16.+36.*sin(t*4.),131.*t*t),7.*z,4.*t,a,ROSE)
            clasp(end,.65*out(t)*z,a,h,true)
        "inflame":
            var q=shoulder+Vector2(-9.,-18.)
            star(q,17.*z,.31,a,GILT)
            motes(q,Vector2(29.,81.),t,8,a,AMBER,11.)
            comet(grip,shoulder+Vector2(-37.,15.),q,t,2.5,AMBER,a)
        "anchor":
            var pos=body+Vector2(132.,-9.)
            for j in 2:
                var u=unit(t*1.26-j*.23)
                var q=pos+Vector2(23.*j-21.*(1.-out(u)),-8.*j)
                var f=sine(u)
                quartz(q,26.*f,48.*f,.12,a,SKY if j==0 else GILT)
                ring(q,44.*f,1.17,-.76,.84+3.*h,fade(GILT if j else SKY,.81*a),1.9)
        "glass":
            var q=body+Vector2(100.,26.)
            var src=q+(ui_point-q).limit_length(129.)
            var n=4+echo_count
            for i in n:
                var u=unit(t*1.29-.051*i)
                var dest=q+along(-1.33+.43*i)*39.
                var pos=arc_path(src+Vector2(7.*i,-6.*i),q+Vector2(61.+i*4.,-53.+19.*i),dest,out(u))
                quartz(pos,7.*sine(u)*k,17.*sine(u)*k,u*3.+i*.41,a,SKY if i%2==0 else IRIS)
            ring(q,42.*h,1.02,-1.18,2.46,fade(TEAL,a),2.)
            star(q,17.*z*k,.2,a,SKY)
        "cruelty":
            var pos=at_enemy+Vector2(-15.,9.)
            rift(pos,61.*h*k,a,t,6)
            red_iris(pos,.47*z,a,t)
            star(pos,16.*kick,.31,a)
        "pyre":
            var q=mantle_pin+Vector2(61.,-20.)
            lantern(q,.48*z,a,t)
            comet(q,q.lerp(ui_point,.39)+Vector2(-54.,-13.),ui_point,t,2.45,GOLD,a)
            star(ui_point,24.*sine((t-.6)/.39),-.14,a,GILT)
        "embrace":
            var src=body+Vector2(-96.,-2.)
            var ctrl=body.lerp(ui_point,.48)+Vector2(-56.,55.)
            var dest=ui_point
            var pos=arc_path(src,ctrl,dest,t)
            comet(src,ctrl,dest,t,2.61,IRIS,a)
            leaf_card(pos,.66*z*k,.83-1.9*t,a,IRIS)
            for i in 4:
                var q=pos+along(i*1.571+6.*t)*Vector2(23.,13.)
                petal(q,5.*z,.63*i+t*3.,a,ROSE)
        "stampede":
            var end=at_base+Vector2(-8.,-19.)
            var start=ground+Vector2(-98.,-27.)
            var mid=start.lerp(end,.41)+Vector2(36.,-92.)
            comet(start,mid,end,t,2.34,ROSE,a)
            for i in 7:
                var u=unit(t*1.46-.07*i)
                var q=arc_path(start,mid+Vector2(11.*i,36.*sin(i*1.9)),end,u)
                petal(q,7.1*sine(u),.71*i+u*4.,a,GILT if i%2 else RUBY)
        "crown","crown_reveal":
            var big=art=="crown_reveal"
            var center_pt=brow-Vector2(0.,15.+8.*sin(t*PI))
            var radius=68. if big else 45.
            coronet(center_pt,radius*(1.13-.13*h),a,.63+.76*t)
            if big:
                spray(center_pt,t,18,114.,a,GILT)
                motes(ground,Vector2(119.,259.),t,13,a,ROSE)
            else:star(eyes,15.*z,.1,a,GILT)
        "stone":
            for i in range(-1,2):
                var q=body+Vector2(85.+i*22.,87.-27.*z)
                stone_shard(q,14.*z,(69.-19.*absf(i))*z,i*.31,a,1.)
            ring(ground+Vector2(0.,-13.),104.*h,.11,0.,TAU,fade(GILT,a*.9),1.82)
        "juggle","juggle_pip":
            var pos=brow+Vector2(28.,-15.)
            for i in 3:
                var q=pos+Vector2(24.*(i-1),-6.+6.*absf(i-1.))
                var active=i<units
                var col=[ROSE,GOLD,TEAL][i]
                var b=1. if active else .37
                glow(q,Vector2(17.,23.),col,a*b*.51)
                quartz(q,8.*k,14.*k,.08*i,a*b,col)
                if active and i==units-1:star(q,12.*z,.36,a,col)
            if art=="juggle":
                var dest=body+Vector2(118.,121.)
                var ctrl=pos+Vector2(141.,-65.)
                comet(pos,ctrl,dest,t,2.2,GILT,a)
                for s in [-1.,1.]:
                    var q=arc_path(pos,ctrl+Vector2(25.*s,0),dest,t)
                    leaf_card(q,.72*z,s*t*.94,a,TEAL if s>0. else GILT)
func draw_power():
    var t=unit(clock/maxf(.001,life))
    var a=smoothstep(0.,.033 if plane=="echo" else .068,clock)*(1.-smoothstep(.595 if plane=="echo" else .644,1.,t))
    if visible_after>0.:a*=1.-smoothstep(0.,.079,clock-visible_after)
    if a<.006:return
    if plane=="echo":
        draw_response(t,a)
        return
    pulse=sin(PI*unit((clock-cue+.069)/.214))
    if plane=="back":power_back(t,a)
    else:draw_invocation(t,a)

func bastion_raised(t:float,a:float):
    var lift=out(clock/.30)
    for i in range(-2,3):
        var u=out((clock-absf(i)*.052)/.27)
        var p=ground+Vector2(74.*i,-12.)
        var h=(236.-38.*absf(i))*u
        var top=p-Vector2(0,h)
        var vals=[p-Vector2(32,0),top+Vector2(-32,46),top,top+Vector2(32,46),p+Vector2(32,0)]
        if h<52.:continue
        poly(vals,fade(SKY,.21*a))
        ward_line(vals,fade(MIST,.8*a),2.)
        ward_line([p-Vector2(25,0),top+Vector2(-25,52),top+Vector2(0,13),top+Vector2(25,52),p+Vector2(25,0)],fade(GILT,.76*a),1.44)
        starflower(top+Vector2(0.,45.),18.*u,t*.37,a,ROSE,true)
        star(top,14.*u,.66,a,GILT)
    motes(ground-Vector2(0.,61.),Vector2(194.,126.),t,14,a,SKY,-31.)
    ring(ground,183.*lift,.12,0.,TAU,fade(GOLD,.75*a),1.7)

