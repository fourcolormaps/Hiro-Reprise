extends Node2D
# Local, finite effects in the game's combat VFX container. Geometry tracks
# this sprite's real world-space bones, including mirrored and scaled rooms.
const NATIVE=0.3025
const RUBY=Color("#eb1345")
const INK=Color("#240819")
const WINE=Color("#850f37")
const BLAZE=Color("#ff5925")
const LIGHT=Color("#fff3d5")
const GOLD=Color("#ffbd5e")
const PALE=Color("#ffd5d7")
var power_visual:bool=false
var hero:Node2D
var art:String
var phase:String
var beat:int
var skin:String
var rate:float
var target:bool
var center:Vector2
var foot:Vector2
var span:float
var echoes:bool
var clock:float=0.
var life:float=.46
var cue:float=.15
var heavy:bool=false
var magic:bool=false
var tint:Color
var edge:Color
var trail:Array=[]
var ghosts:Array=[]
var next_echo:int=0
var palm:Vector2
var eyes:Vector2
var tip:Vector2
var heel:Vector2
var grip:Vector2
var body:Vector2
var last_time:float=-1.
var visible_after:float=0.
var seed_angle:float=0.
var reprise_grade:int=2
var block_charge:int=0
static var halo:GradientTexture2D
func configure(actor:Node2D,key:String,clip:String,index:int,form:String,speed:float,is_target:bool,hit:Vector2,floor_pos:Vector2,width:float,show_ghosts:bool):
    hero=actor
    art=key
    phase=clip
    beat=index
    skin=form
    rate=speed
    target=is_target
    center=hit
    foot=floor_pos
    span=width
    echoes=show_ghosts
    heavy=art in ["break","unrelenting"]
    magic=art in ["thunder","conflagration","slam","fiend"]
    cue=.2 if heavy else .15
    life=(.52 if (heavy or magic) else .38) if target else (.66 if (heavy or magic) else .44)
    if art=="tear":life=.30 if target else .36
    if art=="slam":life=.41 if target else .54
    if art=="fiend":life=.345 if target else .384
    if art=="conflagration" and beat>0:life=.40 if target else .36
    if rate>2:life=.34
    tint=Color("#f21950") if skin=="witch" else Color("#ff4133") if skin=="strength" else RUBY
    edge=Color("#ffb3be") if skin=="witch" else GOLD if skin=="strength" else PALE
    if phase=="pair_return":
        tint=Color("#ff88b3")
        edge=Color("#ffecf6")
        cue=.16
    seed_angle=fmod(beat*.91+len(phase)*.37+center.x*.003,TAU)
var extra_sparks:bool=true
func prepare_ink(_dust:bool):
    if not halo:
        var grad=Gradient.new()
        grad.offsets=PackedFloat32Array([0.,.12,.32,.62,1.])
        grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.84),Color(1,1,1,.37),Color(1,1,1,.095),Color(1,1,1,0)])
        halo=GradientTexture2D.new()
        halo.gradient=grad
        halo.width=128
        halo.height=128
        halo.fill=GradientTexture2D.FILL_RADIAL
        halo.fill_from=Vector2(.5,.5)
        halo.fill_to=Vector2(1.,.5)
func _ready():
    if not is_instance_valid(hero):
        queue_free()
        return
    if not halo:prepare_ink(false)
    process_priority=16
    if target:
        var reference=clampf(absf(hero.global_scale.y)/NATIVE,.55,1.45)
        var size=clampf(span/(180.*reference),.82,1.19)*reference
        global_transform=Transform2D(0.,Vector2.ONE*size,0.,center)
        foot=to_local(foot)
    else:
        global_transform=hero.global_transform.scaled_local(Vector2.ONE/NATIVE)
        body=Vector2.ZERO
        if power_visual:call("read_power_pose")
        else:read_pose()
    queue_redraw()
# Cache only the native handles owned by this short-lived effect. A change of
# skeleton invalidates them. World transforms and animation tracks stay live.
var pose_skeleton:Object
var pose_handles:Dictionary={}
func pose_handle(key:String)->Object:
    var b:Object=pose_handles.get(key)
    if not is_instance_valid(b):
        b=pose_skeleton.call("find_bone",key)
        if b:pose_handles[key]=b
    return b
func point(bone:String,at:Vector2=Vector2.ZERO)->Vector2:
    var b:Object=pose_handle(bone)
    if not b:return Vector2.ZERO
    var tr:Transform2D=b.call("get_global_transform")
    return to_local(tr*at)
func read_pose():
    if not is_instance_valid(hero):return
    var sk:Object=hero.call("get_skeleton")
    var st:Object=hero.call("get_animation_state")
    if not sk or not st:return
    var entry:Object=st.call("get_current",0)
    if not entry:return
    var anim:Object=entry.call("get_animation")
    var current:String=anim.call("get_name") if anim else ""
    if not current.begins_with("hiro_") or not current.ends_with("_"+phase):
        if clock>.045:
            life=minf(life,clock+.07)
            visible_after=clock
        return
    var now:float=entry.call("get_track_time")
    if last_time>0. and now<last_time-.008:
        life=minf(life,clock+.06)
        visible_after=clock
        return
    if pose_skeleton!=sk:
        pose_handles.clear()
        pose_skeleton=sk
    body=point("pelvis")
    heel=point("front_foot")
    eyes=point("eye_attachment")
    palm=point("free_hand",Vector2(-55,-24))
    if is_skill:
        bloom=point("free_hand",Vector2(-98,-46))
        chest=point("torso",Vector2(8,-155))
        shoulder=point("sword_upper",Vector2(-12,-6))
        ground=point("root",Vector2(0,-15))
    var marker_sword:Object=pose_handle("sword")
    if not marker_sword:return
    var tr:Transform2D=marker_sword.call("get_global_transform")
    grip=to_local(tr*Vector2(74,16))
    tip=to_local(tr*Vector2(626,181))
    if not is_skill and not magic and art not in ["headbutt","pommel"] and now>cue-.085 and now<cue+.145 and now>last_time+.003:
        trail.append([clock,grip,tip])
    if echoes and heavy and next_echo<2 and now>cue-.087+.044*next_echo and now<cue+.04:
        ghost(now)
        next_echo+=1
    last_time=now
func ghost(now:float):
    var echo:Node2D=ClassDB.instantiate("SpineSprite")
    echo.set("skeleton_data_res",hero.get("skeleton_data_res"))
    echo.call("set_time_scale",0.)
    echo.scale=Vector2.ONE*NATIVE
    echo.show_behind_parent=true
    echo.add_to_group("hiro_attack_ghosts")
    add_child(echo)
    var sk:Object=echo.call("get_skeleton")
    var st:Object=echo.call("get_animation_state")
    if not sk or not st:
        echo.queue_free()
        return
    sk.call("set_skin_by_name",skin)
    sk.call("set_to_setup_pose")
    for key in ["witch_horn_left","witch_horn_right"]:sk.call("set_attachment",key,key if skin=="witch" else "")
    var name_prefix="hiro_" if skin=="default" else "hiro_"+skin+"_"
    st.call("set_animation",name_prefix+phase,false,0)
    st.call("update",maxf(0,now-.035))
    st.call("apply",sk)
    echo.modulate=Color(1.25,.28,.43,.36)
    echo.position.x=-23.-next_echo*4
    # A Spine transform notification precedes its mesh upload. Mark the copy
    # ready here, then stop ticking it in the parent's NEXT process pass.
    var sample:Array=[echo,clock,false]
    if echo.has_signal("world_transforms_changed"):
        echo.connect("world_transforms_changed",mark_echo_ready.bind(sample),CONNECT_ONE_SHOT)
    ghosts.append(sample)
func mark_echo_ready(_source:Object,sample:Array):
    sample[2]=true
func advance(dt:float):
    clock+=dt*rate
    if clock>=life or not is_instance_valid(hero) or not hero.is_inside_tree():
        queue_free()
        return
    if power_visual:
        if visible_after==0.:call("read_power_pose")
    elif not target:
        if visible_after==0.:read_pose()
        while not trail.is_empty() and clock-trail.front()[0]>.123:trail.pop_front()
        for row in ghosts:
            var t=(clock-row[1])/.21
            if is_instance_valid(row[0]):
                if row[2]:
                    row[2]=false
                    row[0].process_mode=Node.PROCESS_MODE_DISABLED
                if t>=1.:row[0].queue_free()
                else:
                    row[0].position.x=-20.-t*50.
                    row[0].modulate=Color(1.34,.20,.36,.44*(1.-t)*(1.-t))
    queue_redraw()
func _process(dt:float):advance(dt)
func _draw():
    if power_visual:
        if last_time>=0.:call("draw_power")
    elif target:impact()
    elif is_skill and last_time>=0.:
        draw_skill()
    elif last_time>=0.:
        release()

