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
func _ready():
    if not is_instance_valid(hero):
        queue_free()
        return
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
    ghosts.append([echo,clock])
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
                if t>=1.:row[0].hide()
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