# Drawing primitives. Every random-looking offset is deterministic and local.
func fade(c:Color,a:float)->Color:return Color(c,clampf(a,0.,1.)*c.a)
func unit(x:float)->float:return clampf(x,0.,1.)
func sine(x:float)->float:return sin(PI*unit(x))
func out(t:float)->float:return 1.-pow(1.-unit(t),3.)
func nrand(i:float)->float:
    var v=sin(56.93*i+seed_angle*31.81)*4371.127
    return v-floor(v)
func along(a:float)->Vector2:return Vector2(cos(a),sin(a))
func glow(p:Vector2,r:Vector2,c:Color,a:float):
    if a>.002 and r.x>0. and r.y>0.:
        draw_texture_rect(halo,Rect2(p-r,2.*r),false,fade(c,a))
func poly(v:Array,c:Color):
    if c.a>.002:draw_colored_polygon(PackedVector2Array(v),c)
func strip(a:Vector2,b:Vector2,c:Vector2,d:Vector2,u:Color,v:Color,w:Color,x:Color):
    draw_primitive(PackedVector2Array([a,b,c,d]),PackedColorArray([u,v,w,x]),PackedVector2Array())
func diamond(p:Vector2,r:float,h:float,angle:float,c:Color):
    if r<.05 or h<.05:return
    var x=along(angle)*r
    if r>60. and h<2.:
        draw_line(p-x,p+x,c,h*1.08,true)
        return
    var y=along(angle+PI*.5)*h
    poly([p-x,p-y,p+x,p+y],c)
func star(p:Vector2,r:float,angle:float,alpha:float,c:Color=LIGHT):
    if not extra_sparks:return
    if r<.1 or alpha<.002:return
    glow(p,Vector2.ONE*r*.87,tint,alpha*.82)
    diamond(p,r,.078*r,angle,fade(c,alpha))
    diamond(p,.58*r,.067*r,angle+1.571,fade(c,alpha))
    diamond(p,.3*r,.036*r,angle+.7854,fade(c,alpha*.74))
    diamond(p,.36*r,.032*r,angle-.7854,fade(c,alpha*.74))
    glow(p,Vector2.ONE*r*.42,c,alpha*.93)
func petal(p:Vector2,r:float,angle:float,alpha:float,base:Color=RUBY):
    if r<.38 or alpha<.008:return
    alpha*=smoothstep(.38,1.7,r)
    var x=along(angle)*r
    var y=along(angle+PI*.5)*r
    poly([p-x,p-x*.44-y*.36,p+x*.35-y*.34,p+x,p+x*.33+y*.26,p-x*.55+y*.2],fade(base,alpha))
    poly([p-x,p-x*.41-y*.35,p+x*.35-y*.32,p+x,p+x*.08-y*.11],fade(edge,alpha*.49))
    draw_line(p-x*.71-y*.015,p+x*.23-y*.11,fade(INK,alpha*.55),.9,true)
func spray(p:Vector2,t:float,count:int,radius:float,alpha:float,c:Color=GOLD,drift:float=0.):
    if t<0. or t>1.:return
    for i in count:
        var u=unit((t-nrand(i+32.)*.12)/(.62+.38*nrand(i+65.)))
        if u<=0. or u>=1.:continue
        var a=TAU*(float(i)/count+.11*nrand(i+3.))
        var v=along(a)
        var pos=p+v*radius*(.12+.88*out(u))*(.46+.74*nrand(i*3.+.25))
        pos+=Vector2(unit(u)*drift,.24*u*u*radius)
        var z=alpha*pow(1.-u,.75)
        var sz=(2.4+5.*nrand(i+33.))*(1.-u*.48)
        if i%4==0:petal(pos,sz,a+u*4.1,z)
        elif i%5==1:star(pos,sz*1.15,a+u,z,c)
        else:
            var h=(.9+.9*nrand(i*4.3))*z
            diamond(pos,sz*(1.+1.65*(1.-u)),h,a,fade(c if i%3 else edge,z))
            if i%3!=1:glow(pos,Vector2.ONE*sz*2.1,tint,z*.6)
func ring(p:Vector2,r:float,ratio:float,start:float,run:float,c:Color,width:float=1.4):
    if r<.35 or absf(run)<.005 or c.a<=.003:return
    var steps=clampi(ceili(absf(run)*maxf(5.,r/8.)),5,90)
    if ratio==1. and absf(run)<=TAU:
        draw_arc(p,r,start,start+run,steps+1,c,maxf(.5,width),true)
        return
    var verts=PackedVector2Array()
    verts.resize(steps+1)
    for i in steps+1:verts[i]=p+along(start+run*float(i)/steps)*Vector2(r,r*ratio)
    draw_polyline(verts,c,maxf(.5,width),true)
func stroke(p:Vector2,a:float,length:float,w:float,alpha:float,hi:Color=PALE):
    if alpha<.004 or w<.1:return
    diamond(p,length*.96,w*1.5,a,fade(INK,.52*alpha))
    diamond(p,length,w*1.03,a,fade(tint,.89*alpha))
    diamond(p,length*.86,w*.48,a,fade(hi,.91*alpha))
    diamond(p,length*.58,w*.2,a,fade(LIGHT,.97*alpha))
func sigil(p:Vector2,r:float,ratio:float,angle:float,alpha:float,c:Color=GOLD):
    if alpha<.008 or r<1.:return
    ring(p,r,ratio,0,TAU,fade(INK,.73*alpha),5.)
    ring(p,r,ratio,0,TAU,fade(tint,.96*alpha),2.8)
    ring(p,r*.92,ratio,0,TAU,fade(c,.88*alpha),1.25)
    ring(p,r*.61,ratio,0,TAU,fade(tint,.83*alpha),1.8)
    var m=Vector2(r,ratio*r)
    for j in 8:
        var q=angle+TAU*j/8.
        var a=p+along(q)*m
        var b=p+along(q+TAU*.375)*m
        draw_line(a,b,fade(c,.58*alpha),1.15,true)
        ring(p,r*1.085,ratio,q+.103,.58,fade(c,.87*alpha),1.35)
        diamond(a,r*.113,r*.039,atan2(sin(q)*ratio,cos(q)),fade(c,.96*alpha))
        if j%2==0:
            var k=p+along(q)*m*1.17
            star(k,r*(.072 if is_skill else .12),q,alpha,c)
        for i in 3:
            var d=along(q+.27+.12*i)*m
            draw_line(p+d*.77,p+d*(.84 if i==1 else .815),fade(c,.83*alpha),1.4,true)
func flame(p:Vector2,width:float,h:float,u:float,spin:float,c:Color,alpha:float):
    if h<1. or width<.15 or alpha<.01:return
    var prev_l=p-Vector2(width*.62,0.)
    var prev_r=p+Vector2(width*.62,0.)
    var prev_c=fade(c,alpha*.61)
    for j in range(1,11):
        var t=j*.1
        var movement=width*(sin(t*6.7-u*9.4+spin)*.56+sin(4.5*t+spin-u*4.8)*.69)*t
        var mid=p+Vector2(movement-width*.34*t,-h*t)
        var w=width*(1.-t)*(.82+.47*sin(t*6.1))*(1.+.13*sin(t*8.3+u*7.+spin))
        var l=mid-Vector2(w,0.)
        var rr=mid+Vector2(w,0.)
        var col=fade(c.lerp(tint,t*.48),alpha*(1.-.8*t*t))
        strip(prev_l,prev_r,rr,l,prev_c,prev_c,col,col)
        prev_l=l
        prev_r=rr
        prev_c=col
func conflagration(u:float):
    var a=1.-smoothstep(.42,1.,u)
    var q=foot-Vector2(0.,19.)
    var m=out(u*4.6)
    var size=85.+7.*sin(seed_angle)
    glow(q,Vector2(size*1.6,size*.43),tint,.81*a)
    sigil(q,size*(.68+.32*m),.208,u*1.75+beat*.47,a*.9,Color("#ffad5d"))
    glow(q+Vector2(0,-67),Vector2(88,136),WINE,.63*a)
    for i in 7:
        var x=(i-3)*17.
        var t=unit((u-.089*nrand(i+2.))/.9)
        var rise=out(t*4.)*(1.-smoothstep(.35,.985,t))
        var h=(97.+132.*nrand(i+17.))*(.81+.19*cos(x*.058))*rise
        var p=q+Vector2(x,sin(i*1.32)*6.-t*t*55.)
        var w=(11.+10.*nrand(i+8.))*rise
        var z=(.66+.18*cos(i))*a
        flame(p,w*1.31,h,t,i,INK,z)
        flame(p,w,h*.86,t,i,tint,z+.12*a)
        flame(p,w*.58,h*.58,t,i,BLAZE,z+.09*a)
        if i%2==1:flame(p,w*.34,h*.38,t,i,LIGHT,z)
    for i in 16:
        var t=unit(u*1.19-nrand(i+5.)*.22)
        var p=q+Vector2((nrand(i+13.)-.5)*161.+sin(t*7.+i)*16.,-out(t*.81)*(104.+145.*nrand(i+32.)))
        if i%3==1:petal(p,6.,t*6.+i,sine(t))
        else:diamond(p,3.+9.*nrand(i),1.1,-1.48+sin(i)*.2,fade(GOLD,.96*sine(t)))
    star(q+Vector2(1,-5),size*.8*(1.-u),-.04,a*.67,GOLD)
func lightning(u:float):
    var q=foot-Vector2(0,18)
    var x=Vector2(-82.*cos(seed_angle),-399.-foot.y)
    var origin=x+Vector2(1.,52.)
    glow(origin,Vector2(106,49),WINE,.5*(1.-u))
    var s=1.-smoothstep(.3,.79,u)
    var f=unit(1.-u*1.3)
    if s>.002:
        var step=floor(u*11.)
        for j in 3:
            var p=x.lerp(q,.29+.18*j)
            var goal=p+Vector2((1. if j%2 else -1.)*(55.+nrand(j+11.)*65.),64.+nrand(j+26.)*38.)
            bolt(p,goal,29.,s*.72,2.8*f,step+j*5.)
        glow(q+Vector2(0,-113),Vector2(65.,196.),tint,.61*s)
        bolt(x,q,61.,s,8.*f+1.,step)
        bolt(x+Vector2(38,0),q,66.,s*.64,3.,step+7.)
    glow(q,Vector2(101,26),tint,.75*f)
    star(q,77.*f,0.,f,LIGHT)
    ring(q,102.*out(u),.24,0,TAU,fade(edge,.84*(1.-u)),2.*f)
    spray(q+Vector2(0,-32),u,14,91.,1.-smoothstep(.47,1.,u),GOLD)
func shatter(p:Vector2,u:float,n:int,r:float,c:Color):
    for j in n:
        var t=unit((u-nrand(j+8.)*.12)*1.27)
        if t<=0 or t>=1:continue
        var a=TAU*j/n+nrand(j+4.)*.36
        var pos=p+along(a)*(r*(.38+out(t)*(.54+.49*nrand(j+6.))))+Vector2(0.,t*t*39.)
        var h=6.+nrand(j+17.)*13.
        var x=along(a+t*2.4)*h
        var y=x.orthogonal()*(.19+.31*nrand(j+13.))
        var z=1.-t*t
        poly([pos-x,pos+y,pos+x*.73,pos-y*.45],fade(INK,z))
        poly([pos-x,pos+y,pos+x*.73,pos+x*.1],fade(c,z*.98))
        draw_line(pos-x,pos+y,fade(LIGHT,z*.88),1.3,true)
func impact():
    var t=unit(clock/life)
    if art=="slam":slam_burst(t);return
    if art=="fiend":pyre_burst(t);return
    if art=="conflagration":conflagration(t);return
    if art=="thunder":lightning(t);return
    var q=Vector2.ZERO
    var a=1.-smoothstep(.12,.81,t)
    var bright=pow(1.-t,2.)
    var open=out(t*1.89)
    var r=42.+67.*open
    var wide=1. if heavy else .78
    var c=edge if art not in ["headbutt","pommel"] else GOLD
    glow(q,Vector2.ONE*(79.+48.*open)*wide,WINE,.52*a)
    glow(q,Vector2.ONE*(71.+30.*open)*wide,tint,.74*a)
    if art in ["headbutt","pommel","thrash"]:
        var fin=phase=="thrash_fall"
        var amber=GOLD if art!="thrash" else PALE if not fin else RUBY
        var ratio=.92 if art=="pommel" else .76
        r*=1.08 if fin else .87
        if fin:
            for i in 8:
                var v=along(TAU*i/8.+.44)
                diamond(q+v*(42.+62.*open),33.*a,6.8*a,v.angle(),fade(INK,.84*a))
            shatter(q,t,9,98.,WINE)
        ring(q,r,ratio,.25,TAU,fade(INK,.63*a),7.*a)
        ring(q,r,ratio,.25,TAU,fade(amber,a),3.8*a)
        for j in 3:
            ring(q,r*.85,ratio,TAU*j/3.+t*1.23,1.73,fade(LIGHT,a),1.7)
        if art=="headbutt":
            for j in 2:
                ring(q-Vector2(13.*j,0),r*(1.21+.17*j),ratio,-1.36,2.61,fade(edge,(1.-t)*.77),2.4)
        if art=="pommel":shatter(q,t,9,83.,GOLD)
        stroke(q,-.21 if art=="pommel" else .08,90.+open*51.,8.*a,a,amber)
        star(q,63.*(1.-t),.31,a,LIGHT)
        spray(q,t,12,108.,1.,amber,21.)
    elif art in ["bash","break"]:
        var big=art=="break"
        var rad=(104. if big else 82.)*(.69+.31*out(3.5*t))
        sigil(q,rad,1.,-.5+.71*t,1.-smoothstep(.18 if big else .3,.61,t),GOLD if big else edge)
        var ang=.82 if big else .66
        if big:
            shatter(q,t,18,135.,GOLD)
            ring(q,r*1.22,.84,-1.42,5.86,fade(tint,.75*a),4.3*a)
        else:shatter(q,t,7,100.,RUBY)
        stroke(q,ang,117.+89.*open,(13. if big else 9.)*a,a,c)
        stroke(q,ang-1.59,69.+36.*open,5.*a,a,GOLD)
        star(q,65.*(1.-t),-.09,a,LIGHT)
        spray(q,t,17 if big else 12,122. if big else 96.,1.,GOLD)
    else:
        var up=phase in ["anger","tear_up","challenge_rise","unrelenting","pair_return"]
        var ang=(-.69 if up else .62)
        if art=="tear":ang+=.24*sin(beat*2.61+.9)
        var broad=art=="unrelenting" or phase=="challenge_rise"
        var amp=1.27 if broad else .85 if art=="tear" else 1.
        if art=="pair":
            if up:
                stroke(q,.62,127.+45.*open,4.*a,.72*a,RUBY)
                for j in 7:
                    var k=TAU*j/7.+t*.57
                    var pp=q+along(k)*(42.+open*(35.+31.*nrand(j)))
                    for i in 5:
                        var b=k+i*TAU/5.
                        petal(pp+along(b)*4.,5.3,b,a,Color("#ffe8f3") if i%2==0 else Color("#ff9ebb"))
                    draw_circle(pp,1.8,fade(GOLD,a))
            else:
                ring(q,r,.82,-.45,2.8,fade(RUBY,a),2.)
                spray(q,t,7,87.,.81,RUBY,31.)
        if phase=="challenge_rise":
            stroke(q,.62,147.+39.*open,8.*a,a,GOLD)
            ring(q,r,.94,.35,TAU,fade(GOLD,a*.75),2.4*a)
        if art=="unrelenting":
            for j in [-1.,1.]:
                stroke(q+Vector2(0,24.*j),ang+.06*j,112.+58.*open,5.*a,a*.75,edge)
        if art=="anger":
            ring(q,r*.93,.81,ang-1.1,4.44,fade(tint,a),3.7*a)
        stroke(q,ang,(92.+76.*open)*amp,8.*amp*a,a,GOLD if phase=="challenge_rise" else c)
        star(q,48.*amp*(1.-t),ang+.11,a,LIGHT)
        spray(q,t,15 if broad else 8,102.*amp,1.,edge,20.)
    glow(q,Vector2.ONE*(39.+23.*open),LIGHT,bright*.7)
func slash_trail():
    if trail.size()<2:return
    # Polar interpolation keeps the ribbon as long as the prop. Split each
    # chord into small arcs even when input samples are a 30 Hz frame apart.
    var curve_points=[trail[0]]
    var speed_gain=[]
    for i in range(1,trail.size()):
        var left=trail[i-1]
        var right=trail[i]
        var u:Vector2=left[2]-left[1]
        var v:Vector2=right[2]-right[1]
        var subdivisions=clampi(ceili((left[2]-right[2]).length()/7.),2,26)
        var velocity=(left[2]-right[2]).length()/maxf(.002,right[0]-left[0])
        if i==1:speed_gain.append(smoothstep(95.,946.,velocity))
        var before=trail[i-2] if i>1 else left
        var after=trail[i+1] if i+1<trail.size() else right
        for step in range(1,subdivisions+1):
            var t=float(step)/subdivisions
            var h:Vector2=left[1].cubic_interpolate(right[1],before[1],after[1],t)
            var end:Vector2=left[2].cubic_interpolate(right[2],before[2],after[2],t)
            var polar=h+u.slerp(v,t)
            curve_points.append([lerpf(left[0],right[0],t),h,end.lerp(polar,.19)])
            speed_gain.append(smoothstep(95.,946.,velocity))
    var n=curve_points.size()
    var last=curve_points[n-1]
    var a=unit((cue+.18-clock)/.11)
    var fac=(.92 if heavy or phase in ["thrash_fall","challenge_rise"] else .76 if art in ["anger","bash"] else .60)
    if a<=0.:return
    for i in range(1,n):
        var x=curve_points[i-1]
        var y=curve_points[i]
        var q=unit(1.-(clock-x[0])/.124)*smoothstep(0.,.033,x[0]-trail[0][0])
        var u=unit(1.-(clock-y[0])/.124)*smoothstep(0.,.033,y[0]-trail[0][0])
        q*=speed_gain[i-1]*smoothstep(0.,.021,cue+.141-x[0])
        u*=speed_gain[i]*smoothstep(0.,.021,cue+.141-y[0])
        if (x[2]-y[2]).length_squared()<.0001 or maxf(q,u)<.004:continue
        # Two fading ribbons anchored to the actual outer half of the blade.
        var left=x[1].lerp(x[2],.934-.56*q)
        var right=y[1].lerp(y[2],.934-.56*u)
        var va=x[1].lerp(x[2],1.025)
        var vb=y[1].lerp(y[2],1.025)
        var ka=fac*q*a
        var kb=fac*u*a
        strip(left,va,vb,right,fade(WINE,.01),fade(tint,.94*ka),fade(tint,.94*kb),fade(WINE,.01))
        var m1=va.lerp(left,.36)
        var m2=vb.lerp(right,.36)
        strip(m1,va,vb,m2,fade(tint,.02),fade(tint,.95*ka),fade(tint,.95*kb),fade(tint,.02))
        strip(va.lerp(left,.18),va,vb,vb.lerp(right,.18),fade(tint,.1*ka),fade(edge,.9*ka),fade(edge,.9*kb),fade(tint,.1*kb))
        draw_line(va,vb,fade(LIGHT,kb),.7+2.*kb,true)
        if heavy or art in ["bash","anger","challenge"]:
            draw_line(x[1].lerp(x[2],1.065),y[1].lerp(y[2],1.065),fade(tint,kb*.83),1.4,true)
            draw_line(x[1].lerp(x[2],.87),y[1].lerp(y[2],.87),fade(edge,kb*.56),1.1,true)
    var v=last[2]-last[1]
    if v.length()>12:
        var p=last[1].lerp(last[2],.59)
        var alpha=unit(1.-absf(clock-cue-.018)/.105)*(.24+.76*speed_gain[n-1])
        diamond(p,v.length()*.5,5.5,v.angle(),fade(tint,.43*alpha))
        diamond(p,v.length()*.49,1.3,v.angle(),fade(LIGHT,.74*alpha))
        star(last[2],(20. if heavy else 13.)*alpha,v.angle(),alpha,edge)
func charge_flare(p:Vector2,u:float):
    var a=sine(u)
    if a<.01:return
    glow(p,Vector2.ONE*43.,tint,.53*a)
    ring(p,14.+6.*sine(u),.86,u*5.,4.1,fade(edge,a*.87),1.4)
    for i in 5:
        var angle=TAU*i/5.+u*3.6
        var c=p+along(angle)*(17.+(1.-u)*21.)
        diamond(c,4.4*a,2.2*a,angle+.43,fade(edge,a))
    star(p,21.*a,-.23,a,LIGHT)
func release():
    var k=clock
    if art=="slam":slam_rush(unit(k/life));return
    if art=="fiend":pyre_launch(unit(k/life));return
    var absorb=1.-smoothstep(life-.098,life,k)
    if not magic:slash_trail()
    if art in ["anger","break","unrelenting"] or (art=="conflagration" and beat==0):
        var blink=sine((k-.04)/.225)*absorb
        var gaze=eyes+Vector2(-4,0)
        glow(gaze,Vector2(24,9),tint,.53*blink)
        diamond(gaze,25.*blink,1.6,-.083,fade(tint,blink))
        star(gaze,8.2*blink,-.08,blink,PALE)
    if art=="conflagration":
        var e=(.68+.32*sine(k/.3))*absorb
        var orb=palm+Vector2(12.,-6.)
        glow(orb,Vector2.ONE*49.*e,RUBY,e*.56)
        ring(orb,16.+3.*e,.92,1.57+8.*k,3.71,fade(GOLD,e*.76),1.25)
        ring(orb,20.+5.*e,.92,4.28+8.*k,1.96,fade(RUBY,e*.83),2.27)
        for j in 4:
            var v=along(TAU*j/4.+k*8.)
            diamond(orb+v*23.,5.4*e,1.7*e,v.angle(),fade(LIGHT,e*.82))
        charge_flare(orb,unit((k+.03)/.403))
        if beat==0:
            var a=sine(k/.60)
            var q=Vector2(1.,-18.)
            sigil(q,107.*out(k/.22),.162,-k*1.25,a*.94,edge)
            glow(q,Vector2(140,35),tint,a*.49)
        for i in 5:
            var t=unit(k/.43)
            var x=palm+Vector2(sin(t*6.+i*1.31)*17.,-t*49.+7.*cos(i*.8))
            petal(x,3.+nrand(i)*4.,i*1.5+k*8.,sine(t)*.96)
    elif art=="thunder":
        charge_flare(tip,unit(k/.31))
        if k<.24 and k>.048:
            var a=sine((k-.048)/.19)
            var start=tip+Vector2(-26,-123)
            bolt(start,tip,12.,a,4.,floor(k*38.))
            glow(tip,Vector2.ONE*45.,RUBY,a*.73)
    elif art=="headbutt":
        var p=eyes+Vector2(17,-2)
        var t=unit((k-.089)/.207)
        var a=sine(t)
        var origin=p+Vector2(10.,-6.)
        ring(origin,22.+23.*out(t),.96,-1.81,2.66,fade(GOLD,a*.84),2.7)
        ring(origin,26.+24.*out(t),.98,-1.31,1.46,fade(LIGHT,a*.84),1.35)
        star(origin+Vector2(11.+15.*out(t),-8.),23.*a,-.28,a*.93)
        for j in 4:
            var v=p+Vector2(-53.-j*15.-38.*(1.-t),-27.+j*16.)
            diamond(v,32.*a,1.4,-.08,fade(edge,a*.63))
    elif art=="pommel":
        var a=sine((k-.074)/.214)
        var p=grip+Vector2(12,0)
        diamond(p,81.*a,3,.035,fade(GOLD,a*.69))
        star(p,22.*a,.13,a,GOLD)
        ring(p,15.+19.*out((k-.085)/.17),.71,-1.27,2.65,fade(LIGHT,a*.75),1.55)
    elif heavy:
        var t=unit((k-.035)/.325)
        var a=sine(t)
        for j in 7:
            var v=body+Vector2(-15.+60.*t-105.*nrand(j),-49.+j*18.)
            diamond(v,(57.+nrand(j+15.)*60.)*a,1.15+.84*nrand(j+1.),-.03,fade(edge if j%3==1 else tint,a*.64))
        if art=="break" and k<=cue:
            charge_flare(grip,unit(k/cue))
    if art in ["headbutt","pommel","bash","break","unrelenting","thrash","challenge"] and k>cue-.025:
        var t=unit((k-cue+.025)/.28)
        var p=heel+Vector2(3,-3)
        var a=sine(t)*absorb
        glow(p,Vector2(73.,10.),WINE,a*.67)
        for i in (8 if heavy else 4):
            var pos=p+Vector2(-(18.+nrand(i)*88.)*out(t),-sine(t)*(3.+nrand(i+15.)*18.))
            diamond(pos,8.*a,1.6,-.14+float(i)*.11,fade(GOLD if i%3==2 else tint,a*.85))
    if phase=="challenge_rise" and k>cue:
        var t=unit((k-cue)/.284)
        for i in 6:
            var p=body+Vector2(-73.+i*28.,-t*96.+sin(i*.98)*24.)
            diamond(p,16.*sine(t),2,1.75,fade(GOLD,sine(t)*.79))
func bolt(start:Vector2,finish:Vector2,jitter:float,a:float,thick:float,index:float):
    if a<.009:return
    var verts=PackedVector2Array([start])
    var dir=(finish-start).orthogonal().normalized()
    for j in range(1,10):
        var u=j/10.
        verts.append(start.lerp(finish,u)+dir*(nrand(j+41.*index)-.5)*jitter*(.58+sine(u)))
    verts.append(finish)
    for i in 10:
        var u=(float(i)+.5)*.1
        var fac=minf(1.,u*5.5)*(.64+.36*sin(u*3.14))
        var w=maxf(.7,thick*fac)
        var p=verts[i]
        var q=verts[i+1]
        var opacity=a*smoothstep(0.,.32,u)
        if i>=1:
            draw_circle(p,w*.78,fade(tint,.79*opacity),true,-1.,true)
            draw_circle(p,w*.32,fade(LIGHT,.89*opacity),true,-1.,true)
        draw_line(p,q,fade(tint,.21*opacity),w*3.26,true)
        draw_line(p,q,fade(tint,.85*opacity),w*1.68,true)
        draw_line(p,q,fade(LIGHT,.97*opacity),maxf(.78,w*.64),true)
        if thick>3. and i%2!=0:glow(q,Vector2.ONE*(17.+w*1.6),RUBY,.49*opacity)


# Appended to SignatureVfx.gd at load time. Uses the same renderer, not a second
# animation player. Every anchor comes from the visible mixed Spine pose.
const SKY=Color("#74edff")
const SEA=Color("#188baa")
const MIST=Color("#dcffff")
const IRIS=Color("#bf96ff")
const CITRINE=Color("#ffcb69")
const ROSE=Color("#ff517a")
const GARNET=Color("#a10d37")
var is_skill:bool=false
var upgraded:bool=false
var victim:Control
var units:int=0
var bloom:Vector2
var chest:Vector2
var ground:Vector2
var shoulder:Vector2
var pulse:float
var block_at:float=-10.
var block_index:int=0
func block_pulse():
    block_at=clock
    block_index+=1
func configure_skill(actor:Node2D,key:String,form:String,speed:float,moment:float,finish:float,plus:bool,receiver:Control,count:int):
    configure(actor,key,key,0,form,speed,false,Vector2.ZERO,Vector2.ZERO,0.,false)
    is_skill=true
    upgraded=plus
    victim=receiver
    units=count
    cue=moment
    life=finish
    tint=SKY
    if key in ["skill_blood","skill_offer","skill_tremble","skill_rule","skill_taunt"]:tint=RUBY
    if key in ["skill_stoke","skill_pact"]:tint=BLAZE
    if key=="skill_arms":tint=CITRINE
    if key in ["skill_focus","skill_wind"]:tint=Color("#79ccd5")
    edge=IRIS if skin=="witch" else GOLD if skin=="strength" or upgraded else MIST
func ward_line(v:Array,c:Color,w:float):
    if c.a<=.004 or w<=.01 or v.size()<2:return
    draw_polyline(PackedVector2Array(v),c,maxf(.65,w),true)
func quartz(p:Vector2,w:float,h:float,rotation_angle:float,a:float,c:Color=SKY):
    if a<.006 or w<.7 or h<.7:return
    var x=along(rotation_angle)*w
    var y=along(rotation_angle+PI*.5)*h
    poly([p-y,p+x,p+y,p-x],fade(c,.30*a))
    poly([p-x,p-y,p,p+y],fade(c,.48*a))
    ward_line([p-x,p-y,p+x,p+y,p-x],fade(c,a),1.6)
    draw_line(p-x,p-y,fade(MIST,.88*a),1.2,true)
    draw_line(p+y,p-x,fade(edge,.85*a),1.,true)
func lily(p:Vector2,r:float,angle:float,a:float,c:Color):
    if r<1. or a<.01:return
    for i in 6:
        var k=angle+i*TAU/6.
        var tip_dir=along(k)*r
        var v=tip_dir.orthogonal()*.21
        var leaf_top=p+tip_dir
        var l=p+tip_dir*.55+v
        var rr=p+tip_dir*.45-v
        poly([p,l,leaf_top,rr],fade(c,.55*a))
        ward_line([p,l,leaf_top,rr],fade(c,a),1.45)
        draw_line(p,leaf_top,fade(edge,.76*a),1.15,true)
    star(p,r*.44,angle,a)
func arc_path(src:Vector2,bend:Vector2,dst:Vector2,t:float)->Vector2:
    return src.lerp(bend,t).lerp(bend.lerp(dst,t),t)
func comet(src:Vector2,bend:Vector2,dst:Vector2,u:float,w:float,c:Color,a:float):
    if u<=0. or u>=1. or a<.009:return
    var last=src
    for j in 11:
        var f=j*.1
        var v=clampf(u-(1.-f)*.37,0.,1.)
        var next=arc_path(src,bend,dst,v)
        if last.distance_to(next)>.01 and j>0:
            draw_line(last,next,fade(c,a*f*.35),w*3.7*f,true)
            draw_line(last,next,fade(c,a*f),w*f,true)
        last=next
    star(last,w*3.8,.34,a,edge)
func leaf_card(p:Vector2,z:float,rot:float,a:float,c:Color,burn:float=0.):
    if z<.08 or a<.015 or burn>=.95:return
    var x=along(rot)*z*12.5
    var y=along(rot+PI*.5)*z*17.
    var low=p+y*(1.-burn*2.)
    var pts=[p-x-y,p+x-y,low+x,low-x]
    poly(pts,fade(INK,.84*a))
    ward_line(pts+[pts[0]],fade(c,.95*a),1.8*z)
    if burn<.42:
        draw_line(p-x*.66-y*.78,p+x*.66-y*.78,fade(edge,.72*a),1.,true)
        quartz(p-y*.08,z*3.7,z*7.,rot,a,c)
    if burn>.001:
        draw_line(low-x,low+x,fade(LIGHT,a),2.1,true)
        glow(low,Vector2(24.,17.)*z,BLAZE,.89*a)
func guard_plate(pos:Vector2,z:float,a:float,t:float,large:bool):
    # A kite profile with an inset bezel. A highlight travels up the outside edge.
    if z<.02 or a<.01:return
    var x=Vector2(48.,5.)*z
    var y=Vector2(-8.,72.)*z
    var shape=[-x-y*.50,-x*.36-y*.69,-y,x*.43-y*.69,x-y*.50,x*.78+y*.31,x*.49+y*.65,y,-x*.51+y*.64,-x*.83+y*.26]
    var vertices=[]
    for v in shape:vertices.append(pos+v)
    poly(vertices,fade(Color("#144d71"),.32*a))
    poly([pos-y,pos+x*.43-y*.69,pos+x-y*.50,pos+x*.78+y*.31,pos+x*.49+y*.65,pos+y],fade(SKY,.17*a))
    vertices.append(vertices[0])
    ward_line(vertices,fade(Color("#061e38"),a*.6),6.*z)
    ward_line(vertices,fade(SKY,a),3.*z)
    var interior=[]
    for v in vertices:interior.append(pos+(v-pos)*.89)
    ward_line(interior,fade(edge,.9*a),1.25*z)
    var central=pos-y*.08
    quartz(central,13.*z,31.*z,.11,a,SKY)
    var sweep=sin(PI*unit((t-.08)/.64))
    glow(central,Vector2(39.,62.)*z,SKY,.29*sweep*a)
    if not large:
        # Small facets in the bevel catch light in sequence.
        for sign_x in [-1.,1.]:
            var left=pos+x*(.72*sign_x)-y*.34
            var inner=pos+x*(.34*sign_x)-y*.12
            var low=pos+x*(.22*sign_x)+y*.47
            poly([left,inner,low],fade(SKY,.16*a))
            ward_line([left,inner,low],fade(edge,.78*a),1.32*z)
            for k in 3:
                var s=left.lerp(low,(k+.5)/3.)+x*.082*sign_x
                quartz(s,1.85*z,3.6*z,-.12,a*.95,edge)
        star(central,16.*z*sweep,.1,a)
    if large:
        lily(central,29.*z,t*.27,a,edge)
        for sign_x in [-1.,1.]:
            var prev=pos+x*sign_x*.07-y*.31
            for j in 4:
                var cur=pos+x*sign_x*(.34+j*.107)-y*(.42-.089*j)
                draw_line(prev,cur,fade(edge,.95*a),2.*z,true)
                prev=cur
    for j in [0,2,4,7]:
        star(vertices[j],z*(5.+4.*sin(t*PI+j*.61)),.26,a,edge)
    star(pos+x*(.77-.12*t)-y*(.89*t-.31),17.*z,.24,a)
func guard_fx(t:float,a:float):
    var locked=art=="skill_colossus"
    var reach=out(clock/cue)
    var impact_time=unit((clock-cue)/.26)
    var weight=1.+.105*sin(impact_time*TAU)*(1.-impact_time)
    var dest=body+Vector2((144. if locked else 125.)+14.*impact_time,-11.)
    var pos=grip.lerp(dest,reach)
    var scale_fx=reach*(1.36 if locked else 1.)*weight
    glow(pos,Vector2(75,105)*scale_fx,SEA,.68*a)
    if locked:
        var ring_pos=ground+Vector2(15,-26)
        sigil(ring_pos,116.*reach,.128,t*.79,.8*a,edge)
        for j in 5:
            var u=unit((clock-.06-j*.028)/.55)
            var p=ground+Vector2(-85.+j*38.,-25.)
            var rise=(140.+64.*sin(j*.77))*sin(PI*u)
            if rise<.3:continue
            var q=p-Vector2(0,rise)
            draw_line(p,q,fade(SKY,.25*a),4.,true)
            draw_line(p,q,fade(edge,.76*a),1.25,true)
            quartz(q,3.8,10.,.0,a,SKY)
    guard_plate(pos,scale_fx,a,t,locked)
    if impact_time>0. and impact_time<1.:
        var pulse_r=60.*scale_fx+36.*impact_time
        ring(pos,pulse_r,1.08,-1.32,2.77,fade(SKY,a*(1.-impact_time)),3.)
        spray(pos+Vector2(pulse_r*.78,-7.),impact_time,11,53.,a,MIST,30.)
func focus_fx(t:float,a:float):
    # Open three (four when upgraded) illuminated leaves, drifting back into the palm.
    var n=4 if upgraded else 3
    var p=chest+Vector2(51.,-28.)
    var h=unit(clock/(life*.90))
    var tilt=-.31+(.17*h)
    var hub=bloom+Vector2(61.,-28.)
    glow(hub,Vector2(94,62),SEA,.48*a)
    for j in n:
        var delta=float(j)-(n-1)*.5
        var f=unit((clock-j*.027)/(.8*life))
        var z=sin(f*PI)
        var d=hub+Vector2(delta*31.,delta*delta*6.-19.)
        var pos=arc_path(p,d.lerp(hub,-.66)-Vector2(0,57.),bloom+Vector2(4.,-7.),f)
        leaf_card(pos,(.52+.59*z)*(.92 if upgraded else 1.),tilt+delta*.30*z+f*.19,a*minf(z*3.,1.),SKY)
    ring(p,34.+88.*h,.69,PI+.85*t,PI*.92,fade(MIST,.72*a),1.45)
    star(eyes+Vector2(7,1),11.*pulse,.04,a,edge)
    for j in 8:
        var u=unit((clock-.053-j*.018)/.42)
        var z=sin(u*PI)
        var q=bloom+Vector2(-41.+j*13.,-88.+70.*u+12.*sin(j*2.+u*PI))
        star(q,(3.+j%3)*z,.75+t,a,SKY)
func shrug_fx(t:float,a:float):
    var s=out(clock/cue)
    var p=shoulder+Vector2(-17.,-6.)
    var r=unit((clock-.071)/.40)
    for j in 3:
        var c=p+Vector2(48.,49.)
        var angle=2.62+1.07*r+.11*j
        ring(c,(80.+j*9.)*s,.94,angle,.32+1.08*s,fade(SKY if j==1 else MIST,a*(.98-.15*j)),3.4-j)
    for j in 10:
        var u=unit((clock-.075-.012*j)/.34)
        var pos=p+Vector2(-(47.+48.*nrand(j))*u,-77.*sin(PI*u)+34.*nrand(j+.1))
        quartz(pos,(2.+j%4)*sin(u*PI),(8.+j%7)*sin(u*PI),j*.67-u*1.8,a,edge)
    star(p,28.*pulse,-.48,a)
    leaf_card(bloom+Vector2(31.+33.*r,-86.*r),.78,-.41+.88*r,a*sin(PI*r),edge)
func vitality_fx(t:float,a:float):
    var ritual=art=="skill_offer"
    var p=chest+Vector2(10,4)
    var after=unit((clock-cue)/(.59*life))
    var rise=sin(after*PI)
    var base=ground+Vector2(0,-28)
    if ritual:
        var r=out(t*3.9)*(113.-28.*after)
        sigil(base,r,.14,t*1.68,a,Color("#fec3cf"))
        ring(base,r+22.,.138,t*PI,TAU*.87,fade(ROSE,a),1.65)
        for j in 8:
            var u=unit((clock-.065-j*.019)/.51)
            var arc_height=(126.+55.*nrand(j+21.))
            var h=arc_height*sin(u*PI)
            var x=cos(j*2.4+u*2.)*(76.+j*7.)
            var m=base+Vector2(x,-h)
            if j%2==0:
                var o=base+Vector2(x,0)
                draw_line(o,m,fade(ROSE,.42*a),1.5,true)
            petal(m,(8.+j%5)*sin(PI*u),.41*j+u*4.,a*.94,ROSE)
        lily(p,38.*pulse,-t*.8,a,ROSE)
        glow(p,Vector2(90.,71.),RUBY,.68*pulse*a)
        for j in 3:
            var q=unit((clock-.24-j*.04)/.42)
            var to_pos=chest+Vector2(56.+24.*j,-78.+(j-1)*(j-1)*10.)
            leaf_card(p.lerp(to_pos,out(q)),sin(q*PI)*.88,(j-1.)*.45,a,ROSE)
    else:
        for j in 2:
            var v=unit(clock/cue)
            var c=p+Vector2(9.,-3.)
            var angle=PI*(.36+j)+v*1.78
            ring(c,14.+34.*(1.-v)+14.*after,1.,angle,2.53,fade(ROSE,a),1.8)
        star(p,31.*pulse,-.28,a,Color("#ffb3b6"))
        spray(p,after,11,76.,.88*a,ROSE,-12.)
    # Two or three energy motes lift away separately.
    for i in (2 if ritual or not upgraded else 3):
        var u=unit((clock-cue-i*.042)/(.54*life))
        var d=Vector2(1. if i%2 else -1.,1.)
        var q=p+Vector2(80.+9.*i,-102.+17.*i)*d
        comet(p,p+Vector2(136.,-19.)*d,q,u,2.9,ROSE,a)
        var s=sin(u*PI)
        if s>.05:
            var pos=arc_path(p,p+Vector2(136.,-19.)*d,q,u)
            quartz(pos,5.5*s,10.*s,.19,a,CITRINE)
    if ritual and rise>0.:
        ring(p,32.+after*82.,1.05,-.52-t*2.,2.9,fade(ROSE,a*rise),1.8)
func consume_fx(t:float,a:float):
    var pact=art=="skill_pact"
    var p=bloom+Vector2(43.,-21.)
    var v=unit(clock/cue)
    var burn=unit((clock-cue+.035)/.238)
    var h=sin(PI*unit((clock-.095)/.52))
    if pact:
        var q=p+Vector2(12.,0.)
        q.x=maxf(q.x,eyes.x+63.)
        # Contract and a bright wax seal folding in on one another.
        glow(q,Vector2(75.,73.),RUBY,.61*h*a)
        ring(q,40.*v,1.,t*1.8,TAU*unit(t*2.6),fade(CITRINE,a),1.4)
        ring(q,44.*v,1.,-t*2.,TAU*unit(t*2.3),fade(BLAZE,a*.8),2.7)
        leaf_card(q,minf(1.56,v*2.),-.26+v*.48,a,CITRINE,burn)
        lily(q,20.*pulse,t*1.13,a,RUBY)
        for j in 4:
            var delta=unit((clock-.195-.021*j)/.30)
            flame(q+Vector2((j-1.5)*10.,20.-delta*33.),10.*h,52.*sin(delta*PI),delta,j,ROSE if j%2 else BLAZE,a*.88)
        for i in (3 if upgraded else 2):
            var u=unit((clock-.32-.039*i)/.31)
            var dst=body+Vector2(-28.+40.*i,-8.)
            var mid=q+Vector2(85.-37.*i,-74.)
            comet(q,mid,dst,u,1.72,CITRINE,.89*a)
            leaf_card(arc_path(q,mid,dst,u),sin(PI*u)*.69,(i-1)*.37+u*.66,a,CITRINE)
    else:
        var base=ground+Vector2(0,-15.)
        var count=clampi(units,1,5)
        for j in count:
            var f=(float(j)+.5)/count-.5
            var q=base+Vector2(235.*f,-97.-28.*cos(f*4.))
            var u=unit((clock-.06-j*.017)/.41)
            var w=out(u)
            var where=arc_path(q,base+Vector2(241.*f,-231.),p,w)
            if units>0:leaf_card(where,1.08*sin(u*PI),f*.94+u*.27,a,CITRINE,unit((u-.32)*1.72))
            var rr=unit((clock-.2-j*.026)/.46)
            var pos=base+Vector2(279.*f-29.*rr,-43.*rr)
            var s=sin(rr*PI)
            var height=(77.+46.*nrand(j))*s
            glow(pos-Vector2(0,height*.42),Vector2(41.,84.)*s,BLAZE,a*.66*s)
            flame(pos,20.*s,height,rr,j*.67,ROSE if j%2 else BLAZE,a*.80)
            flame(pos-Vector2(0.,height*.025),10.*s,height*.74,rr,j*.67+.35,CITRINE,a*.93)
            flame(pos,5.*s,height*.46,rr,j*.67-.35,LIGHT,a*.95)
            if s>.01:
                ring(pos,19.*s,.24,0,TAU,fade(CITRINE,s*a),1.5)
                star(pos-Vector2(3.,height*.73),9.*s,j,a,CITRINE)
                var smoke=Vector2(nrand(21.+j)*23.-12.,-31.*rr-height)
                petal(pos+smoke,8.*s,1.3+rr*4.,s*a,BLAZE)
            if units>0:
                var later=unit((clock-.35-j*.024)/.36)
                var b=pos.lerp(p,.18)+Vector2(11.,-133.*out(later))
                leaf_card(b,.89*sin(later*PI),f*1.16,a,CITRINE if upgraded else edge)
        flame(p+Vector2(4,9),20.*h,74.*h,t,t*3.,BLAZE,.91*a)
        glow(p,Vector2(73,76),BLAZE,h*.5*a)
    spray(p,unit((clock-cue)/.32),14,94.,a,CITRINE,30.)
    star(p,pulse*23.,-.2,a)
func wind_fx(t:float,a:float):
    var p=body+Vector2(5.,-10.)
    var center_low=ground+Vector2(0,-46)
    var u=unit(clock/life)
    var v=unit(clock/cue)
    for i in 3:
        var w=unit((clock-.038*i)/(.82*life))
        var base=center_low+Vector2(0.,-145.*w-21.*i)
        var r=(68.+61.*sin(w*PI))*(.45+.55*out(v))
        var c=edge if i==1 else SKY
        var angle=(TAU*(w+.15*i)+.38)
        var len_arc=(.65+2.88*sin(PI*w))
        ring(base,r,.29,angle,len_arc,fade(c,a*(1.-w*.48)),2.4-i*.35)
        ring(base,r-4.,.29,angle-.1,len_arc*.82,fade(SKY,.58*a),1.15)
        var mark=base+along(angle+len_arc)*Vector2(r,r*.29)
        star(mark,12.*sin(w*PI),-.3,a,edge)
    for j in 12:
        var q=unit((clock-.013*j)/.57)
        var pos=center_low+Vector2((101.+31.*nrand(j))*cos(j*4.3+q*5.72),-q*178.+27.*sin(q*4.7+j*1.7))
        petal(pos,(5.+j%4)*sin(q*PI),q*4.+2.*j,a,SKY if j%2 else ROSE)
    if units!=0:
        for j in mini(units,6):
            var w=unit((clock-.15-.041*j)/.31)
            var d=along(j*2.39-.48)
            var q=arc_path(p+d*Vector2(133.,92.),p+d.orthogonal()*110.,p+Vector2(104,0),w)
            quartz(q,7.*sin(PI*w),13.*sin(PI*w),1.53*w,a,SKY)
        var s=sin(unit((clock-.245)/.48)*PI)
        guard_plate(p+Vector2(115.,-11.),.76*out(v),s*a,u,false)
func intimidate_fx(t:float,a:float):
    var rule=art=="skill_rule"
    var q=bloom+Vector2(27.,-15.)
    if rule:
        q.x=maxf(q.x,eyes.x+70.)
        q.y=minf(q.y,chest.y+9.)
    var before=out(clock/cue)
    var hue=CITRINE if rule else ROSE
    var amp=sin(PI*unit((clock-.073)/.35))
    var f=eyes+Vector2(4,0)
    glow(f,Vector2(44.,15.),RUBY,.81*amp*a)
    diamond(f,64.*amp,1.42,-.11,fade(ROSE,a))
    star(f,14.*amp,-.12,a,LIGHT)
    if rule:
        lily(q,26.*before,t*.9,a,CITRINE)
        ring(q,33.*before,1.,t,TAU*.92,fade(GOLD,a),1.9)
        var rise=unit((clock-cue)/.47)
        for i in 3:
            var z=sin(PI*rise)
            var p=ground+Vector2((i-1)*63.,-22.-186.*rise)
            quartz(p,6.*z,23.*z,.08,a,CITRINE)
            if z>.03:draw_line(p,p+Vector2(-4,57.*z),fade(GOLD,.68*a),1.45,true)
    else:
        for i in 3:
            var fade_t=unit((clock-.15-i*.047)/.29)
            var r=32.+out(fade_t)*75.
            ring(q,r,1.3,-.72,.99,fade(ROSE,sin(fade_t*PI)*a),2.7-i*.4)
        star(q,pulse*17.,.1,a,PALE)
    if not is_instance_valid(victim) or not victim.is_inside_tree() or not victim.is_visible_in_tree():return
    var box=victim.get_global_rect()
    var at=to_local(box.get_center())+Vector2(0,-minf(35.,box.size.y*.12))
    var v=unit((clock-cue+.06)/(.5*life))
    var hit=sin(v*PI)*a
    if hit<.009:return
    var r=(36.+18.*out(v))*(1. if rule else .89)
    glow(at,Vector2(78.,73.),GARNET,.72*hit)
    if rule:
        # Mark only the selected enemy. A gilded crown folds into a red crest.
        var pts=[Vector2(-1.,-.63),Vector2(-.44,-.14),Vector2(0.,-1.02),Vector2(.44,-.14),Vector2(1.,-.63),Vector2(.68,.44),Vector2(-.68,.44)]
        var vertices=[]
        for p in pts:vertices.append(at+p*r)
        poly(vertices,fade(GARNET,.46*hit))
        ward_line(vertices+[vertices[0]],fade(hue,hit),2.65)
        for j in [0,2,4]:star(vertices[j],11.,.15,hit,hue)
        diamond(at+Vector2(0,.64*r),.72*r,2.,.0,fade(GOLD,hit))
        quartz(at,6.,14.,0.,hit,ROSE)
    else:
        var lid=sin(PI*v)
        for j in [-1,1]:
            var ls=[]
            for i in 25:
                var pos=float(i)/24.
                ls.append(at+Vector2((pos*2.-1.)*r*1.37,j*r*.49*lid*sin(pos*PI)))
            ward_line(ls,fade(INK,hit),5.)
            ward_line(ls,fade(ROSE,hit),2.1)
        quartz(at,7.,24.*lid,.0,hit,ROSE)
        star(at,12.*lid,.3,hit)
        for j in [-1.,1.]:
            ring(at,r*1.46,.91,(0. if j>0 else PI)-.46,.92,fade(ROSE,.86*hit),1.6)
    spray(at,v,8,79.,hit,hue)
func arm_fx(t:float,a:float):
    var d=tip-grip
    var u=unit((clock-.087)/.365)
    var P=grip.lerp(tip,u)
    var angle=d.angle()
    var flash=sin(u*PI)
    draw_line(grip,P,fade(GOLD,.41*a),7.4,true)
    draw_line(grip,P,fade(LIGHT,.94*a),2.3,true)
    glow(P,Vector2(49.,44.),GOLD,.69*a*flash)
    star(P,31.*flash,angle,a,LIGHT)
    for i in 7:
        var q=unit((clock-.09-i*.043)/.218)
        var pos=grip.lerp(tip,.097+.139*i)+d.normalized().orthogonal()*sin(q*PI)*24.*(-1. if i%2 else 1.)
        quartz(pos,3.5*sin(q*PI),7.5*sin(q*PI),angle+.62,a,GOLD)
    for i in (3 if upgraded else 1):
        var z=unit((clock-.265-i*.038)/.282)
        var pos=chest+Vector2(65.+31.*i,-11.-71.*out(z))
        leaf_card(pos,1.07*sin(z*PI),.25*i+.06,a,CITRINE)
        if z>.08:star(pos,13.*sin(z*PI),0.,a)
func grit_fx(t:float,a:float):
    var v=unit((clock-.083)/.388)
    var base=ground+Vector2(0,-23.)
    var p=body+Vector2(57.,-1.)
    var z=out(clock/cue)
    ring(base,103.*z,.125,0.,TAU,fade(SKY,a*(1.-v*.54)),2.7)
    for j in 5:
        var u=unit((clock-.06-.024*absf(j-2.))/.42)
        var h=sin(PI*pow(u,.71))
        var at=base+Vector2(43.+j*23.,-h*(45.+21.*sin(j*.79)))
        quartz(at,(11.+j%2*3.)*h,(48.+j%2*17.)*h,.19*(j-1.),a,edge if j==2 else SKY)
    var card_pos=p+Vector2(26.*(1.-v),-64.*out(v))
    leaf_card(card_pos,.97, .17+.27*v,a,edge,unit(v*2.3))
    spray(p,v,12,73.,a,SKY,21.)
    star(p,20.*pulse,-.17,a)
func draw_skill():
    var t=unit(clock/life)
    var a=smoothstep(0.,.065,clock)*(1.-smoothstep(.64,1.,t))
    if visible_after>0.:a*=1.-smoothstep(0.,.063,clock-visible_after)
    if a<.009:return
    pulse=sin(PI*unit((clock-cue+.086)/.203))
    match art:
        "skill_guard","skill_colossus":guard_fx(t,a)
        "skill_focus":focus_fx(t,a)
        "skill_shrug":shrug_fx(t,a)
        "skill_blood","skill_offer":vitality_fx(t,a)
        "skill_pact","skill_stoke":consume_fx(t,a)
        "skill_wind":wind_fx(t,a)
        "skill_rule","skill_tremble":intimidate_fx(t,a)
        "skill_arms":arm_fx(t,a)
        "skill_taunt":invite(t,a)
        "skill_grit":grit_fx(t,a)
    var since=clock-block_at
    if since>=0. and since<.215:
        var f=since/.215
        var z=sin(f*PI)
        var p=body+Vector2(66.+47.*out(f),-10.+(block_index%3-1)*17.)
        if art=="skill_wind":
            comet(body+Vector2(-23.,26.),body+Vector2(49.,-93.),p,f,2.7,SKY,a)
        else:
            glow(p,Vector2(33.,45.),SKY,.27*z*a)
            star(p,12.*z,-.31,a,MIST)

# Shared card effects. The calls use the card owner's actual block and the
# attack command's beat index, including any additional hits from other sources.
func invite(t:float,a:float):
    var r=(40.+29.*out(clock/.236))*(1.-.18*t)
    var p=Vector2(maxf(bloom.x+52.,eyes.x+86.),chest.y+16.)
    var hue=ROSE.lerp(CITRINE,pulse*.68)
    var open=out(t*3.8)
    glow(p,Vector2.ONE*r*1.51,GARNET,.59*a)
    glow(eyes,Vector2(29.,6.),RUBY,.54*a)
    star(eyes,8.6*pulse,.2,a,PALE)
    ring(p,r,.98,-PI*.5,TAU*open,fade(GOLD,a),1.75)
    ring(p,r-5.,.98,-PI*.5,-TAU*open,fade(ROSE,a),1.)
    for i in 8:
        var angle=TAU*i/8.+.44*open
        var piece=p+along(angle)*r*.71
        diamond(piece,r*.26*open,r*.107,angle,fade(RUBY,.8*a))
        diamond(piece,r*.19*open,r*.045,angle,fade(hue,.79*a))
        var v=p+along(angle-.337)*r*.43
        var w=p+along(angle+.337)*r*.43
        ward_line([p,v,piece,w,p],fade(GOLD,.71*a),1.07)
    lily(p,r*.359,open*.52,a,ROSE)
    if not is_instance_valid(victim) or not victim.is_inside_tree():return
    var at=to_local(victim.get_global_rect().get_center())
    var v=unit((clock-cue+.06)/.43)
    if v<=0. or v>=1.:return
    var m=sine(v)*a
    var u=out(v*1.89)
    comet(p,p.lerp(at,.5)+Vector2(0.,-84.),at,u,2.6,ROSE,m)
    if v>.23:
        ring(at,40.+v*23.,1.,v*3.,TAU*minf(1.,v*2.1),fade(ROSE,m),1.7)
        star(at,18.*m,.15,m,PALE)
        for j in range(3):diamond(at+along(j*2.094+v)*54.,14.,4.,j*2.094+v,fade(GOLD,m))
func slam_rush(t:float):
    var z=clampf(sqrt(block_charge/48.),0.,1.32)
    var go=out(clock/.158)
    var k=smoothstep(.0,.069,clock)*(1.-smoothstep(.46,1.,t))
    var p=body+Vector2(49.+53.*go,-16.)
    var hue=SKY.lerp(LIGHT,z*.61)
    glow(p,Vector2(84.,139.),SKY,(.17+.33*z)*k)
    for j in range(3+reprise_grade):
        var q=p+Vector2(-13.,(j-2.5)*21.)
        var n=unit(t*1.75-j*.079)
        var s=q-Vector2((56.+81.*n)*go,-7.)
        draw_line(s,q,fade(hue,k*.68*sine(n)),1.65,true)
        star(s,6.*sine(n),.13,k,hue)
    guard_plate(p,(1.11+.28*z)*go,k,t,false)
    ring(p,65.*go,.99,-1.54,2.79,fade(hue,(.21+.57*z)*k),1.5+z*2.4)
    diamond(p,19.*go,10.*go,-1.47,fade(ROSE,k*.77))
    star(p,17.*go,.1,k,hue)
func slam_burst(t:float):
    var z=clampf(sqrt(block_charge/48.),0.,1.34)
    var k=1.-smoothstep(.13,1.,t)
    var r=(39.+78.*out(t))*(.83+.29*z)
    glow(Vector2.ZERO,Vector2.ONE*r*1.42,SKY,k*(.55+.18*z))
    ring(Vector2.ZERO,r,.81,0.,TAU,fade(SKY,k),1.5+z*2.)
    ring(Vector2.ZERO,r*.79,.86,-PI*t,4.6,fade(LIGHT,k*.92),1.45)
    shatter(Vector2.ZERO,t,6+3*reprise_grade,100.+41.*z,SKY)
    star(Vector2.ZERO,53.*k,.1,k,MIST)
    for i in 3:
        diamond(Vector2(-30.+t*46.,41.*(i-1)),(93.+15.*z)*k,3.5*k,-.071,fade(PALE,k))
func pyre_launch(t:float):
    var k=1.-smoothstep(.39,1.,t)
    var f=unit(clock/.153)
    var p=Vector2(-34.,-132.)+along(-2.98+fposmod(.52*beat,2.26))*Vector2(131.,146.)
    var q=palm+Vector2(53.,-7.)
    var u=out(f)
    var r=arc_path(p,p+Vector2(75.,-44.),q,u)
    glow(r,Vector2.ONE*57.,RUBY,k*.74)
    flame(r,18.,41.,t,beat,BLAZE,k)
    comet(p,p+Vector2(75.,-62.),q,u,3.2,GOLD,k)
    var end=q+Vector2(96.*out((t-.37)/.58),-14.*sin(PI*t))
    stroke(end,-.16,86.*sine((t-.23)*1.42),8.,k,GOLD)
    star(q,19.*sine(t*1.35),.46,k,LIGHT)
func pyre_burst(t:float):
    var k=1.-smoothstep(.37,1.,t)
    var p=Vector2(19.*sin(beat*2.34),26.-(beat%3)*19.)
    var origin=to_local(hero.global_position+Vector2(100.,-144.)*absf(hero.global_scale.y)/NATIVE)
    var b=origin.lerp(p,.5)+Vector2(-42.,-64.-44.*sin(beat*2.18))
    var u=unit(.69+t*1.85)
    comet(origin,b,p,u,4.6,BLAZE,k)
    var hue=GOLD.lerp(ROSE,fmod(beat*.26,1.))
    glow(p,Vector2(118.,98.),RUBY,k*.69)
    ring(p,22.+65.*out(t),.87,-1.+t,4.9,fade(GOLD,k),1.48)
    for i in 4:
        var x=p+along(i*1.57+beat*.8)*(9.+27.*out(t))
        flame(x,17.*k,(69.+15.*sin(i+beat))*k,t,beat+i,BLAZE,k)
    star(p,31.*k,.14+beat*.68,k,LIGHT)
    spray(p,t,5+3*reprise_grade,118.,k,hue,.34)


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
const ASTER_ANCHORS={"pelvis":"a3_hips","front_foot":"a3_toeF","free_hand":"a3_palm","eye_attachment":"a3_gaze","head":"a3_pins","torso":"a3_sternum","sword_upper":"a3_shoulderR","free_cast_shoulder":"a3_shoulderL","root":"a3_root","sword":"a3_sword"}
func marker(key:String,at:Vector2=Vector2.ZERO)->Vector2:
    if ASTER_ANCHORS.has(key):
        key="a3_fingers" if key=="free_hand" and at.x < -75 else ASTER_ANCHORS[key]
        at=Vector2.ZERO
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
        transition=(art=="power_crown" and active in ["witch_transform","a3_crown_iron","a3_crown_swift","a3_crown_swift_iron"])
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
            pos.y=maxf(pos.y+11.,eyes.y+79.)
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
            coronet(pos,(42.+29.*h)*z,a*(1.-smoothstep(.43,.635,clock) if transition else 1.),t*.85)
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

