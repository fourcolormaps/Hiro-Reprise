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
func prepare_ink(dust:bool):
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
    if dust:prepare_ash()
    else:ash_clouds.clear()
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
        if lumen_only:lumen_pose()
        elif power_visual:call("read_power_pose")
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
var n1_shield:bool=false
var aster_edge_done:bool=false
func read_pose():
    if not is_instance_valid(hero):return
    var sk:Object=hero.call("get_skeleton")
    var st:Object=hero.call("get_animation_state")
    if not sk or not st:return
    var entry:Object=st.call("get_current",0)
    if not entry:return
    var anim:Object=entry.call("get_animation")
    var current:String=anim.call("get_name") if anim else ""
    const ASTER_FRAMES={"pommel":25,"anger":18,"headbutt":22,"slam":29,"thunder":33,"bash":30,"strike":20,"break":27,"unrelenting":23,"pair":23,"pair_return":17,"challenge":31,"challenge_rise":18,"thrash":22,"thrash_fall":15,"thrash_rise":16,"tear":25,"tear_up":16,"tear_down":15,"conflagration":29,"conflagration_press":16,"conflagration_lift":17,"fiend":32,"fiend_return":18,"fiend_ignite":17,"skill_guard":20,"skill_shrug":18,"skill_grit":24,"skill_colossus":32,"skill_taunt":27,"skill_tremble":26,"skill_rule":31,"skill_focus":29,"skill_arms":28,"skill_blood":27,"skill_offer":29,"skill_pact":30,"skill_stoke":31,"skill_wind":33,"power_bastion":34,"power_stone":23,"power_anchor":32,"power_glass":24,"power_vicious":31,"power_cruelty":30,"power_stampede":23,"power_juggle":29,"power_rupture":26,"power_inferno":28,"power_inflame":23,"power_pyre":32,"power_mantle":28,"power_embrace":32,"power_crown":32,"aster_release":10,"step_skill_guard":20,"n1_instant_pair":23,"ash":26,"howl":31,"late_skill_guard":20,"skill_havoc":17,"skill_cascade":24,"skill_plain":21,"power_plain":27}
    var action:String=current.trim_prefix("hiro_").trim_prefix("witch_").trim_prefix("strength_")
    var aster:bool=current.begins_with("hiro_") and ASTER_FRAMES.has(action) and (action==phase or (is_skill and action in ["step_skill_guard","late_skill_guard"]) or (not is_skill and action in ["n1_instant_pair","aster_release"]))
    if not aster and (not current.begins_with("hiro_") or not current.ends_with("_"+phase)):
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
    if aster:
        body=point("a3_hips")
        grip=point("a3_sword")
        tip=point("a3_tip")
        if art=="pommel":grip+=(grip-tip).normalized()*23.6
        eyes=point("a3_gaze")
        heel=point("a3_toeF")
        chest=point("a3_sternum")
        shoulder=point("a3_shoulderR")
        ground=point("a3_root")
        palm=point("a3_palm")
        bloom=point("a3_fingers")
        var pose_hit:float=float(ASTER_FRAMES.get(action,24))/60.
        # Time inside the attack differs from wall time since selection.
        # The trail uses the current blade frame. Light intensity uses the
        # real arrival, including the wait of a heavy card or short draw.
        if not is_skill and now<pose_hit:
            var speed_now:float=maxf(.001,float(entry.call("get_time_scale")))
            cue=clampf(clock+(pose_hit-now)*rate/speed_now,.065,.285)
        if not is_skill and art=="slam":
            n1_shield=true
            body=point("a3_elbowL").lerp(point("a3_wristL"),.31)
        elif not is_skill and not magic and art not in ["headbutt","pommel"] and now>pose_hit-.085 and now<pose_hit+.074 and now>last_time+.003:
            # Close a travelling edge on deceleration or reversal. Preserve
            # its last world-space position instead of tracing the recovery.
            if now>pose_hit+.012 and trail.size()>1:
                var velocity:Vector2=tip-trail[-1][2]
                var prior_motion:Vector2=trail[-1][2]-trail[-2][2]
                if velocity.dot(prior_motion)<.08*velocity.length()*prior_motion.length() or velocity.length_squared()<prior_motion.length_squared()*.125:
                    aster_edge_done=true
            if not aster_edge_done:trail.append([clock,grip,tip])
        if echoes and heavy and next_echo<2 and now>pose_hit-.087+.044*next_echo and now<pose_hit+.04:
            ghost(now)
            next_echo+=1
        last_time=now
        return
    # Called from the original read_pose once the actor, track and skeleton
    # are validated. The prop shortens through the front view. Sample its two
    # physical endpoints instead of transforming a fixed-length guide.
    if current in ["hiro_skill_guard","hiro_step_skill_guard"]:
        body=point("n1_pelvis")
        grip=point("n1_inlay")
        tip=point("n1_end")
        chest=point("n1_chest")
        shoulder=point("n1_upper")
        ground=point("n1_root")
        last_time=now
        return
    # Pilot batch. The timeline already contains the player's wind-up.
    # Never read a hidden legacy bone or continue the trail on a different clip.
    if current in ["hiro_pommel","hiro_anger","hiro_headbutt","hiro_slam","hiro_thunder"]:
        body=point("n1_pelvis")
        grip=point("n1_inlay")
        tip=point("n1_end")
        eyes=point("n1_head",Vector2(42,-52))
        heel=point("n1_lead_sole",Vector2(-35,60))
        chest=point("n1_chest")
        shoulder=point("n1_upper")
        ground=point("n1_root")
        if current=="hiro_pommel":
            grip=grip+(grip-tip).normalized()*11.
        elif current=="hiro_anger" and now>0.300000-.085 and now<0.300000+.128 and now>last_time+.003:
            trail.append([clock,grip,tip])
        elif current=="hiro_slam":
            # Keep the rear rim just at the braced wrist, below the eyes.
            # The original kite grows with Block. Follow its width as well.
            n1_shield=true
            var brace=chest.lerp(shoulder,.42)
            var width=clampf(sqrt(block_charge/48.),0.,1.32)
            body=Vector2(maxf(brace.x-6.,grip.x-48.+11.*width),brace.y+32.)
        last_time=now
        return
    if current in ["hiro_strike", "hiro_pair", "hiro_pair_return", "hiro_bash"]:
        var crossing:float=(10.0 if current=="hiro_pair_return" else 38.0 if current=="hiro_bash" else 33.0)/60.0
        grip=point("n1_inlay")
        tip=point("n1_end")
        if now>crossing-.082 and now<crossing+.121 and now>last_time+.003:
            trail.append([clock,grip,tip])
        last_time=now
        return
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
    for key in ["witch_horn_left","witch_horn_right"]:sk.call("set_attachment",key,"")
    var name_prefix="hiro_" if skin=="default" else "hiro_"+skin+"_"
    var shot:String=name_prefix+phase
    if skin in ["default","strength","witch"]:
        var src=hero.call("get_animation_state").call("get_current",0)
        if src:shot=src.call("get_animation").call("get_name")
    st.call("set_animation",shot,false,0)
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
    clock+=lumen_elapsed(dt)
    if clock>=life or not is_instance_valid(hero) or not hero.is_inside_tree():
        queue_free()
        return
    if lumen_only:
        if not target:lumen_pose()
    elif power_visual:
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
    if target and not lumen_id.is_empty():lumen_fit()
    if lumen_only:
        lumen_draw()
        return
    if power_visual:
        if last_time>=0.:call("draw_power")
    elif target:impact()
    elif is_skill and last_time>=0.:
        draw_skill()
    elif last_time>=0.:
        release()
    if not lumen_id.is_empty() and (target or last_time>=0.):lumen_draw()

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
        if skin in ["default","strength","witch"]:
            alpha*=1.-smoothstep(.012,.072,clock-last[0])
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
        if skin in ["default","strength","witch"]:
            p=grip+Vector2(1.5,0.)
            diamond(p+Vector2(17.*a,0.),40.*a,2.7,.035,fade(GOLD,a*.69))
        else:diamond(p,81.*a,3,.035,fade(GOLD,a*.69))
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
    p.x=maxf(p.x,eyes.x+51.)
    var h=unit(clock/(life*.90))
    var tilt=-.31+(.17*h)
    var hub=bloom+Vector2(61.,-28.)
    hub.x=maxf(hub.x,eyes.x+(108. if upgraded else 89.))
    glow(hub,Vector2(94,62),SEA,.48*a)
    for j in n:
        var delta=float(j)-(n-1)*.5
        var f=unit((clock-j*.027)/(.8*life))
        var z=sin(f*PI)
        var d=hub+Vector2(delta*31.,delta*delta*6.-19.)
        var pos=arc_path(p,d.lerp(hub,-.66)-Vector2(0,57.),bloom+Vector2(9.,-5.),f)
        if absf(pos.y-eyes.y)<49.:pos.x=maxf(pos.x,eyes.x+39.)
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
    var p=shoulder+Vector2(-42.,9.)
    var r=unit((clock-.071)/.40)
    for j in 3:
        var c=p+Vector2(39.,49.)
        c.x=minf(eyes.x-58.,c.x)
        var angle=2.62+1.07*r+.11*j
        ring(c,(80.+j*9.)*s,.94,angle,.32+1.08*s,fade(SKY if j==1 else MIST,a*(.98-.15*j)),3.4-j)
    for j in 10:
        var u=unit((clock-.075-.012*j)/.34)
        var pos=p+Vector2(-(47.+48.*nrand(j))*u,-77.*sin(PI*u)+34.*nrand(j+.1))
        quartz(pos,(2.+j%4)*sin(u*PI),(8.+j%7)*sin(u*PI),j*.67-u*1.8,a,edge)
    star(p,28.*pulse,-.48,a)
    leaf_card(bloom+Vector2(31.+33.*r,-86.*r),1.17,-.41+.88*r,a*sin(PI*r),edge)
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
    if n1_shield:
        p=body+Vector2((53.+14.*z)*go+4.,-7.)
    var hue=SKY.lerp(LIGHT,z*.61)
    glow(p,Vector2(84.,139.),SKY,(.17+.33*z)*k)
    for j in range(3+reprise_grade):
        var q=p+Vector2(-13.,(j-2.5)*21.)
        var n=unit(t*1.75-j*.079)
        var s=q-Vector2((56.+81.*n)*go,-7.)
        if n1_shield:
            s.x=maxf(s.x,maxf(eyes.x+26.,palm.x+3.))
            if s.x>=q.x-1.:continue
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
    if skin in ["default","strength","witch"]:
        if phase=="fiend_return":
            q=grip.lerp(tip,.73)
            p=body+Vector2(12.,60.)
        else:
            q=bloom+Vector2(28.,-3.)
            p=Vector2(-85.,-87.-33.*float(beat%3))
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

# The card renderer uses Combat.gd's local projection. Normal, strength and
# witch share deterministic timing. No engine timeouts or global RNG.
var lumen_id:String=""
var lumen_role:String=""
var lumen_grade:int=0
var lumen_only:bool=false
var lumen_known:bool=false
var lumen_box:Rect2
var lumen_aim:Vector2
var lumen_space:float=1.
var lumen_fit_draw:Vector3=Vector3(1.,1.,0.)
var lumen_charge:int=0
var lumen_stored:float=0.
var lumen_stop_at:float=1.e7
var lumen_cancel:float=0.
var lumen_locked:bool=false
var lumen_draws:int=0
var lumen_last:float=-1.
var lumen_t0:Vector2
var lumen_body:Vector2
var lumen_end:Vector2
var lumen_hand:Vector2
var lumen_floor:Vector2
var lumen_trace:Array[Vector2]=[]
var lumen_reduced:bool=false
var lumen_scale:float=1.
var lumen_opacity:float=1.
var lumen_hot:Color
var lumen_deep:Color
var lumen_rim:Color
const L_SMOKE=Color("#cbb8b1")
const L_IVORY=Color("#fff3d7")
const L_FIRE=Color("#ff6d42")
const L_VIOLET=Color("#ad80ff")
const L_CLARET=Color("#a3073b")
const L_PLUM=Color("#381337")
const L_NIGHT=Color("#170e2b")
const L_AZURE=Color("#89eafc")
const L_BRASS=Color("#f8bf68")
const L_MINT=Color("#7affdb")
const L_BONE=Color("#f6e9ff")
const L_RUBY=Color("#ff2358")
const L_MAUVE=Color("#f58aff")
const L_RADIANT=Color("#fffcec")

# A new strike may be added immediately after a loading spike. The
# engine reports the preceding frame's full delta, including time when
# this mark did not yet exist. Preserve its bright edge for the first
# two draws. Do not pause the clock if the actor moves off-screen.
func lumen_elapsed(dt:float)->float:
    if target and lumen_role=="hit" and lumen_draws<2:
        return minf(dt,.034)*rate
    return dt*rate

func lumen_configure(code:String,role:String,alone:bool,known:bool,rect:Rect2,charge:int,plus:bool,moment:float):
    lumen_id=code
    lumen_role=role
    lumen_only=alone
    lumen_known=known
    lumen_box=rect
    lumen_grade=2 if skin=="witch" else 1 if skin=="strength" else 0
    lumen_charge=charge
    lumen_reduced=reprise_grade<2 or rate>1.5
    lumen_scale=[1.,1.115,1.24][lumen_grade]
    lumen_opacity=(.82 if lumen_reduced else 1.)*(.87 if beat>=2 else 1.)
    lumen_hot=[L_RUBY,Color("#ff702c"),Color("#fb205d")][lumen_grade]
    lumen_deep=[Color("#74183c"),Color("#a42b23"),Color("#3d0f49")][lumen_grade]
    lumen_rim=[Color("#ffe4d2"),Color("#ffdd7e"),Color("#ffa8e7")][lumen_grade]
    upgraded=plus
    if role=="hit" and code=="TEAR_ASUNDER":life=.345 if rate<=2. else .33
    if not alone:return
    tint=lumen_hot
    edge=lumen_rim
    seed_angle=fmod(float(code.hash()%131)*.073+.81*beat+rect.position.x*.001,TAU)
    cue=clampf(moment,.115,.40)
    match role:
        "spent":life=.49+.037*lumen_grade
        "gather":
            life=1.e7
            cue=.36
        "edge":
            life=cue+.32+.035*lumen_grade
            if code=="HOWL_FROM_BEYOND":life=cue+.50
            if code=="ASHEN_STRIKE":life=cue+.33
        "hit":
            life=.44+.043*lumen_grade
            if code in ["BLUDGEON","MIDNIGHT","HOWL_FROM_BEYOND","PACTS_END","ASHEN_STRIKE","STOMP"]:life+=.112
            if code in ["SWORD_BOOMERANG","WHIRLWIND","SPITE","DISMANTLE"]:life=.335+.03*lumen_grade
            if code in ["PERFECTED_STRIKE","CINDER"]:life+=.197
            if rate>2.:life=.33
        "spell":
            life=cue+.53+.045*lumen_grade
            if code in ["HAVOC","CASCADE"]:life=cue+.43
            if code in ["IMPERVIOUS","FLAME_BARRIER","BLOOD_WALL"]:life=cue+.63
        "power","aura":
            life=cue+.61+.057*lumen_grade
        "keep":
            life=1.e7
            rate=1.
    if role=="spell" or role=="power":is_skill=true

func lumen_stop(confirmed:bool):
    if lumen_role!="gather":return
    # Wait for the queued play if confirmed. Cancelling can never produce a hit.
    lumen_stop_at=minf(lumen_stop_at,clock+(1.35 if confirmed else 0.))
    life=minf(life,lumen_stop_at+.145)

func lumen_handoff():
    hide()
    queue_free()

func lumen_pose():
    if not is_instance_valid(hero) or not hero.is_inside_tree():return
    if lumen_role=="keep":
        keep_pose()
        return
    if lumen_locked:return
    var sk:Object=hero.call("get_skeleton")
    if not sk:return
    if pose_skeleton!=sk:
        pose_handles.clear()
        pose_skeleton=sk
    var a:Object=hero.call("get_animation_state").call("get_current",0)
    var current:String=a.call("get_animation").call("get_name") if a else ""
    if current.ends_with("die") or current.contains("stagger") or current.contains("death_") or current.contains("n1_hurt"):
        if lumen_role=="gather":lumen_stop(false)
        elif clock>.016:life=minf(life,clock+.088)
        if lumen_draws>0:
            lumen_locked=true
            return
    ground=point("a3_root")
    heel=point("a3_toeF")
    grip=point("a3_sword")
    tip=point("a3_tip")
    eyes=point("a3_gaze")
    chest=point("a3_sternum")
    palm=point("a3_palm")
    bloom=point("a3_fingers")
    body=point("a3_hips")
    shoulder=point("a3_shoulderR")
    if lumen_last<0.:
        lumen_t0=tip
        lumen_body=body
        lumen_floor=ground
        lumen_hand=bloom
        lumen_aim=to_local(lumen_box.get_center()) if lumen_box.size.x>0. else body+Vector2(375.,-33.)
    if lumen_role=="edge" and clock>=cue-.125 and clock<=cue+.045:
        if lumen_trace.is_empty() or lumen_trace[-1].distance_squared_to(tip)>6.:
            lumen_trace.append(tip)
            if lumen_trace.size()>6:lumen_trace.pop_front()
    if clock<=cue*.52 or lumen_last<0.:lumen_end=tip.lerp(grip,.12)
    lumen_last=clock
    if lumen_role!="gather" and clock>cue+(.047 if lumen_role=="edge" else .098):lumen_locked=true

# Project neighboring effects into separate spaces. Grounded bursts keep
# their base just above the toes. They do not float into the chest when their
# horizontal reach shrinks. A single large target uses the full silhouette.
func lumen_fit():
    var sx=lumen_space
    var sy=sx
    var y=0.
    var ceil_y=maxf(20.,foot.y-18.)
    match lumen_id:
        "STOMP","BLUDGEON":
            sy=pow(sx,.61)
            var at=clampf(foot.y-16.,58.,123.)
            y=minf(at,ceil_y-16.*lumen_scale*sy)-at*sy
        "CONFLAGRATION","THUNDERCLAP":
            sy=pow(sx,.56)
            var base_y=foot.y-19.
            var second=clampf(foot.y-13.,56.,105.)
            var extra=32. if lumen_id=="CONFLAGRATION" else 21.
            y=base_y*(1.-sy)-minf(29.,maxf(0.,(second-base_y+extra*lumen_scale)*sy-1.))
        _:
            # Keep the core of the hit on the torso. Ranged crescents are
            # wider than they are tall, while a clock, a gear or a round
            # shield must remain almost circular on the smallest enemies.
            var down=112.
            var roundness=.49
            match lumen_id:
                "IRON_WAVE","HEADBUTT","POMMEL_STRIKE","SWORD_BOOMERANG","BULLY","CINDER":
                    down=91.
                "FEED","ANGER","STRIKE_IRONCLAD","BASH","FIGHT_ME","UNRELENTING","FIEND_FIRE":
                    down=101.
                "TWIN_STRIKE","MANGLE","BREAK","THRASH","BREAKTHROUGH","UPPERCUT":
                    down=117.
                "TEAR_ASUNDER","SPITE","RAMPAGE","PERFECTED_STRIKE","PILLAGE","OUTRAGE":
                    down=141.
                "BODY_SLAM","MIDNIGHT":
                    down=137.
                    roundness=.87
                "MOLTEN_FIST","DISMANTLE":
                    down=119.
                    roundness=.79
                "ASHEN_STRIKE":
                    # Include the outer wisps and the growing exhaust halo.
                    down=146.*(.86+.29*l_ash_weight())
                    roundness=.27
                "PACTS_END":
                    down=129.
                "HOWL_FROM_BEYOND":
                    down=124.
                "WHIRLWIND":
                    down=96.
            if lumen_id=="BREAKTHROUGH" or lumen_id=="WHIRLWIND":sy=pow(sx,.65)
            var need=down*lumen_scale*sy
            if need>ceil_y:
                # Lift only part of the overflow to leave the rising damage
                # number clear. Compress the rest toward the point of contact.
                var lift=minf(minf(34.,foot.y*.335),(need-ceil_y)*.62)
                var elastic=clampf((ceil_y+lift)/need,.48,1.)
                sy*=elastic
                sx*=lerpf(1.,elastic,roundness)
                y=-lift
    lumen_fit_draw=Vector3(sx,sy,y)
    if y!=0. or sx<.999 or sy<.999:draw_set_transform(Vector2(0.,y),0.,Vector2(sx,sy))

func lumen_draw():
    if lumen_role=="keep":
        keep_draw()
        return
    if lumen_id.is_empty():return
    lumen_draws+=1
    if lumen_role=="gather":
        lumen_cancel=unit((clock-lumen_stop_at)/.145)
        l_ash_hold(unit(clock/cue),clock,lumen_opacity*(1.-smoothstep(0.,1.,lumen_cancel)))
        return
    if lumen_only and not target and lumen_last<0.:return
    var t:float=unit(clock/life)
    var launch:float=unit(clock/maxf(.06,cue))
    var u:float=unit((clock-cue)/maxf(.08,life-cue))
    var a:float=lumen_opacity*(1.-smoothstep(.52,1.,t))
    if target:
        a=lumen_opacity*(1.-smoothstep(.365 if lumen_id=="TEAR_ASUNDER" else .20,.98,t))
    else:
        a*=maxf(lumen_stored,smoothstep(-.012,minf(cue*.43,.068),clock))
        if not lumen_only and visible_after>0.:a*=1.-smoothstep(visible_after,visible_after+.062,clock)
    if a<.007:return
    if lumen_role=="spent":
        l_spent(t,launch,a)
        return
    if lumen_known:
        if not target and lumen_box.size.x>0.:lumen_aim=to_local(lumen_box.get_center())
        match lumen_role:
            "edge","hit":l_strong_attack(t,launch,u,a)
            "spell":l_strong_skill(t,launch,u,a)
            "aura":l_vow(t,launch,u,a)
        return
    match lumen_role:
        "edge":l_edge(t,launch,u,a)
        "hit":l_hit(t,a)
        "spell":l_spell(t,launch,u,a)
        "power":l_vow(t,launch,u,a)

# Conditional attacks with no legal hit. Keep a negative cue by the hand,
# away from targets and the native damage plane. No false damage signal.
func l_spent(t:float,x:float,a:float):
    var s=lumen_scale
    var k=lumen_grade
    var steel=l_c(Color("#a4a1bc"))
    var warm=l_c(L_BRASS)
    var p=Vector2(maxf(body.x+103.,105.),-143.)
    var r=out(x)*(1.-smoothstep(.51,1.,t))
    var y=t*3.1
    var vis=.88*a
    if r<.012:return
    match lumen_id:
        "PACTS_END":
            # Three sockets. Empty chambers collapse inward unsplit.
            var size=Vector2.ONE*55.*s*r
            for i in 3:
                var th=-1.57+i*TAU/3.+y*.31
                var tone=warm if i<lumen_charge else steel
                l_crescent(p,size,th-.32,1.46,0.,7.*s,tone,vis)
                var at=p+along(th)*size
                if i<lumen_charge:quartz(at,11.*r,17.*r,th,vis,warm)
                else:ring(at,9.*r,1.,.0,TAU,fade(steel,vis),2.7)
            l_dash(p-Vector2(32.,0.)*r,p+Vector2(32.,0.)*r,7.*r,steel,vis)
        "WHIRLWIND":
            for i in 2+k:
                var at=p+Vector2(0.,12.+i*18.*r+36.*t)
                var dim=Vector2(62.-i*6.,13.)*r*s
                l_crescent(at,dim,1.14*i-y,4.18,-.21,6.*r,steel if i==0 else lumen_rim,vis)
        "FIEND_FIRE":
            l_crescent(p,Vector2(39.,9.)*s*r,0.,6.21,.0,5.,steel,vis)
            flame(p,12.*r*s,71.*r*(1.-t),t,1.,L_FIRE,vis)
            for i in 4+k:
                var at=p+Vector2((i-2)*13.,-24.-73.*t+5.*i)
                diamond(at,10.*r,3.4*r,y+i,fade(steel if t>.41 else warm,vis))

# Small, tapered shapes keep the edge readable at both 720p and 1440p.
# Each curved ribbon is tessellated along its spine. Tiny or collapsed
# segments are skipped, so reversals cannot invert a fan triangulation.
func l_n(i:float)->float:return nrand(141.+i*1.271)
func l_v(x:float,y:float)->Vector2:return Vector2(x,y)
func l_c(c:Color)->Color:
    if lumen_grade==0:return c
    if lumen_grade==1:return c.lerp(L_BRASS,.22)
    return c.lerp(L_MAUVE if c.b>c.r else L_RUBY,.22)

func l_color(c:Color,k:float=.0)->Color:
    return l_c(c).lerp(lumen_rim,k)

func l_dash(p:Vector2,q:Vector2,w:float,c:Color,a:float):
    if w<=.07 or a<=.008 or p.distance_squared_to(q)<.12:return
    var v=q-p
    var z=v.normalized().orthogonal()*w
    var k=p+v*.56
    strip(p,k+z,q,k-z,fade(c,.05*a),fade(c,a),fade(c,.38*a),fade(c,a))
    if w>1.65:draw_line(p+v*.2,q-v*.09,fade(L_RADIANT,.6*a),maxf(.74,w*.28),true)

func l_flash(p:Vector2,size:float,tilt:float,c:Color,a:float):
    if not extra_sparks:return
    if a<.014 or size<.85:return
    glow(p,Vector2.ONE*size*1.58,c,.41*a)
    diamond(p,size,.103*size,tilt,fade(c,a))
    diamond(p,.67*size,.073*size,tilt+PI*.5,fade(c,a))
    diamond(p,size*.71,size*.041,tilt,fade(L_RADIANT,.98*a))
    diamond(p,size*.46,size*.045,tilt+PI*.5,fade(L_RADIANT,a))
    draw_circle(p,maxf(.9,.095*size),fade(L_RADIANT,a))

func l_stream(p:Vector2,bend:Vector2,q:Vector2,w:float,c:Color,a:float,lo:float=0.,hi:float=1.,tail:float=.5):
    lo=unit(lo)
    hi=unit(hi)
    if a<.012 or w<.04 or hi<=lo+.001:return
    var steps:int=8 if lumen_reduced else 13
    var left:Vector2
    var right:Vector2
    var prev:Vector2
    var old:Color
    for i in steps+1:
        var k:float=float(i)/steps
        var d:float=lerpf(lo,hi,k)
        var here:Vector2=arc_path(p,bend,q,d)
        var tang:Vector2=(bend-p).lerp(q-bend,d)
        var spread:float=pow(maxf(.0,sin(PI*k)),.69)*w*lerpf(1.-tail*.66,1.+tail*.66,k)
        var normal:Vector2=tang.normalized().orthogonal()*spread
        var col:Color=fade(c.lerp(L_RADIANT,.31*k*k),a*minf(1.,k*6.+.08))
        if i>0 and (here-prev).length_squared()>.0009:
            strip(left,right,here-normal,here+normal,old,old,col,col)
        prev=here
        left=here+normal
        right=here-normal
        old=col

func l_sabre(p:Vector2,q:Vector2,bend:float,w:float,c:Color,a:float,lo:float=0.,hi:float=1.):
    var n:Vector2=(q-p).normalized().orthogonal()
    var mid:Vector2=p.lerp(q,.54)+n*bend
    l_stream(p,mid,q,w*1.71,L_NIGHT,a*.60,lo,hi)
    l_stream(p,mid,q,w,c,a,lo,hi)
    l_stream(p,mid+n*w*.66,q,w*.28,L_IVORY,a*.96,lo,hi)
    if w>5. and not lumen_reduced:
        l_stream(p,mid-n*w*2.83,q,w*.089,lumen_rim,a*.84,lo+.06,hi-.13)

func l_crescent(p:Vector2,size:Vector2,start:float,angle:float,roll:float,w:float,c:Color,a:float):
    if a<.008 or w<.04 or absf(angle)<.006:return
    var n:int=clampi(ceili(absf(angle)*maxf(6.,minf(13.,size.x/9.))),7,44)
    var top:Vector2
    var base:Vector2
    var old:Color
    var gloss:Color
    for j in n+1:
        var k:float=float(j)/n
        var rad:float=start+k*angle
        var dir:Vector2=along(rad)
        var h:float=w*pow(maxf(0.,sin(PI*k)),.7)
        var here:Vector2=p+(dir*size).rotated(roll)
        var inner:Vector2=here-dir.rotated(roll)*h
        var co:Color=fade(c,a*minf(1.,k*3.+.27))
        var rim:Color=fade(c.lerp(L_IVORY,.74),a)
        if j>0:
            strip(top,base,inner,here,gloss,old,co,rim)
        top=here
        base=inner
        old=co
        gloss=rim

func l_razor(p:Vector2,size:float,rot:float,c:Color,a:float):
    if a<=.007 or size<=.8:return
    var axis=along(rot)
    var x=axis*size
    var y=axis.orthogonal()*size
    var root=p-x*.68
    var q=p+x
    var l=p-x*.37+y*.165
    var r=p-x*.37-y*.164
    poly([root,l,q,r],fade(L_PLUM,.67*a))
    poly([p-x*.51,l,q],fade(c,a))
    poly([p-x*.51,r,q],fade(lumen_rim,.88*a))
    draw_line(q,l,fade(L_IVORY,.88*a),1.16,true)
    diamond(root-x*.11,size*.31,size*.057,rot,fade(L_BRASS,a))
    diamond(root,size*.292,size*.052,rot+1.571,fade(L_IVORY,a))

func l_fragments(p:Vector2,t:float,num:int,r:float,c:Color,a:float,rotation:float=0.,fan:float=TAU,gravity:float=36.):
    if t>=1. or a<=.006:return
    for i in maxi(2,num-(ceili(num*.33) if lumen_reduced else 0)):
        var k:float=unit((t-.13*l_n(i+5.))*(1.+.37*l_n(i+18.)))
        if k<=0. or k>=1.:continue
        var dir:float=rotation+(l_n(i+35.)-.5)*fan
        var axis=along(dir)
        var z:float=(.56+.64*l_n(i+47.))*(1.-k*k)
        var h:Vector2=p+axis*r*(.25+.78*l_n(i+2.))*out(k)+Vector2(0.,gravity*k*k)
        var v=axis*z*(6.+l_n(i+32.)*17.)
        var ink=c if i%3 else lumen_rim
        if i%4==0:
            quartz(h,2.7*z,7.8*z,dir+4.*k,a,ink)
        else:
            l_dash(h-v,h+v*.45,2.3*z,ink,a)
            if i%3==1:glow(h,Vector2.ONE*8.*z,ink,a*.6)

func l_mark(p:Vector2,scale_v:Vector2,angle:float,c:Color,a:float):
    if scale_v.x<.3 or scale_v.y<.3 or a<.01:return
    var x=along(angle)*scale_v.x
    var y=along(angle+PI*.5)*scale_v.y
    var marks=[p-y,p+x*.74-y*.82,p+x-y*.1,p+x*.62+y*.54,p+y,p-x*.62+y*.54,p-x-y*.1,p-x*.74-y*.82]
    poly(marks,fade(L_NIGHT,.29*a))
    ward_line(marks+[marks[0]],fade(c,.94*a),2.35)
    l_dash(p-y*.71,p+y*.93,2.1,c,.95*a)
    ward_line([p-x*.73-y*.51,p+y*.26,p+x*.73-y*.51],fade(c,.78*a),1.7)
    quartz(p-y*.13,scale_v.x*.22,scale_v.y*.31,angle,.91*a,lumen_rim)

func l_moon(p:Vector2,r:float,u:float,c:Color,a:float):
    if r<2. or a<.01:return
    glow(p,Vector2.ONE*r*1.8,c,.28*a)
    l_crescent(p,Vector2.ONE*r,.28,4.36,u,r*.36,c,a)
    l_crescent(p,Vector2.ONE*r*1.13,.69,3.13,u,1.8,lumen_rim,a*.84)
    l_flash(p+along(4.68+u)*r,r*.39,.23,c,a)

func l_flower(p:Vector2,r:float,rot:float,c:Color,a:float,n:int=5):
    if r<1.6 or a<=.02:return
    for j in n:
        var k=rot+TAU*j/n
        petal(p+along(k)*r*.54,r*.64,k+.16,a,c)
    l_flash(p,r*.60,rot,L_IVORY,a)

func l_thorn(p:Vector2,m:Vector2,q:Vector2,t:float,w:float,c:Color,a:float,n:int=6):
    if t<.005 or a<.009:return
    l_stream(p,m,q,w*1.24,L_NIGHT,a,.0,t)
    l_stream(p,m+Vector2(2.,-2.),q,w*.43,c,.91*a,.0,t)
    for i in n:
        var k=(i+.7)/(n+.5)
        if k>t:break
        var v=arc_path(p,m,q,k)
        var d=(m-p).lerp(q-m,k).normalized()
        var r=d.orthogonal()*(-1. if i%2 else 1.)
        var z=smoothstep(k-.04,k+.085,t)*w
        if z<=.04:continue
        var e=v+(r*2.89-d*1.1)*z
        poly([v-d*z*1.13,v+d*z*.73,e],fade(c,a))
        l_dash(v+d*z*.58,e,z*.21,lumen_rim,a)

func l_clock(p:Vector2,r:float,t:float,c:Color,a:float,back:bool=false):
    if r<2. or a<.008:return
    var dir=-1. if back else 1.
    draw_circle(p,r*.965,fade(L_NIGHT,.54*a))
    ring(p,r,1.,0.,TAU,fade(c,a),2.5)
    ring(p,r*.77,1.,0.,TAU,fade(lumen_rim,a*.76),1.4)
    for j in 12:
        var angle=j*TAU/12.
        var h=along(angle)
        var k=1. if j%3==0 else .61
        diamond(p+h*r*.877,r*.124*k,r*.041*k,angle,fade(c,a))
        if j%3==0:diamond(p+h*r*1.07,r*.102,r*.043,angle,fade(lumen_rim,a))
    for j in 2:
        var h=along(-1.571-dir*(1.-t)*(5.76 if j else 1.60))
        l_dash(p-h*r*.16,p+h*r*(.74 if j else .52),r*(.032 if j else .064),L_IVORY,a)
    l_flash(p,.193*r,t,c,a)

# Midnight counts exhaust events from all players this combat. A card
# placed directly into Exhaust is not an event. Twelve marks fill the dial.
func l_midnight_marks(p:Vector2,r:float,t:float,a:float):
    if r<2. or a<.008:return
    var count=mini(12,lumen_charge)
    for j in count:
        var angle=-1.571+j*TAU/12.
        var k=smoothstep(.012*j,.09+.012*j,t)
        l_crescent(p,Vector2.ONE*r*.975,angle-.201,.402,0.,r*.135,L_BRASS,a*k)
        diamond(p+along(angle)*r*.867,r*.128,r*.054,angle,fade(L_IVORY,a*k))

func l_cog(p:Vector2,r:float,rot:float,c:Color,a:float,split:float=0.):
    if r<2. or a<.01:return
    var n:int=8
    ring(p,r*.55,1.,0.,TAU,fade(c,a),2.)
    for j in n:
        var angle=rot+j*TAU/n
        var x=along(angle)*r
        var y=x.orthogonal()
        var v=p+x*(.83+split*(.45+.73*l_n(j)))
        strip(v-x*.18-y*.149,v+x*.18-y*.119,v+x*.18+y*.119,v-x*.18+y*.149,fade(c,a),fade(lumen_rim,a),fade(c,a),fade(L_NIGHT,a*.68))
        ring(p,r*.69,.999,angle-.305,.61,fade(c,a*(1.-unit(split))),maxf(1.1,r*.13))
        if j%2==0:l_dash(p+x*.14,p+x*.58,r*.087,c,.85*a)

func l_howl_wave(p:Vector2,k:float,h:float,tilt:float,c:Color,a:float):
    if h<1. or a<.01:return
    # A deep teal lip gives each wave an edge on a pale enemy. The inner
    # line stays bright on dark backgrounds without filling the whole circle.
    var lip=Color("#08434e") if lumen_grade!=2 else Color("#3b1747")
    l_crescent(p,Vector2(h*.72+3.8,h+4.),-1.43,2.86,tilt,20.*lumen_scale,lip,.92*a)
    l_crescent(p,Vector2(h*.72,h),-1.41,2.82,tilt,12.5*lumen_scale,c,a)
    for j in 15:
        var phi=(j-7)*.158
        var d=along(phi)
        var v=p+(d*Vector2(h*.72,h)).rotated(tilt)
        var w=d.rotated(tilt)*(5.+14.*pow(.5+.5*sin(j*3.2+k*18.),2.))
        l_dash(v+w*.26,v+w*1.23,2.45,c,.94*a)
    l_crescent(p,Vector2(h*.51,h*.83),-1.24,2.49,tilt,3.35,lumen_rim,.83*a)

func l_claw(p:Vector2,r:float,angle:float,k:float,c:Color,a:float):
    if r<.8 or a<.014:return
    for j in [-1.,1.]:
        var rot=angle+j*1.571
        var h=along(rot)
        var w=h.orthogonal()
        var b=p+j*along(angle+PI*.5)*r*(1.-k)*.68
        var pos=b+h*r*.04
        l_crescent(pos,Vector2(r*.7,r),-1.46,2.92,rot,r*.14,c,a)
        for i in range(-3,4):
            var v=pos+h*r*(.63-.033*i*i)+w*r*(.232*i)
            var length=(.29+.185*float(i%2==0))*r
            poly([v-w*r*.113,v+w*r*.109,v-h*length-w*r*.081],fade(L_IVORY if i%2==0 else c,a*.89))
            l_dash(v,v-h*length-w*r*.081,1.6,c,a)

# Ashen Strike. Dust is drawn *into* the point, not sprayed at random.
# The same distribution is used when held, cancelled, tapped and auto-played.
# Heat, grains and plume diameter grow sublinearly with the real exhaust pile.
static var ash_clouds:Array[ImageTexture]=[]
var ash_age:float=0.
func prepare_ash():
    if ash_clouds.is_empty():
        for layer in ASH_BILLOWS:
            var raw=Marshalls.base64_to_raw(layer)
            var data=Image.create_from_data(80,80,false,Image.FORMAT_LA8,raw)
            data.generate_mipmaps()
            ash_clouds.append(ImageTexture.create_from_image(data))
func l_billow(pos:Vector2,r:Vector2,variant:int,col:Color,a:float):
    if r.x<1. or r.y<1. or a<.013:return
    if ash_clouds.is_empty():prepare_ash()
    draw_texture_rect(ash_clouds[variant&1],Rect2(pos-r,r*2.),false,fade(col,a))

# Dust crosses the darker ground in a rising current, then tightens around
# the blade. The larger returning sweep is offset from the character's face.
func l_ash_curl(start:Vector2,h:Vector2,sec:float,size:float,amount:float,a:float):
    var dust=Color("#cec1b3") if lumen_grade==0 else Color("#efc29c") if lumen_grade==1 else Color("#c38fa3")
    var soot=Color("#291c2c") if lumen_grade<2 else Color("#210d31")
    var pull=.79+.21*amount
    var arc=Vector2(122.+24.*amount,-63.-18.*lumen_grade)
    var source=start+Vector2(117.,-11.)
    var high=h+arc*Vector2(.84,1.)
    var move=smoothstep(.0,.37,sec)
    var rings=8 if lumen_reduced else 13
    for i in rings:
        var v=fposmod(float(i)/rings+sec*(.86+.21*l_n(i)),1.)
        var t=lerpf(v*.78,v,move)
        var bend=high+Vector2(23.*sin(i*3.8+sec*5.),-15.+32.*l_n(i*3.1))
        var p=arc_path(source,bend,h,t)
        var radius=(12.+17.*l_n(1.32*i))*size
        var w=Vector2(1.38-.57*v,.81+.15*v)
        p+=along(i*1.91+sec*6.)*9.*(1.-t)
        var power=(.54+.27*amount)*a*sine(t)*pull
        l_billow(p+Vector2(-7.,-6.),w*(radius+11.),i,soot,power)
        l_billow(p,w*radius,i+1,dust,.56*power)
        if i%2==0:
            l_grain(p,(4.+2.2*l_n(i))*size,sec*4.+i,dust,power,true)
    for j in 1+lumen_grade:
        var jet=source+Vector2(19.+12.*j,-2.)
        var apex=high+Vector2(8.+15.*j,-12.+sin(8.*sec+2.1*j)*24.)
        var f=fposmod(sec*1.61+float(j)*.42,1.)
        var ink=dust if j==0 else L_BRASS if j==1 else L_RUBY
        l_stream(jet,apex,h,4.7+j*1.9,soot,a*.66,0.,1.)
        l_stream(jet,apex,h,1.87+j*.62,ink,a*.94,f-.43,f)
        var hot=arc_path(jet,apex,h,f)
        l_flash(hot,(8.+3.*j)*sine(f),.22,ink,a)
    if lumen_grade==2:
        for j in 4:
            var t=fposmod(sec*1.66+j*.25,1.)
            var q=arc_path(source+Vector2(56.,0.),high+Vector2(-26.,-46.),h,t)
            l_grain(q,12.*sine(t),PI*t+j,L_CLARET,a,true)

func l_ash_weight()->float:
    return minf(1.,sqrt(float(lumen_charge)/13.))

func l_ash_color(i:int)->Color:
    match i%6:
        0,3:return L_NIGHT if lumen_grade==2 else Color("#463541")
        1:return L_SMOKE if lumen_grade==0 else lumen_rim
        2:return L_RUBY if lumen_grade==2 else L_FIRE
        4:return Color("#ebddc7")
        _:return Color("#8b677a") if lumen_grade<2 else Color("#ad4695")

func l_grain(p:Vector2,r:float,angle:float,c:Color,a:float,hot:bool):
    if r<.28 or a<.014:return
    var x=along(angle)*r
    var y=x.orthogonal()
    strip(p-x*.96+y*.26,p-y*.74,p+x*.86-y*.17,p+y*.59,fade(c,a),fade(c,a),fade(c.lerp(L_IVORY,.39),a),fade(c,.93*a))
    if hot:
        glow(p,Vector2.ONE*r*3.3,lumen_hot,.58*a)
        diamond(p,r*.85,r*.31,angle,fade(L_IVORY,a))

func l_ash_hold(charge:float,sec:float,a:float):
    if a<.012:return
    var heat=l_ash_weight()
    var size=(.89+.33*heat)*lumen_scale
    var h=tip.lerp(grip,.154)
    h.y=minf(-45.,h.y)
    var start=heel+Vector2(-22.,-3.)
    var count=(21 if lumen_reduced else 32)+int(17.*heat)+7*lumen_grade
    var c=Color("#cca58d") if lumen_grade==0 else lumen_hot
    var f=out(charge)
    var wait=maxf(sec-.31,0.)
    var throb=.88+.12*sin(sec*7.)
    var close=sin(PI*unit(charge))
    var d=grip.direction_to(tip)
    if d==Vector2.ZERO:d=Vector2.RIGHT
    var w=d.orthogonal()
    var opacity:float=a*smoothstep(.0,.19,charge)
    l_ash_curl(start,h,sec,size,heat,opacity*(1.-lumen_cancel))
    glow(h,Vector2.ONE*(21.+26.*f)*size,L_NIGHT,.73*opacity)
    glow(h,Vector2.ONE*(12.+22.*f)*size,c,.39*opacity)
    for j in 7:
        var off=along(j*2.34+sec*2.)*Vector2(21.,12.)*f*size
        var center_h=h+off
        l_billow(center_h,Vector2(27.+19.*l_n(j),27.)*size,j,Color("#231a29") if j%3 else L_SMOKE,(.77 if j%3 else .51)*opacity)
    for j in 3:
        var st_jet=start+Vector2((j-1)*94.,-8.)
        var mid_jet=st_jet.lerp(h,.53)+Vector2(-46.+j*31.,-43.-34.*sin(sec*5.+2.3*j))
        l_stream(st_jet,mid_jet,h,4.+2.*j,L_SMOKE if j==1 else L_NIGHT,opacity*(.27+.27*close),.04,f)
        l_stream(st_jet,mid_jet+Vector2(0.,6.),h,1.07,Color("#f6b67e"),opacity*.56,.21,f)
    var pad=start+Vector2(-18.,0.)
    l_crescent(pad,Vector2(72.,10.)*size,.21+sec*4.,3.89,0.,2.3,c,opacity*(.32+.44*close))
    for i in count:
        var rand1:float=l_n(i+4.)
        var rand2:float=l_n(i+50.)
        var rand3:float=l_n(i+13.)
        var k:float=unit((charge-rand1*.31)/(.47+rand2*.32))
        var orbit:float=rand2*TAU+sec*(3.5+3.*rand3)+k*2.35
        var recurrent:bool=i%4==2 and sec>.36
        var st:Vector2=start+Vector2(-119.+200.*rand3,-4.-46.*rand2)
        if i%3==0:st=grip.lerp(h,rand2*.78)+w*((rand3-.5)*84.)
        var opacity_i:float=opacity
        if recurrent:
            k=fposmod(wait*(1.05+rand1*.64)+rand2,1.)
            opacity_i*=smoothstep(0.,.22,k)*(1.-smoothstep(.82,1.,k))
        var radius:float=(5.+24.*rand1+17.*lumen_cancel)*size
        var ball:Vector2=h+along(orbit)*Vector2(1.,.66)*radius*throb
        var turn:Vector2=st.lerp(h,.41)+Vector2(59.*(rand1-.4),-37.-84.*rand2)
        var p:Vector2=arc_path(st,turn,ball,smoothstep(.0,1.,k))
        p+=Vector2((rand3-.46)*53.,19.+42.*rand2)*lumen_cancel
        var z:float=(2.06+rand2*5.1)*(.84+heat*.30)
        if i%5==1 and k>.15 and k<.89:
            var prev=arc_path(st,turn,ball,smoothstep(.0,1.,k-.11))
            l_dash(prev,p,1.6,l_ash_color(i),opacity_i*.81)
        p.y=minf(p.y,-10.-7.*rand1)
        l_grain(p,z,orbit*.6+rand3,l_ash_color(i),opacity_i,i%5==0)
    if charge>.19:
        for j in 1+lumen_grade:
            var m=sec*(4.+j)+j*PI*.78
            l_crescent(h,Vector2(30.+7.*j,10.+6.*j)*size,m,3.37,d.angle()+.55*j,1.65+j*.32,lumen_rim,.77*opacity*f)
        l_flash(h,13.*size*f*throb,sec,c,opacity)
    if lumen_grade==2:
        for sign_i in [-1.,1.]:
            l_stream(h-d*49.+w*32.*sign_i,h+d*14.+w*45.*sign_i,h+d*17.,4.6,L_CLARET,opacity*f,.0,.92)

func l_ash_edge(x:float,u:float,a:float):
    var heat=l_ash_weight()
    var size=(.81+.40*heat)*lumen_scale
    var start:Vector2=lumen_end
    var finish:Vector2=lumen_aim
    var fired:float=.54-.10*lumen_stored
    var v:float=unit((x-fired+u*.39)/maxf(.1,1.075-fired))
    if v<.65:
        var stage=lerpf(lumen_stored,1.,unit(x/maxf(.18,fired)))
        l_ash_hold(stage,maxf(.36*stage,ash_age+clock),a*(1.-smoothstep(.03,.65,v)))
    if v<=0.:return
    var flight:float=pow(v,1.03)+u*1.92
    var axis=start.direction_to(finish)
    var n=axis.orthogonal()
    var mid=start.lerp(finish,.46)+Vector2(0.,-clampf(start.distance_to(finish)*.088,19.,68.))
    var core=arc_path(start,mid,finish,unit(flight))
    var live:float=a*(1.-smoothstep(1.24,1.89,flight))
    if live<=.002:return
    var tip_at=unit(flight)
    var tail_at=unit(flight-.67)
    var plume:Color=Color("#89797b") if lumen_grade==0 else lumen_deep
    for j in 14+lumen_grade*3:
        var f=flight-l_n(j+5.)*.79
        if f<0. or f>1.:continue
        var q=arc_path(start,mid,finish,f)+n*(sin(f*13.+j*1.72)*21.+(l_n(j)-.5)*20.)*size
        var ink=Color("#26212c") if j%4 else L_SMOKE
        var k=Vector2(28.+58.*l_n(j+18.),19.+23.*l_n(j+2.))*size
        l_billow(q,k*1.31,j,ink,(.95 if j%4 else .87)*live)
    for j in 5+lumen_grade:
        var shift=sin(j*2.25)*42.*size
        var s=start+n*shift*.34
        var bend=mid+n*shift
        l_stream(s,bend,finish,((j%3)*4.+9.)*size,plume if j%2 else L_NIGHT,live*(.5 if j%2 else .36),tail_at,tip_at)
    for j in 2+lumen_grade:
        var offset=n*size*((j%2)*2.-1.)*(17.+14.*j)
        l_stream(start-offset*.36,mid+offset,finish,(.86+.25*j)*size,lumen_rim if j%2 else lumen_hot,live,tail_at,tip_at)
    if flight<1.:
        glow(core,Vector2.ONE*34.*size,lumen_hot,.87*live)
        glow(core,Vector2(34.,21.)*size,L_SMOKE,.74*live)
        l_flash(core,16.*size,axis.angle(),lumen_rim,.88*live)
    for i in (41 if lumen_reduced else 66)+int(30.*heat):
        var f:float=flight-l_n(i)*.75
        if f<0. or f>1.:continue
        var spread=along(i*2.2+f*6.)*(18.+l_n(i+43.)*38.)*size
        var q=arc_path(start,mid,finish,f)+spread*Vector2(.57,.87)*(1.-.58*f)
        var c=l_ash_color(i)
        l_grain(q,2.5+5.7*l_n(i+67.),i+v*3.,c,live,i%6==0)
        if i%4==0:l_dash(q-axis*31.,q,1.86,c,.9*live)

func l_ash_hit(t:float,a:float):
    var heat=l_ash_weight()
    var s=(.86+.29*heat)*lumen_scale
    var u=out(t*1.47)
    var q=Vector2.ZERO
    var ring_size=(21.+56.*u)*s
    var c=Color("#fa9b58") if lumen_grade==0 else lumen_hot
    var count:int=(31 if lumen_reduced else 50)+int(22.*heat)+lumen_grade*6
    for i in 17+lumen_grade*4:
        var z=along((i*2.4+t*.53))*Vector2(.99,.84)
        var p=z*(.43+.62*l_n(i))*ring_size+Vector2(26.*u,-31.*t)
        var scale_v=Vector2.ONE*(14.+l_n(i+4.)*39.)*s*(.4+.7*u)
        l_billow(p,scale_v*1.41,i,L_NIGHT if i%3 else L_SMOKE,.89*a)
    glow(q,Vector2.ONE*(89.+24.*u)*s,c,(1.-t)*.68*a)
    for i in 7+lumen_grade*3:
        var phi=-2.58+i*2.4
        var reach=along(phi)*Vector2(98.+49.*l_n(i),93.+31.*l_n(i+26.))*s*u
        var bend=reach*.62+reach.orthogonal()*(.47-.16*sin(i))
        l_stream(q,bend,reach,10.*(1.-t)*s,L_NIGHT,.61*a,.14*t,.87)
        l_stream(q,bend*.97,reach,4.*(1.-t)*s,Color("#a58e88") if i%2 else c,.8*a,.24*t,.93)
        if i%2==0:l_billow(reach*.86,Vector2(42.,47.)*s,i,L_SMOKE,.59*a)
    for j in 1+lumen_grade:
        var angle=j*2.09-.33+u*.95
        l_crescent(q,Vector2(ring_size*1.09,ring_size*.81),angle,2.87,.17*j,5.8*s*(1.-t),c if j%2==0 else L_MAUVE,.86*a)
    if lumen_grade==2:
        for j in [-1.,1.,.46,-.41]:
            l_stream(Vector2(-18.,15.),Vector2(71.,72.*j),Vector2(97.+28.*u,-95.*j)*s,10.*s,L_PLUM,a*.84,t*.66,u)
            l_stream(Vector2(-18.,15.),Vector2(71.,75.*j),Vector2(97.+28.*u,-95.*j)*s,3.*s,L_RUBY,a,t*.66,u)
    for i in count:
        var k=unit(t*(.86+.41*l_n(i+20.)))
        var phi=i*2.39+(1.1*l_n(i+7.)+.16)*out(k)
        var p=along(phi)*Vector2(1.,.89)*(19.+l_n(i+2.)*106.)*s*out(k)
        p+=Vector2(28.*u-17.,-68.*k+92.*k*k*l_n(i+3.))
        var scale_i=(2.63+l_n(i+15.)*5.2)*(1.-.5*k)*s
        l_grain(p,scale_i,phi+k*4.,l_ash_color(i),a,i%5==1)
    l_flash(q,54.*(1.-smoothstep(.11,.54,t))*s,-.13,L_IVORY,a)

# Every edge is tied to the native attacker callback. A repeated random
# attack draws its return at the actual receiver rather than guessing one.
func l_edge(t:float,x:float,u:float,a:float):
    if lumen_id=="ASHEN_STRIKE":
        l_ash_edge(x,u,a)
        return
    var s=lumen_scale
    var k=lumen_grade
    var rise=out(x)
    var go=smoothstep(.39,1.,x)
    var v=go+u
    var open=out(u)
    var heat=lumen_hot
    var rim=lumen_rim
    var h=lumen_hand
    var f=lumen_floor+Vector2(0.,-9.)
    var p=lumen_body
    var q=p+Vector2(84.,-15.)
    var tip_safe=tip.lerp(grip,.15)
    tip_safe.y=minf(-31.,tip_safe.y)
    var c=l_c(L_BRASS)
    var side=1. if beat%2==0 else -1.
    var z:float=clock*6.1
    match lumen_id:
        "HOWL_FROM_BEYOND":
            # The voice is exhaled in expanding waves above the blade.
            var origin=eyes+Vector2(36.,32.)
            var wind=l_c(Color("#73f7e7"))
            var b=origin+Vector2(76.+224.*open,24.*u)
            for j in 3+k:
                var phase_v=unit((t-.085*j)/(.75-.036*j))
                if phase_v<=0.:continue
                var pos=origin+Vector2(out(phase_v)*309.-8.,4.+10.*phase_v)
                var size=(16.+86.*out(phase_v))*s
                l_howl_wave(pos,phase_v,size,-.15+phase_v*.28,wind if j%2==0 else rim,a*(1.-smoothstep(.35,.95,phase_v))*.98)
            for i in 3+k:
                var ray=Vector2(0.,(i-1.5)*28.)
                l_stream(origin,b+ray,b+Vector2(134.,0.)+ray*1.4,2.9*s,wind,a*.7,.68*u,rise)
            if k>0:
                # Keep the crossing currents below the shoulder even when
                # the head recoils through the held release pose.
                var fall=1.-smoothstep(.53,.82,t)
                var throat=Vector2(origin.x+73.*open,maxf(p.y-18.,origin.y+79.))
                for d in [-1.,1.]:
                    var bend=Vector2(p.x-149.+15.*d,p.y+13.+d*75.)
                    var dye=L_VIOLET if k==2 and d<0. else rim if k==2 else c
                    l_stream(heel+Vector2(-25.,-22.),bend,throat+Vector2(0.,-d*16.),(5.3+d)*s,dye,.81*a*fall,.34*open,rise,.72)
            if lumen_charge>0:
                # The reverse gust is reserved for a real autoplay. A card
                # seal lifts out of the embers behind the shoulder, becoming
                # a second voice. Its return arcs stay below the gaze.
                var start=p+Vector2(-139.,55.)
                var bead=start+Vector2(32.*rise,-81.*out(t*1.99))
                var born=smoothstep(.02,.19,t)*(1.-smoothstep(.46,.73,t))
                leaf_card(bead,(1.21-.51*open)*s,-.52+.63*t,.91*a*born,wind,open)
                for j in 2+k:
                    var w=unit((t-j*.048)*1.89)
                    var off=Vector2(12.+19.*j,53.+j*16.)
                    var end=origin+Vector2(53.+33.*j,76.+j*13.)
                    l_stream(bead+off*.32,p+off*1.53,end,(8.-.83*j)*s,wind if j%2==0 else rim,.9*a,.73*u,w)
                    var ember=arc_path(bead+off*.32,p+off*1.53,end,w)
                    diamond(ember,10.*sine(w),4.*sine(w),-.58,fade(wind if j%2==0 else rim,a))
            l_flash(origin,18.*(1.-u),z,wind,a)
        "FEED":
            var v1=tip_safe+Vector2(15.+open*54.,0.)
            l_claw(v1,37.*s*rise,.23,v,L_RUBY,a)
            l_fragments(v1,u,6+2*k,57.,heat,a,PI,.96)
        "UPPERCUT":
            for j in 1+k:
                var pos=f+Vector2(27.+j*19.,-34.)
                l_sabre(pos,pos+Vector2(138.-j*25.,-198.-22.*j)*s,82.+26.*j,(10.-j*2.)*s,c if j==0 else heat,a,.73*u,rise)
            l_flash(tip_safe,16.*rise,z,c,a)
        "PILLAGE":
            for j in 2+k:
                var m=unit((x-.10*j)*1.2)
                var pos=arc_path(q+Vector2(168.,66.),q+Vector2(98.,-109.+24.*j),q+Vector2(-47.,j*23.),unit(.39*m+.61*open))
                leaf_card(pos,(.75+.22*rise)*s,j*.58-v*1.7,a,c)
                l_stream(pos+Vector2(2.,11.),pos+Vector2(42.,-31.),pos+Vector2(101.,28.),2.2,c,a*.83)
        "BREAKTHROUGH":
            var pos=q+Vector2(98.*go,0.)
            for d in [-1.,1.]:
                for j in k+1:
                    var v1=pos+Vector2(-j*28.,5.)
                    l_sabre(v1+Vector2(-88.,d*(70.+12.*j)),v1,12.*d,7.7-j*1.75,heat if j==0 else rim,a,u*.67,rise)
            l_fragments(pos,t,11+2*k,123.,L_FIRE,a,PI,2.28)
        "PACTS_END":
            var n=clampi(lumen_charge,3,8)
            var mid=p+Vector2(105.,8.)
            for j in n:
                var th=j*TAU/n-.42+v*.56
                var off=along(th)
                var ee=mid+off*(69.+28.*open)*s
                leaf_card(ee,.73*s,th-1.57+open*.71,a,L_BRASS,unit(t*1.63-.14))
                l_dash(mid+off*17.,ee,2.37,lumen_hot,a)
            if k>0:l_cog(mid,52.*s*rise,z*.61,c,a,1.4*open)
            l_flash(mid,(19.+31.*sine(t))*s,-.4,c,a)
        "DISMANTLE":
            var g=tip_safe
            l_cog(g,36.*s*rise,z,c,a,open)
            if lumen_charge>0 or k>0:l_cog(g+Vector2(39.,-31.),24.*s*rise,-z,l_c(L_AZURE),a,open)
            if k==2:l_sabre(g-Vector2(0.,43.),g+Vector2(112.,46.),-44.,5.,L_RUBY,a,u*.48,rise)
        "SWORD_BOOMERANG":
            var g=q+Vector2(172.*sine(t),-76.*sine(t*1.36)+48.*open)
            l_crescent(g,Vector2.ONE*39.*s,z*3.,4.9,-.29,5.1,l_c(L_AZURE),a)
            for j in 2+k:
                var theta=z*3.+j*TAU/(2.+k)
                l_razor(g+along(theta)*19.*s,24.*s,theta+1.1,l_c(L_AZURE),a)
            l_stream(h,g+Vector2(-63.,-77.),g,5.7,l_c(L_AZURE),a*.84)
        "MOLTEN_FIST":
            var g=grip.lerp(tip_safe,.56)
            for j in 4+k:
                var u1=fposmod(.17*j+t*1.51,1.)
                var at=g+Vector2((j-2.)*8.,u1*u1*66.)
                flame(at,9.6*s,(36.+16.*sin(j+t*6.))*s,t,j,L_FIRE,a*(1.-u1))
            glow(g,Vector2.ONE*52.*s,L_FIRE,.85*a)
            l_flash(g,18.*s,z,L_IVORY,a)
            if k==2:l_crescent(g,Vector2(49.,36.),-z,4.32,.35,6.2,heat,a)
        "IRON_WAVE":
            var g=q+Vector2(46.*v,2.)
            var sea=l_c(L_AZURE)
            l_mark(q+Vector2(-12.,16.),Vector2(38.,57.)*rise*s,-.07,sea,a*.91)
            for i in 1+k:
                l_sabre(g+Vector2(-97.,64.+13.*i),g+Vector2(162.+i*13.,-39.+23.*i),82.+i*11.,11.-2.*i,sea if i==0 else rim,a,.52*u,rise)
            l_fragments(g,u,7+3*k,95.,sea,a,-.43,2.1)
        "BULLY":
            var n=clampi(lumen_charge+2+k,2,8)
            for i in n:
                var h1=q+Vector2(i*21.+60.*go,(i-1)*-9.)
                var j1=unit(x*1.5-.11*i)
                l_razor(h1+Vector2(-47.,-29.)*(1.-j1),22.*s*j1,.58,heat,a)
                l_dash(h1-Vector2(36.,20.),h1,1.83,rim,a*.68)
        "MANGLE":
            for j in [-1.,1.]:
                var e=q+Vector2(141.*go,j*32.)
                l_thorn(q+Vector2(-23.,-j*64.),q+Vector2(38.,j*122.),e,rise,4.68*s,heat if k==2 else L_VIOLET,a,5+k)
            if k>0:l_claw(q+Vector2(66.,6.),33.*rise*s,.39,go,L_VIOLET,a*.77)
        "CINDER":
            var g=lumen_hand+Vector2(27.+85.*go,-32.+56.*open)
            leaf_card(g,1.29*s,.47-v*.71,a,c,t*1.35)
            for j in 3+k:
                var r=g+Vector2((-1.+j)*12.,33.*(1.-t))
                flame(r,11.*s,(38.+20.*l_n(j))*s*rise,t,j*1.9,L_FIRE,a)
            l_fragments(g,t,10+2*k,88.,L_FIRE,a,-1.4,1.73,-12.)
        "STOMP":
            var g=heel+Vector2(-14.,-11.)
            g.y=minf(g.y,-7.)
            for i in 2+k:
                var v1=unit((t-.073*i)*1.62)
                l_crescent(g,Vector2(143.,17.)*v1*s,-3.11,4.67,.0,5.35*(1.-v1),c,a)
            for j in 8+k:
                var off=unit(t*2.21-.103*j)
                var v1=g+Vector2(16.+29.*j,-4.)
                quartz(v1+Vector2(0.,-32.*sine(off)),7.7*s*sine(off),(13.+18.*l_n(j))*sine(off)*s,.52,a,c)
        "RAMPAGE":
            var strain=lumen_charge
            for i in strain:
                var p1=q+Vector2(-63.+23.*i,62.-9.*i)
                l_dash(p1-Vector2(7.,25.)*s,p1+Vector2(6.,7.)*s,6.*s,L_BRASS,a*rise)
            for j in 3+k:
                var pos=q+Vector2(20.*j,46.-16.*j)
                l_sabre(pos+Vector2(-74.,58.),pos+Vector2(68.+j*8.,-73.),42.-17.*j,8.3+2.*s,heat if j%2==0 else c,a,.51*u,unit(rise*1.34-.077*j))
            l_fragments(tip_safe,t,8,69.*s,heat,a,-.8,1.33)
        "WHIRLWIND":
            for j in 3+k:
                var rad=unit(t*1.47-.052*j)
                var g=p+Vector2(0.,73.-21.*j)
                var hue=l_c(L_AZURE) if j%2==0 else heat
                l_crescent(g,Vector2(146.,31.)*s*(.4+.65*rise),z*1.9+beat*1.76+j*1.61,4.02,-.15+.05*j,6.4*s,hue,a*(1.-.3*rad))
            if k==2:l_fragments(p,t,16,151.,lumen_rim,.89*a,0.,TAU,-26.)
        "SETUP_STRIKE":
            var g=p+Vector2(70.,-11.)
            for j in k+2:
                var x1=out(unit((t-j*.075)*1.82))
                var b=g+Vector2(14.*j,-78.*x1+58.)
                l_dash(b+Vector2(-15.,16.),b,3.7,c,a)
                l_dash(b+Vector2(15.,16.),b,3.7,c,a)
            l_flash(tip_safe,22.*s,x*2.,c,a)
        "BLUDGEON":
            var g=q+Vector2(23.+72.*go,-96.+135.*go)
            for j in 2+k:
                var pos=g+Vector2(22.*j-46.,-13.*j)
                l_dash(pos-Vector2(76.,119.)*s,pos+Vector2(14.,36.),(8.+5.*j)*s,c if j%2==0 else heat,a)
            l_crescent(g,Vector2(84.,24.)*s,-.04,PI,-.21,10.,rim,a*go)
            if k==2:l_cog(g,49.*s*rise,-z*.58,L_RUBY,a*.81,open)
        "PERFECTED_STRIKE":
            var blades=clampi(lumen_charge,2,9)+k
            for j in blades:
                var angle=-.85+1.7*j/(blades-1.)
                var g=q+Vector2(37.+86.*go,0.)-along(angle)*(107.-45.*go)
                l_razor(g,(24.+11.*rise)*s,angle*(1.-go),c if j%2 else rim,a)
            l_flash(q+Vector2(121.*go,0.),32.*s*sine(t),.32,L_RADIANT,a)
        "HEMOKINESIS":
            var g=chest+Vector2(15.,26.)
            var end=g.lerp(lumen_aim,go)
            for j in 3+k:
                var n=along(j*TAU/(3.+k)+.57*t)*Vector2(61.,74.)
                var b=g.lerp(end,.44)+n
                l_stream(g+n*.33,b,end,(6.+j)*s,heat if j%2 else L_CLARET,a,.7*u,rise)
                l_stream(g+n*.33,b+n*.04,end,1.17,rim,a,.84*u,rise)
            l_flash(g,23.*(1.-go)*s,z,L_RUBY,a)
        "OUTRAGE":
            var g=q+Vector2(40.*go,0.)
            for j in 3+k:
                var theta=(j-1.-k*.5)*.54
                var pos=g+along(theta)*(44.+go*32.)*s
                leaf_card(pos,.81*s,theta+.39,a,heat)
                l_dash(g,pos,4.,heat,a)
            l_flash(g,24.*s,rise,heat,a)
        "SPITE":
            var g=q+Vector2(35.*go,12.)
            l_thorn(p+Vector2(0.,65.),g+Vector2(0.,-113.),g+Vector2(78.,17.),rise,5.*s,L_RUBY,a,6+k)
            if k>0:l_thorn(q,g+Vector2(23.,120.),g+Vector2(78.,-35.),rise,4.7*s,L_VIOLET,a,6+k)
            l_flower(g+Vector2(57.,0.),22.*rise*s,-z*.41,lumen_hot,a)
        "MIDNIGHT":
            var g=chest+Vector2(-119.,21.)
            l_clock(g,56.*rise*s,unit(t*1.74),l_c(L_VIOLET),a)
            l_midnight_marks(g,56.*rise*s,t,a)
            for j in 1+k:
                var v1=tip_safe+Vector2(j*14.,-17.*j)
                l_moon(v1,25.*rise*s,-.52+v+j*.51,rim,a)
    if lumen_id not in ["HOWL_FROM_BEYOND","STOMP","WHIRLWIND","HEMOKINESIS","SWORD_BOOMERANG"]:
        l_follow(t,u,a)

# A thin spring along the *actual* sampled sword edge. The hand stays visible.
func l_follow(t:float,u:float,a:float):
    if lumen_trace.size()<2 or u>.42:return
    var z=lumen_trace.size()
    var k=a*(1.-smoothstep(.03,.41,u))
    var c=l_c(L_AZURE) if lumen_id in ["IRON_WAVE","DISMANTLE","PILLAGE"] else lumen_hot
    for j in range(1,z):
        var p:Vector2=lumen_trace[j-1]
        var q:Vector2=lumen_trace[j]
        if p.distance_to(q)<2. or p.distance_to(q)>152.:continue
        var n=(q-p).normalized().orthogonal()
        var r=clampf(float(j)/float(z),.15,.98)
        var w=(3.5+3.2*lumen_grade)*r
        strip(p,q,q+n*w,p+n*w*.84,fade(c,k*.71*r),fade(c,k*r),fade(c,.15*k),fade(c,.07*k))
        draw_line(p,q,fade(lumen_rim,k*r),1.48,true)
        if lumen_grade==2:draw_line(p+n*w*1.4,q+n*w*1.52,fade(L_RUBY,k*.66*r),1.31,true)

# Real damage-target callbacks. A multi-target command produces one local hit
# per enemy, with spacing supplied by the actor's light slots. No screen flash.
var lumen_fatal:bool=false
func l_hit(t:float,a:float):
    if lumen_id=="ASHEN_STRIKE":
        l_ash_hit(t,a)
        return
    if lumen_id=="CINDER" and rate<=2.:
        # Leave the opening beat to the ember plume and show the burning card
        # before the flame is gone, so the two cues share one rising motion.
        var lt=unit((clock-.08)/(life-.08))
        a=lumen_opacity*smoothstep(.032,.137,clock)*(1.-smoothstep(.22,.97,lt))
        if a<.006:return
        t=lt
    var k=lumen_grade
    var s=lumen_scale
    var x=out(t*1.91)
    var v=out(t)
    var tail=smoothstep(.15,.91,t)
    var hold=1.-smoothstep(.12,.65,t)
    var c=lumen_hot
    var rim=lumen_rim
    var gold=l_c(L_BRASS)
    var ice=l_c(L_AZURE)
    var night=l_c(L_VIOLET)
    var q=Vector2.ZERO
    var g=Vector2(0.,clampf(foot.y-16.,58.,123.))
    var side=1. if beat%2==0 else -1.
    var z=t*6.28
    # Dark core sits under the native damage number on bright creatures.
    glow(q,Vector2.ONE*(48.+27.*x)*s,L_NIGHT,a*.66)
    match lumen_id:
        "HOWL_FROM_BEYOND":
            # Reverse echoes against the sides of each target.
            for j in 3+k:
                var f=unit((t-.086*j)*(1.41 if k==2 else 1.24))
                if f<=.0:continue
                var col=l_c(Color("#61f3e3")) if j%2==0 else rim
                var pos=Vector2((-133.+166.*out(f))*s,19.+7.*sin(j))
                var h=(49.+54.*out(f))*s
                var front=smoothstep(.0,.092,f)*(1.-smoothstep(.43,.96,f))
                l_howl_wave(pos,f,h,j*.073,col,front*a)
                if k==2:l_crescent(pos,Vector2(h*.72,h),-1.40,2.80,j*.081-.39,4.2,L_MAUVE,front*a)
            for i in 9:
                var hh=Vector2((i-4)*18.*s,13.*sin(8.24*i+z))
                var b=Vector2(0.,8.+19.*sin(.43+i*5.1+z)*v)
                l_dash(hh-b,hh+b,4.4,ice,a)
            glow(q,Vector2(98.,35.)*s,ice,a*.53)
            l_fragments(q,t,9+k*4,110.*s,ice,a,.0,1.9,-21.)
        "FEED":
            var snap=smoothstep(.02,.23,t)*(1.-.23*smoothstep(.39,.79,t))
            l_claw(q,(63.+9.*x)*s,-.26,snap,c,a)
            for j in k:
                l_crescent(q,Vector2(78.+j*17.,83.+j*18.)*s,.33+PI*j,2.6,-.26,5.,rim,a)
            l_fragments(q,unit((t-.16)*1.31),13+6*k,117.*s,c,a,.3,5.7,37.)
            l_flash(q,42.*sine(t*2.3)*s,-.43,L_IVORY,a)
            if lumen_fatal:
                var jewel=q+Vector2(-82.*v,-81.*v)
                l_flower(jewel,(16.+14.*v)*s,z,L_MINT,a)
                l_dash(jewel+Vector2(-8.,0.),jewel+Vector2(9.,0.),2.,L_IVORY,a)
        "UPPERCUT":
            var b=Vector2(-66.,91.)*s
            var e=Vector2(38.,-123.)*s
            for j in 2+k:
                var off=Vector2(j*16.,j*9.)
                l_sabre(b+off,e+off,101.-15.*j,(14.-3.*j)*s,gold if j%2==0 else c,a,tail*.89,.36+.64*x)
            for j in 2:
                var pos=Vector2((1.-2.*j)*51.,35.-105.*v)
                l_crescent(pos,Vector2(24.,18.)*s,.28,4.67,PI*j+.48*t,5.,ice if j==0 else L_RUBY,a)
                l_dash(pos+Vector2(-9.,-12.),pos+Vector2(14.,13.),3.,rim,a)
            l_fragments(q,t,13+5*k,135.*s,gold,a,-1.27,1.89,-24.)
        "PILLAGE":
            var hook=Vector2(-98.*v,43.*v)
            l_crescent(hook,Vector2(61.,42.)*s,.14,5.21,-.52,7.3,gold,a)
            for j in 3+k:
                var f=unit(t*1.28-.051*j)
                var end=Vector2(-143.-26.*j,-33.+j*32.)
                var b=Vector2(-15.,-117.+j*18.)
                var cur=arc_path(q,b,end,f)
                l_stream(q,b,end,2.5*s,gold,a*.83,f-.38,f)
                leaf_card(cur,(.62+.64*sine(f))*s,-1.6*f+.17*j,a,rim if j%2 else gold)
            l_sabre(Vector2(-93.,63.),Vector2(85.,-36.),87.,8.,gold,a*.84,v*.58,.4+.6*x)
        "BREAKTHROUGH":
            for d in [-1.,1.]:
                var center_v=Vector2(0.,d*14.*x)
                var e=Vector2(52.+93.*x,d*(4.+67.*x))*s
                l_sabre(Vector2(-121.,d*5.)*s,e,-51.*d,14.*s,c,a,tail*.67,.53+.47*x)
                for j in k:
                    l_sabre(Vector2(-66.,d*21.)*s,e+Vector2(-34.,d*(15.+j*16.)),-42.*d,5.-2.*j,rim,a,tail,.38+.62*x)
                l_fragments(center_v,t,10+3*k,113.*s,c,a,d*.66,1.61)
            l_flash(q,49.*hold,0.,L_IVORY,a)
        "PACTS_END":
            var r=(42.+51.*v)*s
            for i in 7+k:
                var th=i*TAU/(7.+k)+t*.57
                var at=along(th)*r
                var j=i%2
                l_crescent(q,Vector2.ONE*r,th+.09,.57,0.,9.-3.*j,gold,a)
                quartz(at,6.*s,15.*s,th,a,gold)
                l_dash(at*.29,at*.88,2.48,c,a)
                if k==2:leaf_card(at*1.32,.71,th+z*.33,a,L_RUBY,tail)
            var f=1.-smoothstep(.27,.72,t)
            l_flower(q,37.*s*f,1.41-t,c,a,7)
            l_sabre(Vector2(-62.,-91.)*s,Vector2(72.,95.)*s,8.,12.*s,gold,a,.75*tail,.55+.45*x)
            l_fragments(q,t,15+6*k,146.*s,gold,a)
        "DISMANTLE":
            var col=ice if beat%2==0 else gold
            var base_c=Vector2(-16.*side,2.)
            l_cog(base_c,(49.+14.*x)*s,z*.78*side,col,a,1.6*tail)
            for i in 1+k:
                var th=i*2.09+1.63*(side+1.)+.51
                l_cog(along(th)*(34.+41.*v)*s,(22.-2.*i)*s,-z*side,gold if i==0 else c,a*.86,tail)
            l_sabre(Vector2(-91.,-44.*side)*s,Vector2(97.,56.*side)*s,31.*side,8.*s,col,a,.82*tail,.45+.55*x)
            l_fragments(q,t,11+5*k,126.*s,col,a)
        "SWORD_BOOMERANG":
            var turn=z*side*1.38+beat*1.92
            for j in 2+k:
                var th=turn+j*TAU/(2.+k)
                var pos=along(th)*Vector2(65.,48.)*s*(.5+.6*x)
                l_crescent(q,Vector2(82.,63.)*s,th-1.89*side,1.77*side,0.,10.5*s,ice if j%2==0 else rim,a)
                l_razor(pos,43.*s,th+side*1.32,ice,a)
            l_sabre(Vector2(-119.,-56.*side),Vector2(117.,49.*side),-47.*side,7.*s,ice,a,.72*t,.63+.37*x)
            l_fragments(q,t,7+k*2,96.*s,ice,a,.55*side,.99,-3.)
        "MOLTEN_FIST":
            var q0=q+Vector2(6.*v,0.)
            glow(q0,Vector2.ONE*102.*s,L_FIRE,.74*a)
            for i in 4:
                var pos=q0+Vector2((i-1.5)*18.,-15.-12.*sin(.93*i))*s
                quartz(pos,13.*s,(27.-i*2.)*s,-.43,a,L_FIRE)
                flame(pos+Vector2(4.,17.),13.*s,71.*s*(1.-t),t,i,L_FIRE,a)
                diamond(pos+Vector2(0.,97.*tail),14.*sine(t),4.,1.49,fade(L_FIRE,a))
            var cnt=2 if lumen_charge>0 else 1
            for j in cnt+k:
                l_crescent(q0,Vector2.ONE*(54.+14.*j)*(.6+.5*x)*s,z*.37+j*PI,4.29,j*.41,6.1,gold if j%2==0 else c,a)
            l_fragments(q0,t,13+4*k,112.*s,L_FIRE,a,.0,TAU,82.)
        "IRON_WAVE":
            for j in 3+k:
                # The native number rises from above the centre of a hit.
                # Keep the wave in the lower half and bound the trailing edge
                # against each target's own floor, even on the small raiders.
                var level=clampf(foot.y/maxf(s,.01)-27.,20.,66.)
                var y=level-(2.+k-j)*(15.5 if k<2 else 13.5)
                var st=Vector2(-116.+4.*j,y)*s
                var end=Vector2(136.-14.*j,y-22.)*s
                l_sabre(st,end,38.+6.*j,(9.2-.74*j)*s,ice if j%2==0 else rim,a,tail*.68,.36+.64*x)
            l_crescent(q+Vector2(39.,-.5),Vector2(57.,62.)*s,-1.75,3.8,.15,10.,ice,a)
            l_fragments(q,t,13+4*k,106.*s,ice,a,-.55,2.31)
        "BULLY":
            var count=clampi(lumen_charge+2,2,7)
            var n=count+k
            for i in n:
                var th=-2.76+.71*i/maxf(1.,n-1.)
                var d=along(th)
                var pos=d*(54.+38.*(1.-x))*s+Vector2(0.,18.*(i-(n-1)*.5))
                var len=44.+38.*x
                var hue=gold if i==1 else c
                l_razor(pos-d*(54.+17.*x),len*s,-PI+th,hue,a)
                l_dash(pos+d*63.,pos,4.43,hue,a)
            l_flash(q,56.*hold,-.89,rim,a)
            l_fragments(q,t,10+k*4,117.*s,gold,a,.81,1.26)
        "MANGLE":
            for j in [-1.,1.]:
                var start=Vector2(j*97.,-98.)*s
                var finish=Vector2(-j*46.,72.+26.*x)*s
                l_thorn(start,Vector2(-j*91.,-5.),finish,.48+.52*x,(8.+k)*s,night,a,9)
                for i in k:
                    var d=Vector2(j*(14.+i*21.),-3.)
                    l_stream(start+d,Vector2(-j*91.,-5.)+d,finish+d,3.,c,a,tail*.71,.41+.58*x)
            for j in 2:
                var p=Vector2(0.,-50.+78.*v+23.*j)
                l_dash(p-Vector2(31.,22.),p,5.,rim,a)
                l_dash(p+Vector2(31.,-22.),p,5.,rim,a)
            l_fragments(q,t,11+k*3,95.*s,night,a,1.54,1.78)
        "CINDER":
            var ember=Vector2(18.*v,-19.*v)
            var heat=1.-smoothstep(.11,.81,t)
            leaf_card(ember,2.69*s,-.62+t*.78,a,L_FIRE,t*1.28)
            for i in 5+k:
                var pos=ember+Vector2((i-2.)*14.,(26.-9.*i)*heat+24.)
                flame(pos,(19.-i)*s,(47.+83.*l_n(i))*s*(1.-t),t,i*1.66,L_FIRE,a)
            l_fragments(ember,t,18+k*5,139.*s,L_FIRE,a,-1.42,3.74,-19.)
            if k>0:l_crescent(ember,Vector2(86.,33.)*s,2.1+z,4.9,-.38,9.,c,a)
            if k==2:l_moon(ember,65.*s,.58+z,L_BRASS,a)
        "STOMP","BLUDGEON":
            l_rupture_ground(g,t,a,lumen_id=="BLUDGEON")
        "RAMPAGE":
            for j in 3+k:
                var d=Vector2(j*22.-36.,7.-11.*j)*s
                l_sabre(d+Vector2(-53.,-72.)*s,d+Vector2(58.,112.)*s,56.-16.*j,(10.+lumen_charge*1.14)*s,gold if j==1 else c,a,.67*tail,unit(.35+1.03*x-j*.071))
            for j in 1+k:
                l_crescent(q,Vector2(69.+j*14.,80.+j*16.)*s,-1.25+z*.28+j*PI,2.41,.61,5.,c,a)
            # Show the returning barbs OUTSIDE the lower, trailing edge of
            # the claws. Place them last so their gold tips stay readable.
            for i in lumen_charge:
                var phase_v=unit((t-.036*i)*1.86)
                var lift=out(phase_v)
                var co=Vector2(-48.+20.*i,31.+9.5*i)*s
                var angle=2.88-.32*i
                var n=along(angle)
                var side_v=n.orthogonal()
                var root_v=co+side_v*6.
                var spar=co+n*(19.+51.*lift)*s
                var wing=co+n*18.*lift*s-side_v*16.*lift*s
                var shine=a*smoothstep(.0,.14,phase_v)*(1.-smoothstep(.64,1.,phase_v))
                if shine<.018:continue
                poly([root_v,wing,spar+side_v*2.],fade(L_NIGHT,.93*shine))
                poly([co,wing-side_v*3.,spar],fade(L_BRASS,shine))
                l_dash(spar,wing,3.1*s,L_IVORY,shine)
                l_flash(spar,13.*s*sine(phase_v),angle,L_BRASS,shine)
            l_fragments(q,t,14+3*k,128.*s,c,a,.76,2.04)
        "WHIRLWIND":
            for j in 4+k:
                var twist=z*1.4+j*1.84+beat*1.16
                var pos=Vector2(13.*sin(j+z),53.-j*(116./(3.+k)))
                var r=(73.+j*8.)*(.58+.56*x)*s
                l_crescent(pos,Vector2(r,r*.28),twist,4.88,.17*sin(j+z),8.2*s,ice if j%2==0 else c,a)
                if j%2==0:l_flash(pos+along(twist)*Vector2(r,r*.28),16.,twist,rim,a*.9)
            l_fragments(q,t,13+3*k,118.*s,ice,a,.0,TAU,-31.)
        "SETUP_STRIKE":
            l_sabre(Vector2(-97.,51.)*s,Vector2(98.,-68.)*s,39.,10.*s,gold,a,tail*.82,.49+.51*x)
            for j in 2+k:
                var p=Vector2(-41.+j*3.,98.-j*30.-63.*v)*s
                l_fletch(p,Vector2.UP,31.*s,gold if j%2==0 else rim,a)
            l_fragments(q,t,12+4*k,101.*s,gold,a,-1.52,1.61)
        "PERFECTED_STRIKE":
            var n=clampi(lumen_charge,2,9)+k
            for i in n:
                var angle=TAU*i/n+.13
                var pos=along(angle)
                var r=(69.-46.*x+30.*tail)*s
                l_razor(pos*r,47.*s,angle+PI,gold if i%2==0 else rim,a)
                l_dash(pos*147.*s,pos*r,2.67,gold,a*.84)
            l_flash(q,(32.+41.*x)*hold*s,-.23,L_IVORY,a)
            l_fragments(q,t,12+3*k,131.*s,gold,a)
        "HEMOKINESIS":
            for i in 3+k:
                var y=31.*(i-(2.+k)*.5)
                var head=Vector2(144.-i*11.,y*1.4+12.)*s
                var base=Vector2(-159.,y*.41)
                l_sabre(base,head,-y,9.*s,c,a,tail*.88,.53+.47*x)
                l_razor(lerp(base,head,.53+.47*x),32.*s,y*.0058,L_RUBY,a)
            for i in 11+2*k:
                var dir=along(i*2.41)
                var at=q+dir*(34.+68.*l_n(i))*v*s+Vector2(0.,t*t*62.)
                draw_circle(at,(2.+5.*l_n(i+7.))*(1.-t*.64),fade(c,a))
                diamond(at,4.,1.7,dir.angle(),fade(L_IVORY,.67*a))
        "OUTRAGE":
            for i in 4+k:
                var th=TAU*i/(4.+k)+t*.32
                var pos=along(th)*(18.+64.*x)*s
                l_dash(q,pos,6.,c,a)
                leaf_card(pos,(.74+.48*x)*s,th+.54,a,rim if i%2 else c)
                if k==2:l_flash(pos*1.29,14.,th,L_RUBY,a)
            l_claw(q,51.*s,.63,x,c,a)
            l_fragments(q,t,9+4*k,107.*s,c,a)
        "SPITE":
            for j in 3+k:
                var off=along(j*TAU/(3.+k)+.47*side)
                var end=off*120.*s
                l_thorn(q-off*14.,off.orthogonal()*79.*s,end,.34+.66*x,5.5*s,c if j%2==0 else night,a)
                if j%2==0:l_flower(end*.79,17.*x*s,side*z,lumen_hot,a)
            l_flower(q,(22.+26.*x)*s,side*t,c,a,7)
        "MIDNIGHT":
            var r=(47.+33.*x)*s
            l_clock(q,r,out(t*2.73),night,a)
            l_midnight_marks(q,r,t,a)
            for j in 1+k:
                l_crescent(q,Vector2.ONE*(r+13.+14.*j),z*.64+.43+j*PI,3.72,j,5.2,rim if j==0 else c,a)
            l_sabre(Vector2(0.,-129.)*s,Vector2(0.,111.)*s,0.,(8.+14.*sine(t*1.9))*s,night,a,.66*tail,.08+.92*x)
            for j in 12:
                var ang=j*TAU/12.
                l_flash(along(ang)*(r+36.*tail)*s,9.*s,ang,L_IVORY,a*tail)

func l_rupture_ground(g:Vector2,t:float,a:float,hammer:bool):
    var k=lumen_grade
    var s=lumen_scale
    var x=out(t*1.92)
    var ink=l_c(L_BRASS) if hammer else l_c(Color("#fd8146"))
    if hammer:
        var top=Vector2(-23.*s,-113.*s)
        var end=g+Vector2(15.,-14.)
        var pos=top.lerp(end,smoothstep(.0,.235,t))
        var h=along(-.18)
        var n=h.orthogonal()
        var q=pos+h*2.
        l_sabre(top-Vector2(23.,51.),q,16.,22.*s,ink,.88*a,.53*t,1.)
        for j in [-1.,1.]:
            l_dash(top+h*43.*j,q+h*43.*j,8.*s,lumen_rim,a)
        var p=h*54.*s
        var b=n*28.*s
        strip(q-p-b,q+p-b,q+p+b,q-p+b,fade(L_NIGHT,a*.83),fade(lumen_deep,a),fade(ink,a),fade(L_NIGHT,a))
        ward_line([q-p-b,q+p-b,q+p+b,q-p+b,q-p-b],fade(ink,a),3.5)
        for i in range(-1,2):quartz(q+h*32.*i,9.,17.,-.18,a,ink)
        l_flash(q,40.*sine(t*1.88),-.18,lumen_rim,a)
    else:
        for j in 4+k:
            var v1=Vector2((j-1.5)*28.,-28.+33.*x)
            l_dash(v1+Vector2(0.,-49.),v1+Vector2(0.,23.),6.5,ink,a*(1.-t))
    var u=unit((t-(.085 if hammer else .0))*1.35)
    var r=out(u)
    for i in 2+k:
        var m=Vector2(129.+i*19.,18.+i*7.)*s*r
        l_crescent(g,m,PI*.87,3.99,-.028,5.,ink if i%2==0 else lumen_rim,a)
    for i in range(-4-k,5+k):
        var h1=unit(u*1.6-absf(i)*.071)
        var pos=g+Vector2(i*26.,0.)
        var high=(55.+88.*l_n(i))*s
        var d=Vector2(i*5.,-high)*sine(h1)
        l_dash(pos,pos+d,9.2*s,ink,a)
        quartz(pos+d,7.3*s*sine(h1),14.*s*sine(h1),.84*i+h1*2.9,a,ink)
    l_fragments(g,u,15+3*k,99.*s,ink,a,-1.57,2.7,46.)

# Skills are performed at the fingers, falling into the right-hand negative
# space. The owner's hand, upgrade flag, aim and resource count are snapshots.
func l_spell(t:float,x:float,u:float,a:float):
    var k=lumen_grade
    var s=lumen_scale
    var h=lumen_hand
    var center_p=Vector2(maxf(body.x+99.,103.),-169.)
    var q=center_p
    var p=chest+Vector2(-106.,26.)
    var lift=out(x)
    var spring=out(t*1.79)
    var go=out(u)
    var c=lumen_hot
    var gold=l_c(L_BRASS)
    var mint=l_c(L_MINT)
    var ink=l_c(L_VIOLET)
    var rim=lumen_rim
    var rot=clock*4.4
    match lumen_id:
        "IMPERVIOUS","FLAME_BARRIER","BLOOD_WALL","EVIL_EYE","EXPECT_A_FIGHT","RAGE","DEMONIC_SHIELD":
            l_ward(t,x,u,a)
        "HAVOC":
            # A single card is torn out of a falling stack. The slash closes
            # early so the card being played by Havoc gets the main beat.
            var gate=q+Vector2(16.,-17.)
            var s1=unit(t*3.1)
            var b=gate+Vector2(-43.,79.)
            for j in 3:
                var back=b+Vector2(4.*j,-6.*j)
                leaf_card(back,.86*s*(1.-.34*go),.37-j*.083,a*.83,ink)
            var at=arc_path(b,b+Vector2(-35.,-162.),gate+Vector2(68.*go,-51.*go),s1)
            var thin=unit((t-.21)*1.71)
            leaf_card(at,1.73*s,.23-.88*s1,a,gold,thin)
            for j in [-1.,1.]:
                var end=gate+Vector2(71.*j,-74.*j)*s
                l_sabre(gate, end,-15.*j,7.6*s,c,a,thin*.65,lift)
                if k>0:l_thorn(b,gate+Vector2(78.*j,33.),end,lift,3.96,ink,a)
                if k==2:flame(end,11.,52.*spring,t,j,c,a)
            l_fragments(gate,u,13+4*k,95.*s,c,a,.22,4.1,71.)
        "CASCADE":
            # The engine sends real auto-play portraits upward to the right.
            # Leave that path open. Run the cascade down the trailing side,
            # then turn the water into the blade hand.
            q=Vector2(-167.,-157.)
            var n=clampi(lumen_charge,0,8)
            var top=q+Vector2(11.,-118.)
            var low=q+Vector2(42.,88.)
            var blue=l_c(Color("#75d6ff"))
            for j in 2+k:
                var dir=(1. if j%2==0 else -1.)
                var bend=q+Vector2(dir*(56.+j*17.),-15.)
                var start=top+Vector2(dir*23.,0.)
                l_stream(start,bend,low,9.6*s,blue if j%2==0 else ink,a*.8,.41*u,spring)
                l_stream(start,bend+Vector2(6.,0.),low,1.6,L_IVORY,a,.41*u,spring)
            for j in n:
                var phase_j=float(j)/maxi(n,1)
                var v=unit((t-.025-.28*phase_j)*1.62)
                var at=arc_path(top+Vector2(47.*(phase_j-.4),0.),q+Vector2(53.*sin(1.45*j),-11.),low+Vector2((phase_j-.51)*88.,0.),v)
                leaf_card(at,(1.09+.37*sine(v))*s,.64*sin(j+v*6.4),a*(1.-smoothstep(.83,1.,v)),gold if upgraded and j==n-1 else blue)
                if k==2:l_flash(at+Vector2(17.,-16.),12.*sine(v),rot,rim,a)
            var return_p=low+Vector2(69.,9.)
            l_stream(low,return_p+Vector2(18.,24.),return_p+Vector2(27.,-29.),5.6*s,blue,a*.86,unit((u-.71)*3.),go)
            l_crescent(low,Vector2(64.,13.)*s*spring,PI*.71,4.8,.0,4.6,blue,a)
            l_fragments(low,u,8+3*k,83.*s,blue,a,-1.571,2.64,46.)
        "DRUM_OF_BATTLE":
            var p0=q+Vector2(0.,3.)
            var size=Vector2(51.,63.)*s*lift
            if size.y>.0:
                l_crescent(p0,size,.04,TAU-.09,-.33,9.,gold,a)
                l_crescent(p0,size*.78,rot,5.54,-.33,3.7,c,a)
            for d in [-1.,1.]:
                var at=p0+Vector2(14.*d,-19.+17.*sin(t*16.+d))
                l_dash(p0+Vector2(81.*d,-78.),at,3.9*s,L_BRASS,a)
                l_flash(at,11.*s,rot,gold,a)
            for j in 2+k:
                var v=unit(1.64*t-.17*j)
                l_crescent(p0,Vector2(97.,116.)*v*s,-.28,TAU-.2,-.33,(1.-v)*6.,gold if j%2==0 else c,a)
            var end=lumen_body+Vector2(46.,73.)
            leaf_card(q.lerp(end,go),1.17*s,.71-go,a,gold)
        "BRAND":
            var p0=q+Vector2(15.,-3.)
            var g=p0+Vector2(0.,-95.*(1.-lift))
            var radius=(33.+17.*spring)*s
            leaf_card(p0,1.41*s,.12,a,c,unit((t-.22)*1.64))
            l_cog(g,radius,rot*.38,c,a,.64*go)
            for j in 3+k:
                var d=along(j*TAU/(3.+k)-1.57)
                l_dash(g+d*16.,g+d*radius*1.6,4.*s,L_FIRE,a)
            l_flower(g,23.*s*spring,-rot*.5,L_FIRE,a,4)
            if k==2:l_thorn(p+Vector2(0.,63.),body+Vector2(14.,118.),g,lift,4.,c,a,7)
            l_fragments(g,u,16+5*k,113.*s,L_FIRE,a,-1.46,2.41,-6.)
        "NOT_YET":
            var mid=p+Vector2(-3.,-14.)
            # A green hand winds backward and becomes a blooming branch.
            l_clock(mid,56.*s*lift,go,mint,a,true)
            for j in 2+k:
                var angle=j*TAU/(2.+k)-rot*.82
                var pos=mid+along(angle)*Vector2(66.,63.)*s
                l_flower(pos,(8.+12.*go)*s,angle,mint if j else rim,a)
            if k>0:
                for j in k:
                    var a1=heel+Vector2(-84.+41.*j,-12.)
                    l_stream(a1,p+Vector2(-121.,47.),chest+Vector2(-8.,7.),6.,mint if j==0 else c,a,.53*u,lift)
        "INFERNAL_BLADE":
            var mid=q+Vector2(8.,11.)
            var base=mid+Vector2(-28.,67.)
            l_crescent(base,Vector2(51.,15.)*lift*s,0.,TAU-.01,.05,5.,L_FIRE,a)
            var blade=base+Vector2(36.,-84.)*spring
            for j in 5+2*k:
                var g=base+Vector2(-37.+j*(78./(4.+k*2)),0.)
                flame(g,(9.+j*.9)*s,(42.+66.*l_n(j))*lift*s,t,j,L_FIRE,a*(1.-.59*u))
            var theta=-1.16+.23*go
            l_razor(blade,69.*s*spring,theta,c,a)
            l_flash(blade+along(theta)*67.*s,22.*spring,theta,gold,a)
            var end=blade+Vector2(53.*go,33.*go)
            leaf_card(end,1.12*go,-.37,a,gold)
            for j in k:
                var d=-1.87+j*1.4
                l_razor(base+along(d)*83.*go,48.*go,d,rim if j else L_FIRE,a*.88)
        "ONE_TWO_PUNCH":
            # Two sequential fist prints open in opposite directions.
            for j in 2:
                var v=unit(1.52*t-.33*j)
                var pos=q+Vector2(j*56.-22.+38.*out(v),28.-52.*j)
                var col=gold if j==0 else c
                var r=(26.+18.*out(v))*s
                if v<=0.:continue
                var vis=a*(1.-smoothstep(.71,1.,v))
                l_crescent(pos,Vector2.ONE*r,-1.42+PI*j,5.*out(v),.0,6.,col,vis)
                for i in 4:
                    var at=pos+Vector2((i-1.5)*11.,-7.+absf(i-1.5)*4.)*s
                    quartz(at,5.61*s,12.*s,.21,vis,col)
                l_dash(pos+Vector2(-24.,12.),pos+Vector2(19.,15.),6.9,col,vis)
                for m in k:
                    var yy=18.+m*11.
                    l_dash(pos+Vector2(-89.,yy),pos+Vector2(-18.,yy),3.,rim,vis)
                l_fragments(pos,v,6+k*4,69.*s,col,vis,.0,2.16)
        "FORGOTTEN_RITUAL":
            var ok=lumen_charge>0
            var pos=q+Vector2(0.,-22.)
            var tone=gold if ok else ink
            var f=1. if ok else .52
            for j in 3+k:
                var th=-1.57+j*TAU/(3.+k)
                var d=along(th)
                var r=(81.-35.*go)*s*lift
                l_crescent(pos,Vector2.ONE*r,th+.13,(TAU/(3.+k)-.23)*f,-rot*.34,5.7,tone,a)
                var jewel=pos+d*r
                quartz(jewel,8.4,15.,th+.64,a,tone)
                l_dash(jewel,pos+d*11.,2.7,tone,a*.78)
            if ok:
                l_flower(pos,28.*spring*s,rot*.7,rim,a,6)
                l_fragments(pos,u,15+3*k,124.*s,gold,a,-.52,4.72,-15.)
            else:
                l_moon(pos,24.*lift,.63,ink,a*(1.-go))
        "PRIMAL_FORCE":
            var n=clampi(lumen_charge,0,5)
            if n==0:
                # Bare palm, only dust. No boulder is created without a card.
                var dust=q-Vector2(0.,23.)
                l_fragments(dust,t,13+k*3,81.*s,L_SMOKE,a,-1.61,3.1,52.)
                l_crescent(dust,Vector2(47.,14.)*lift*s,-rot,4.14,.13,5.,gold,a)
            var raw=l_c(Color("#cf985e"))
            for j in n:
                var th=-1.07+(j-(n-1)*.5)*.71
                var pos=q+along(th)*(56.+27.*go)
                var v=unit(1.55*t-.082*j)
                if v<.58:leaf_card(pos,1.1*s,th+1.57,a,gold,smoothstep(.13,.58,v))
                var amt=smoothstep(.23,.63,v)
                var boulder=(18.+(21. if n<=2 else 13.)*amt)*s
                l_rock(pos,boulder,th+v*1.38,raw,a*amt)
                if n<=2 and k>0:
                    for side in [-1.,1.]:
                        var chip=pos+along(.53+side*1.17+t*1.9)*(boulder+14.)
                        l_rock(chip,11.*s,th+t*4.,gold,a*amt)
                if k==2:l_crescent(pos,Vector2.ONE*(boulder+6.),j+t*4.8,3.71,.51,2.4,L_RUBY,a*amt)
            l_crescent(q+Vector2(0.,45.),Vector2(77.,18.)*lift*s,rot,5.77,-.19,4.2,raw,a)
            if k>0:l_fragments(q,u,9+3*k,94.*s,gold,a,-1.45,2.68)
        "BLAZE":
            var pos=q+Vector2(32.,-17.)
            var dx=lumen_aim.x-lumen_body.x
            var remote=lumen_box.size.x>1. and absf(dx)>155.
            if remote:
                var side=signf(dx)
                # A spark starts on the outgoing side. Only its tail follows
                # across the gap, instead of pinning a beam to the face.
                h=Vector2(lumen_body.x+side*minf(86.,absf(dx)*.31),-132.)
                pos=Vector2(lumen_aim.x-side*minf(116.,.42*absf(dx)),clampf(lumen_aim.y+34.,-151.,-88.))
            var mid=h.lerp(pos,.47)+Vector2(0.,-57.)
            var ember=arc_path(h,mid,pos,spring)
            l_stream(h,mid,pos,6.2*s,c,a,maxf(0.,t*1.7-.38),spring)
            if remote:
                for j in 2+k:
                    var f1=unit(2.*u-j*.096)
                    var at=pos+Vector2((j-1.-k*.5)*12.,-9.)
                    var to=Vector2(lumen_aim.x-signf(dx)*47.,pos.y-11.-9.*j)
                    var m=at.lerp(to,.68)+Vector2(0.,-39.-13.*j)
                    l_stream(at,m,to,3.1,gold,a,f1-.49,f1)
                    l_flash(arc_path(at,m,to,f1),10.*sine(f1),rot,gold,a)
            glow(ember,Vector2.ONE*57.*s,L_FIRE,a*.58)
            for j in 3+k:
                var p0=ember+Vector2((j-1.-k*.5)*16.,21.)
                var h1=(49.+29.*l_n(j)+21.*sin(t*9.+j*3.4))*s*lift
                flame(p0,12.*s,h1,t,j,L_RUBY if k==2 else L_FIRE,a)
                flame(p0-Vector2(1.,2.),7.9*s,h1*.66,t,j+.56,L_BRASS,a*.94)
                if k==2:diamond(p0-Vector2(0.,h1+8.),8.,2.4,1.63,fade(gold,a))
            l_crescent(ember+Vector2(0.,21.),Vector2(39.,12.)*s*lift,rot,5.58,.08,3.7,gold,a)
            l_flash(ember,15.*s*lift,-.24,L_IVORY,a*.73)
            for j in 2+k:
                var r=ember+Vector2(2.,-22.-17.*j-24.*go)
                l_dash(r+Vector2(-16.,17.),r,3.3,gold,a)
                l_dash(r+Vector2(16.,17.),r,3.3,gold,a)

func l_rock(p:Vector2,r:float,angle:float,c:Color,a:float):
    if a<.02 or r<1.:return
    var center_v=p+Vector2(4.,-8.)
    for j in 7:
        var v=along(angle+j*TAU/7.)*(.83+.19*sin(j*3.11))*r
        var e=along(angle+(j+1)%7*TAU/7.)*(.83+.19*sin((j+1)%7*3.11))*r
        poly([p+v,p+e,center_v],fade(c.lerp(L_NIGHT,(j%3)*.26),a))
        draw_line(p+v,p+e,fade(lumen_rim,.9*a),1.58,true)

# No shared block plate here. When one of these casts is active for
# its own real block grant the secondary ward artist yields the foreground.
func l_ward(t:float,x:float,u:float,a:float):
    var k=lumen_grade
    var s=lumen_scale
    var inst=out(x)
    var o=out(u)
    var f=out(t*1.84)
    var beat_light=sine((clock-block_at)/.25)
    var b=1.+.073*beat_light
    var c=l_c(L_AZURE)
    var sun=l_c(L_BRASS)
    var hot=lumen_hot
    var edge_c=lumen_rim
    # Outside the gaze and the health meter, even in a lunging pose.
    var q=Vector2(maxf(107.,lumen_body.x+94.),-148.)
    var h=lumen_hand
    var base=Vector2(q.x,-19.)
    var z=clock*5.
    match lumen_id:
        "IMPERVIOUS":
            var extent=(.44+.55*inst)*s
            var p=q+Vector2(18.*o,0.)
            var corners=[]
            for j in 6:
                var angle=j*PI/3.-1.571
                corners.append(p+(along(angle)*Vector2(66.,94.)*extent).rotated(-.10))
            for j in 6:
                var left:Vector2=corners[j]
                var right:Vector2=corners[(j+1)%6]
                var mid=left.lerp(right,.52)
                var start=p.lerp(mid,.42+.19*o)
                var ink=c if j%2==0 else edge_c
                poly([start,left,right],fade(ink,(.16+.18*beat_light)*a))
                ward_line([start,left,right,start],fade(ink,a*.94),1.8+.86*k)
                l_dash(left.lerp(right,.12),left.lerp(right,.87),4.4,ink,a)
                quartz(mid.lerp(p,.13),4.6,11.,(p-mid).angle(),a,ink)
                if k==2:l_dash(left,left+(left-p)*.28,4.3,L_RUBY,a)
            glow(p,Vector2(51.,89.)*s,c,a*(.25+.27*beat_light))
            l_mark(p,Vector2(21.,40.)*s*b,-.13,c,a)
            for j in k:
                var r=Vector2(79.+13.*j,97.+10.*j)*extent
                l_crescent(p,r,z+j*PI,4.25,-.14,4.4,edge_c,a)
        "FLAME_BARRIER":
            # Spines point toward the aggressor. Interior embers travel back.
            var p=q+Vector2(-16.+24.*inst,7.)
            var r=Vector2(57.,97.)*s
            var ink=l_c(Color("#ff972f"))
            l_crescent(p,r,-1.53,3.09*inst,.0,14.*s,ink,a)
            l_crescent(p,r*.81,-1.43,2.89*inst,.0,3.53,hot,a)
            var n=7+k*2
            for j in n:
                var th=-1.24+2.48*j/(n-1.)
                var d=along(th)
                var v=unit((x-.35*j/n)*1.8)
                var tooth=p+d*r
                var end=tooth+d*(19.+14.*cos(3.*th)+14.*beat_light)*v*s
                l_dash(tooth-d*8.,end,6.9,ink,a)
                flame(tooth,10.*s,(29.+20.*l_n(j))*v*s*(1.-.47*u),t,j,ink,a*.82)
                if j%2==0:l_flash(end,9.3*b,th,edge_c,a)
            if k==2:
                for j in 2:
                    var from=base-Vector2(j*56.,4.)
                    l_thorn(from,from+Vector2(164.,-58.),q+Vector2(97.+j*17.,-88.),inst,4.4,L_RUBY,a,6)
        "BLOOD_WALL":
            var n=5+2*k
            var r=s*(1.+beat_light*.04)
            for j in n:
                var d=absf(j-(n-1)*.5)
                var delay=.045*d
                var lift=smoothstep(.0,.33,t-delay)
                var start=base+Vector2((j-(n-1)*.5)*16.,-10.-d*d)
                var top=start+Vector2(18.-3.*d,-(201.-d*23.)*r*lift)
                var m=start.lerp(top,.51)+Vector2(9.*sin(j+u*4.),0.)
                l_stream(start,m,top,10.8,L_CLARET,a*.95)
                l_stream(start,m+Vector2(11.,0.),top,2.3,hot,a)
                quartz(top,5.67*s*lift,14.*s*lift,.08,a,edge_c)
                var from=chest+Vector2(7.,17.)
                var p=arc_path(from,lumen_body+Vector2(0.,115.),start,unit(x*1.4-delay))
                if x<.91:diamond(p,7.3,4.85,.84,fade(hot,a))
            l_crescent(base,Vector2(87.,14.)*s*inst,-PI,PI,-.068,4.6,hot,a)
            if k>0:l_flower(q+Vector2(12.,24.),(18.+k*6.)*inst,-.32*z,edge_c,a)
        "EVIL_EYE":
            var p=q+Vector2(14.,-16.)
            var width=64.*s*f
            var he=(44.+9.*k)*s*f*(1.-.73*pow(maxf(.0,sin(t*7.47+3.21)),9.))
            var ink=l_c(L_VIOLET)
            glow(p,Vector2(92.,74.)*s,L_PLUM,a*.88)
            for i in [-1.,1.]:
                var l=p-Vector2(width,0.)
                var rt=p+Vector2(width,0.)
                l_stream(l,p+Vector2(0.,he*2.*i),rt,9.,ink,a)
                l_stream(l,p+Vector2(0.,he*2.39*i),rt,2.,edge_c,a)
                if k==2:l_thorn(l,p+Vector2(0.,he*3.31*i),rt,f,3.5,hot,a*.91,7)
            if he>1.:
                draw_circle(p,he*.58,fade(L_NIGHT,a))
                l_crescent(p,Vector2.ONE*he*.63,z,TAU-.11,.0,5.3,ink,a)
                quartz(p+Vector2(6.*sin(z),0.),he*.125,he*.53,.0,a,hot)
                l_flash(p-Vector2(he*.14,he*.26),10.*f,z,edge_c,a)
            if lumen_charge>0:
                var e=p+Vector2(-37.,52.)
                l_mark(e,Vector2(26.,35.)*inst,.24,c,a)
                l_mark(e+Vector2(68.,-4.),Vector2(26.,35.)*inst,-.24,c,a)
            else:l_mark(p+Vector2(0.,58.),Vector2(20.,33.)*inst,.0,c,a)
            if k>0:l_crescent(p,Vector2(84.,89.)*s,z,4.71,-.21,3.,ink,a)
        "EXPECT_A_FIGHT":
            var n=clampi(lumen_charge,0,5)
            var p=q+Vector2(0.,12.)
            l_mark(p,Vector2(38.,60.)*s*inst,.0,c,a)
            for j in n:
                var th=-1.32+.44*(j-(n-1)*.5)
                var pos=p+along(th)*(71.+13.*o)*s
                leaf_card(pos,(1.35 if n<=3 else 1.17)*s*f,th+1.57,a,sun)
                l_razor(pos+Vector2(4.,0.),21.*inst,th,sun,a)
                var arrow=pos+Vector2(3.,19.+13.*o)
                for i in [-1.,1.]:
                    l_dash(arrow+Vector2(9.*i,-9.),arrow,2.42,edge_c,a)
            for j in k:
                var g=p+Vector2(-22.+51.*j,0.)
                l_sabre(g+Vector2(-21.,53.),g+Vector2(31.,-61.),-17.,4.,hot if j else sun,a,.7*u,inst)
        "RAGE":
            for j in [-1.,1.]:
                var pos=q+Vector2(j*34.,5.-29.*inst)
                l_razor(pos+Vector2(0.,27.),55.*s*f,-1.57+j*.49,hot,a)
                l_crescent(q,Vector2(76.,69.)*s*inst,PI*.51*j-.96,1.91,.0,5.67,hot,a)
                if k==2:l_thorn(q+Vector2(0.,54.),pos+Vector2(j*101.,21.),pos+Vector2(j*4.,-73.),inst,4.34,hot,a)
            l_mark(q+Vector2(0.,29.),Vector2(26.,33.)*s*inst,.0,c,a)
            if k>0:l_fragments(q,u,10+3*k,109.*s,hot,a,-1.4,2.41)
        "DEMONIC_SHIELD":
            # A horned buckler blooms in the gap. Keep the receiver's
            # original block icon unobscured, including on a left-hand ally.
            var end=q+Vector2(41.,-18.)
            var start=q
            var supply=1.
            var dx=lumen_aim.x-lumen_body.x
            var remote=lumen_box.size.x>1. and absf(dx)>155.
            if remote:
                var toward=signf(dx)
                var gap=absf(dx)
                supply=clampf(gap/405.,.63,.96)
                start=Vector2(lumen_body.x+toward*minf(97.,gap*.36),-106.)
                end=Vector2(lumen_aim.x-toward*minf(144.,gap*.46),clampf(lumen_aim.y+11.,-156.,-110.))
            var p=arc_path(start,start.lerp(end,.48)+Vector2(0.,-36.),end,out(unit(u*1.54)))
            var fuel=clampf(sqrt(float(lumen_charge)/32.),0.,1.)
            var r=inst*s*(.74+.39*fuel)*supply
            if remote:
                var point_v=Vector2(lumen_aim.x-signf(dx)*54.,end.y+55.)
                var mote=unit(u*1.64-.29)
                l_stream(p,p.lerp(point_v,.6)+Vector2(0.,39.),point_v,3.4,c,a,mote-.47,mote)
                l_flash(p,21.*r*sine(u),.37,edge_c,a)
            for d in [-1.,1.]:
                l_sabre(p+Vector2(18.*d,-28.)*r,p+Vector2(62.*d,-101.)*r,48.*d,11.*r,hot,a)
                for j in k:
                    var e=p+Vector2(d*(58.+16.*j),10.)*supply
                    l_thorn(p+Vector2(0.,63.)*supply,e+Vector2(d*32.,26.)*supply,e-Vector2(0.,31.)*supply,inst,5.*supply,L_MAUVE,a)
            l_mark(p,Vector2(41.,65.)*r,.0,hot,a)
            l_crescent(p,Vector2(53.,76.)*r,1.38,4.6,.16,3.3,c,a)
    if beat_light>.03:
        l_crescent(q,Vector2(89.,103.)*b,-1.16,2.32,.0,3.,edge_c,beat_light*a)
        l_flash(q+Vector2(44.,-11.),22.*beat_light,z,L_IVORY,a)

# Complement the original art. Never double the central flash or the stock
# portrait panel. Gameplay hints stay small and descriptive in normal form.
# Twin facets keep arrows clear on pale enemies without covering a number.
func l_fletch(p:Vector2,dir:Vector2,r:float,c:Color,a:float):
    if r<.75 or a<.008:return
    var b=p-dir*(.66*r)
    var n=dir.orthogonal()
    for sign_i in [-1.,1.]:
        var wing=p+(n*.92*sign_i-dir*1.26)*r
        poly([p+dir*4.,wing+n*sign_i*6.-dir*6.,b-dir*6.],fade(L_NIGHT,.78*a))
        poly([p,wing,b],fade(c if sign_i<0. else c.lerp(L_IVORY,.27),a))
        draw_line(wing,p,fade(L_IVORY,.89*a),2.,true)

func l_strong_attack(t:float,x:float,u:float,a:float):
    var k=lumen_grade
    var s=lumen_scale
    var c=lumen_hot
    var rim=lumen_rim
    var gold=l_c(L_BRASS)
    var blue=l_c(L_AZURE)
    var rise=out(x)
    var v=out(u)
    var z=clock*7.5
    var f=out(t*1.31)
    var spin=1. if beat%2==0 else -1.
    var small=a*[.79,.91,1.][k]
    if target:
        var q=Vector2.ZERO
        var r=(68.+30.*f)*s
        var low=Vector2(0.,clampf(foot.y-13.,56.,105.))
        match lumen_id:
            "BASH":
                # The rim of the wound pulls apart under the second blade.
                # Preserve the fine original seal, but give the break a silhouette.
                var wake=out(t*2.87)
                var mid=Vector2(-18.,18.)*s
                var cut=[Vector2(-69.,-55.),Vector2(-20.,13.),Vector2(2.,-9.),Vector2(54.,61.)]
                for i in 3:
                    var b=mid+cut[i]*s*wake
                    var e=mid+cut[i+1]*s*wake
                    if b.distance_squared_to(e)<.45:continue
                    draw_line(b,e,fade(L_NIGHT,.88*a),16.*s,true)
                    draw_line(b,e,fade(c,a),10.*s,true)
                    draw_line(b,e,fade(L_IVORY,a),3.1*s,true)
                var fork=mid+cut[1]*s*wake
                l_dash(fork,fork+Vector2(-33.,48.)*s*f,7.,gold,a)
                if k>=1:
                    for d in [-1.,1.]:
                        var p=mid+Vector2(53.,-41.)*d*wake
                        l_sabre(p-Vector2(35.,24.),p+Vector2(34.,23.),-14.*d,7.,rim,a,.34*t,.39+.61*wake)
                if k==2:
                    l_thorn(mid-Vector2(86.,72.),Vector2(-138.,61.),mid+cut[3],f,6.,c,a)
                    l_fragments(mid,t,8,109.,L_RUBY,a,2.12,1.47)
            "POMMEL_STRIKE":
                # Foreshortened ruby pommel, brass bezel and swept crossguard.
                # The card that flies off the hilt is the actual draw cue.
                var drive=out(t*3.58)
                var axis=along(-.20)
                var perp=axis.orthogonal()
                var p=axis*(-79.+70.*drive-32.*smoothstep(.22,.76,t))
                var b=p-axis*(48.+12.*drive)*s
                l_dash(b-axis*87.,p,9.*s,gold,a)
                l_dash(b-axis*72.+perp*13.,p+perp*13.,3.*s,rim,a*.85)
                for sign_i in [-1.,1.]:
                    var h=perp*sign_i
                    var end=b+h*54.*s+axis*23.
                    l_stream(b,b+h*63.-axis*25.,end,8.*s,gold,a,.0,.32+.68*drive)
                    quartz(end,6.*s,13.*s,1.22*sign_i,a,rim)
                var rj=(17.+14.*drive)*s
                draw_circle(p,rj*1.16,fade(L_NIGHT,.93*a))
                ring(p,rj,1.,.13+t,TAU,fade(gold,a),7.*s)
                quartz(p,rj*.75,rj*.86,-.39+t*.67,a,c)
                l_flash(p-Vector2(7.,6.),(8.+17.*sine(t*1.29))*s,-.27,L_IVORY,a)
                for i in k:
                    var pos=b+Vector2(-18.-i*34.,i*29.-49.*f)
                    leaf_card(pos,1.31-.13*i,-.55+.41*i,a*drive,gold if i==0 else c)
                if k==2:l_fragments(p,t,12,125.,gold,a,-.25,2.03)
            "STRIKE_IRONCLAD":
                # One uncomplicated diagonal cut. Bloom is limited to its edge.
                l_sabre(Vector2(-141.,-102.),Vector2(131.,94.),.0,4.5+.96*k,rim,a*.97,.37*t,.48+.52*f)
                for i in k:
                    var offset=Vector2(-9.-i*13.,28.+i*22.)
                    l_sabre(offset+Vector2(-113.,-76.),offset+Vector2(91.,64.),(i*2.-1.)*16.,5.7+i*2.,c,a,.64*t,.42+.58*f)
                if k==2:l_fragments(q,t,11,145.,rim,a,-.64,1.22)
            "FIGHT_ME":
                # Two uprights race one another on opposite beats, like a duel.
                var th=spin*.44
                for i in 2+k:
                    var sign_i=1. if i%2==0 else -1.
                    var hot=sign_i==spin
                    var ink=gold if hot else c
                    var m=out(unit((t-.042*i)*1.99))
                    var top=Vector2(sign_i*(36.+floor(i*.5)*31.),36.-m*(106. if hot else 83.)+18.*floor(i*.5))*s
                    var b=top+Vector2(0.,83.*m)
                    l_dash(b,top+Vector2(0.,8.),8.*s,ink,a)
                    l_fletch(top,Vector2.UP,26.*s*m,ink,a)
                if k==2:l_crescent(q,Vector2.ONE*r,th+PI,4.3,-.23,9.,c,a)
            "THUNDERCLAP":
                for i in k:
                    var sign_i=1. if i==0 else -1.
                    var start=Vector2(sign_i*(121.+i*29.),-118.)
                    var end=Vector2(23.*sign_i,17.)
                    bolt(start,end,14.,a*(1.-t),3.8,13.+floor(t*9.)+i)
                    l_crescent(low,Vector2(119.,18.)*s*f,PI*i,3.06,.03,3.8,blue if i==0 else c,a)
            "HEADBUTT":
                # A compressed bow wave, with quick forward speed lines and a
                # slower second crest. No heavy central object like Pommel.
                var drive=out(t*2.55)
                var at=Vector2(-41.+107.*drive,7.-21.*drive)
                for i in 3+k:
                    var c2=gold if i==0 else c if i>=3 else rim
                    var dist=at-Vector2(i*26.,2.*i)
                    var size=Vector2(37.+4.*i,88.-i*10.)*s*(.36+.64*drive)
                    var w=(18.-i*2.5)*s
                    l_crescent(dist,size*1.02,-1.56,3.12,-.14,w+6.,L_NIGHT,a*.77)
                    l_crescent(dist,size,-1.51,3.02,-.14,w,c2,a)
                for j in range(-2,3):
                    var p=Vector2(12.-13.*absf(j),j*23.-12.)*s
                    var b=p-Vector2((167.-21.*absf(j))*(1.-t*.43),-8.)
                    l_dash(b,p,(6. if j==0 else 3.6)*s,gold if j%2 else rim,a)
                l_fragments(at,t,7+3*k,116.,gold,a,-.11,1.68)
            "ANGER":
                # A second sliver burns away in the same direction as the blade.
                var echo=Vector2(-21.,55.)*f
                var end=Vector2(86.,-61.)*s
                var start=Vector2(-107.,58.)*s
                l_sabre(start+echo,end+echo,49.,9.*s,c,a,.28*t,.37+.63*f)
                for j in 2+k:
                    var p=(start+echo).lerp(end+echo,.24+.153*j)
                    var flicker=unit((t-.055*j)*1.67)
                    flame(p,13.*s,(88.+36.*sin(7.31*j))*s*sine(flicker),t,j,c,a*.81)
                if k==2:l_flower(start+echo*.1,25.*sine(t),z,c,a)
            "TEAR_ASUNDER":
                # Tear along one folded line. The facets on both sides start
                # locked together, peel apart and spring outward. The wound
                # switches direction with the upstroke, even in long chains.
                var dir=along((.803+.102*sin(beat*1.65))*spin)
                var n=dir.orthogonal()
                var mid=Vector2(-6.,11.)*s
                var rip=out(2.94*t)
                var spread=(5.+29.*smoothstep(.06,.57,t))*(1.-.52*smoothstep(.68,1.,t))
                var folds=[-122.,-83.,-58.,-28.,0.,24.,50.,75.,118.]
                var cuts=[0.,4.,-9.,9.,-8.,12.,-5.,5.,0.]
                var shadow=lumen_deep.lerp(L_NIGHT,.59)
                for sign_i in [-1.,1.]:
                    var ink=c if sign_i>0. else rim
                    var side=n*sign_i
                    var last_p=mid-dir*122.*s
                    var last_v=last_p
                    for j in range(1,9):
                        var mag=sin(float(j)*PI/8.)
                        var tip=float(folds[j])
                        var pace=unit((rip*304.-tip-122.)*.031)
                        if pace<.002:break
                        var root=mid+s*(dir*tip+n*float(cuts[j])*(.51+.49*rip))
                        var point=root+side*mag*spread*s*pace
                        var finish=last_v.lerp(point,pace)
                        var seam=last_p.lerp(root,pace)
                        strip(last_p,last_v,finish,seam,fade(shadow,a*.88),fade(ink,.75*a),fade(ink,.75*a),fade(shadow,a*.88))
                        if last_v.distance_squared_to(finish)>.49:
                            draw_line(last_v,finish,fade(L_NIGHT,.92*a),(8.+9.*mag)*s,true)
                            draw_line(last_v,finish,fade(ink,a),(4.+5.4*mag)*s,true)
                            draw_line(last_v,finish,fade(L_RADIANT,.96*a),(1.+2.*mag)*s,true)
                        if j%2==0 and j<=6 and pace>.11:
                            var leap=out(t*2.1)*pace
                            var thorn=finish+(side*(27.+27.*mag+8.*k)+dir*(20.+6.*mag))*leap*s
                            var foot_s=finish-dir*18.*pace*s
                            poly([foot_s,thorn,finish+dir*5.*s],fade(L_NIGHT,.91*a))
                            poly([foot_s+dir*4.*s,thorn-dir*2.*s,finish],fade(ink,a))
                            l_dash(finish-side*4.,thorn,3.4*s,ink,a)
                        last_p=root
                        last_v=point
                    if k>=1:
                        var spark=mid+side*spread*.88*s
                        l_fragments(spark,t,6+2*k,101.,ink,a,side.angle(),1.47)
                        l_sabre(spark-dir*76.*s,spark+(dir*63.+side*59.*f)*s,-sign_i*41.,6.4*s,gold,a,t*.75,rip)
                    if k==2:
                        l_thorn(mid-dir*96.*s,mid+side*137.*s,mid+dir*91.*s,rip,6.5,L_MAUVE,a*.86)
                        l_flash(mid+side*spread*s+dir*25.,23.*sine(t*1.34),z,ink,a)
            "CONFLAGRATION":
                for j in k:
                    var ink=gold if j==0 else c
                    var rr=Vector2(85.+j*18.,23.+j*6.)*s*f
                    l_crescent(low,rr,z+j*PI,4.63,-.24+j*.41,6.,ink,a)
                    for i in [-1.,1.]:
                        flame(low+Vector2(i*(73.+j*16.),-7.),13.,(97.+j*19.)*(1.-t),t,i,ink,.72*a)
            "BODY_SLAM":
                var weight=sqrt(clampf(block_charge/44.,0.,1.))
                var plate=Vector2(9.,7.)*f
                var height=(45.+27.*weight)*s*(.56+.44*f)
                l_mark(plate,Vector2(.79*height,height),-.12,blue,a)
                for sign_i in [-1.,1.]:
                    var h=Vector2(-1.,.22*sign_i)
                    l_dash(plate+h*(126.+weight*32.)*f,plate+h*48.,(6.+weight*5.)*s,blue,a)
                for i in k:
                    var angle=.44+i*2.81+z*.4
                    l_crescent(q,Vector2.ONE*(r+14.*i),angle,3.17,.1,6.+3.*weight,blue if i==0 else c,a)
                    for j in 5:
                        var th=angle+.57*j
                        quartz(along(th)*(r+13.*i),5.,(11.+weight*9.)*(1.-t),th+1.57,small,blue)
            "BREAK":
                # A hard cleave knocks the armor apart in two different halves.
                for sign_i in [-1.,1.]:
                    var axis=along(-.76)*sign_i
                    var pos=axis*(27.+56.*f)
                    var n=axis.orthogonal()
                    var back=pos-axis*38.*s
                    var top=back+n*61.*s
                    var base=back-n*55.*s
                    var rim1=pos+axis*24.*s+n*23.*s
                    var rim2=pos+axis*29.*s-n*39.*s
                    strip(top,base,rim2,rim1,fade(L_NIGHT,.88*a),fade(lumen_deep,a),fade(gold,.62*a),fade(L_NIGHT,.9*a))
                    ward_line([top,base,rim2,rim1,top],fade(gold,a),4.*s)
                    quartz(pos+axis*3.,11.*s,33.*s,axis.angle(),a,rim)
                    for j in k:
                        quartz(pos+axis*(27.+19.*j),9.+j*2.,21.*s,axis.angle()+t*2.1,small,c)
                if k==2:l_cog(q,81.*s,z*.22,c,.64*a,.9*f)
            "UNRELENTING":
                for j in 2+k:
                    var g=Vector2(39.*j-162.+158.*f,35.-7.*j)*s
                    l_fletch(g,along(-.14),39.*s*(.47+.54*f),c if j%2==0 else gold,a)
                if k==2:l_sabre(Vector2(-127.,90.),Vector2(109.,-83.),-98.,8.,c,a,.42*t,.43+.57*f)
            "THRASH":
                var fall=phase=="thrash_fall"
                var dir=Vector2(.26,.96) if fall else Vector2(.94,-.34)
                var n=dir.orthogonal()
                var base=n*(17. if fall else 9.)
                # First the corner of the card, then the blow which crushes it.
                for j in 2+k:
                    var d=n*(j-(1.+k)*.5)*33.
                    var p=base+dir*(44.*f-8.)+d
                    l_dash(p-dir*141.*s,p,12.*s,c if fall else gold,a)
                    l_fletch(p,dir,23.*s*f,rim,a)
                for j in [-1.,1.]:
                    var p=base+n*j*(38.+43.*f)-dir*16.
                    leaf_card(p,(1.37+.34*f)*s,j*(.25+t*2.61),a,gold if not fall else c,.5*t)
                if k==2:l_fragments(q,t,15,113.,c,a,dir.angle(),2.26)
            "TWIN_STRIKE":
                var back=phase=="pair_return"
                var angle=-.71 if back else .66
                var dir=along(angle)
                var side=dir.orthogonal()*(-1. if back else 1.)
                var ink=L_RUBY if not back else Color("#fec4dd")
                # Each stroke describes the other half of a flower. The second
                # one catches light on the returning edge, not on both edges.
                var start=-dir*106.*s+side*32.
                var end=dir*115.*s+side*32.
                var end_f=out(t*2.31)
                l_sabre(start,end,(-1. if back else 1.)*95.*s,11.5*s,ink,a,.63*t*t,.36+.64*end_f)
                var pos=start.lerp(end,.53)+side*41.
                l_flower(pos,21.*end_f*s,-z*.31,ink,a)
                for j in k:
                    var b=pos.lerp(start if j==0 else end,.56)
                    l_flower(b,18.*end_f,z*.42,c if j==0 else L_MAUVE,a)
                if k==2:
                    l_crescent(q,Vector2.ONE*r*1.05,angle+.12,3.08,-angle,8.,L_MAUVE,a)
            "FIEND_FIRE":
                # One fiery stroke per real hit. Alternate the trajectory,
                # and leave the old glow and the native fire in the back.
                var sweep=along(.55*spin-.07)
                var mark=Vector2(19.*sin(beat*2.34),26.-(beat%3)*19.)
                var length=96.*s
                var start=mark-sweep*length
                var finish=mark+sweep*length
                l_sabre(start,finish,37.*spin,11.*s,L_FIRE,a,.83*t*t,unit(.29+3.6*t))
                l_sabre(start+Vector2(0.,5.),finish,28.*spin,4.*s,rim,a,.85*t*t,unit(.25+3.3*t))
                for i in k:
                    var g=low+Vector2((1.-2.*i)*56.,-38.)
                    l_thorn(g,Vector2(139.*(1.-2.*i),-52.),Vector2(21.*spin,-87.),.31+.69*f,4.*s,c if i else L_FIRE,a)
                    l_flash(g,15.*s,z,rim,a)
        return
    # Returning card / paired strength / free next attack are read on the
    # caster's side so the damage digits on the receiver always stay legible.
    var near=chest+Vector2(-98.,4.)
    var far=body+Vector2(83.,-17.)
    var foot_v=heel+Vector2(-8.,-19.)
    var safe_tip=grip.lerp(tip,.83)
    safe_tip.y=minf(-32.,safe_tip.y)
    match lumen_id:
        "POMMEL_STRIKE":
            for j in (2 if upgraded else 1):
                var f1=unit((t-.115-.11*j)*1.4)
                var start=far+Vector2(113.,24.)
                var bend=far+Vector2(16.,-71.)
                var end=body+Vector2(61.-j*17.,74.)
                var p=arc_path(start,bend,end,f1)
                l_stream(start,bend,end,4.5*s,gold,a,f1-.38,f1)
                leaf_card(p,(1.16+.39*sine(f1))*s,-f1*.81,small*sine(f1),gold)
            if k==2:l_cog(grip,24.*rise,z,c,.83*a)
        "HEADBUTT":
            var f1=unit((t-.04)*1.27)
            var start=near+Vector2(-28.,104.)
            var end=near+Vector2(0.,-36.)
            var bend=near+Vector2(-111.,-26.)
            var p=arc_path(start,bend,end,out(f1))
            l_stream(start,bend,end,4.6*s,gold,a,out(f1)-.62,out(f1))
            leaf_card(p,1.41*s,.59-1.01*f1,small,gold)
            for j in k+1:
                var h=end+Vector2(j*-3.,j*6.+18.)
                l_dash(h-Vector2(20.,0.),h+Vector2(19.,-3.),2.6,rim,a*v)
        "ANGER":
            var p=body+Vector2(-74.,12.)
            for j in 2:
                var g=p+Vector2(-1.+2.*j,.68)*38.*v
                leaf_card(g,1.39*s,(2*j-1)*.52*v,a*sine(t),c)
                if k>0:flame(g+Vector2(0.,16.),11.*s,34.*s*v,z*.15,j,c,.71*a)
            if k==2:l_flower(p,18.*rise,z,rim,a)
        "FIGHT_ME","UNRELENTING":
            var n=1+k
            for i in n:
                if lumen_id=="FIGHT_ME":
                    var pos=near+Vector2(12.*i,69.-95.*f+22.*i)
                    l_dash(pos+Vector2(-21.,19.),pos,4.8,gold,a)
                    l_dash(pos+Vector2(21.,19.),pos,4.8,gold,a)
                else:
                    var pos=far+Vector2(29.+24.*i,16.-21.*i)
                    l_crescent(pos,Vector2(13.,23.)*s,.21+z,5.63,.46,3.8,gold,small)
                    l_flash(pos+Vector2(21.,-11.),12.*rise,z,rim,a)
        "THRASH":
            if beat==0:
                var pos=grip+Vector2(-39.*(1.-f),19.+11.*f)
                leaf_card(pos,s,.37+t,a,gold,t*1.52)
                l_fragments(pos,t,7+4*k,63.,gold,a,-.31,1.3)
        "TEAR_ASUNDER","BREAK","STRIKE_IRONCLAD","BASH":
            if k>0:
                var pos=grip.lerp(safe_tip,.57)
                var dir=grip.direction_to(safe_tip)
                var n=dir.orthogonal()
                l_stream(grip,pos+12.*n,safe_tip,3.6,c,a,.4*u,rise)
                l_stream(grip,pos-12.*n,safe_tip,2.1,rim,a,.4*u,rise)
                if k==2:
                    for j in 3:
                        var p=grip.lerp(safe_tip,.22+.30*j)
                        l_flash(p,(8.+3.*j)*sine(t),dir.angle(),L_MAUVE,a)
        "TWIN_STRIKE":
            if k>0:
                for i in 2+k:
                    var pos=grip.lerp(safe_tip,i*.24)+along(z+i*2.)*17.
                    petal(pos,(9.+i*2.)*rise,z+i,a,PALE if spin<0. else c)
        "THUNDERCLAP","CONFLAGRATION","FIEND_FIRE","BODY_SLAM":
            if k>0:
                var p=far if lumen_id=="BODY_SLAM" else safe_tip if lumen_id=="THUNDERCLAP" else palm
                for i in k:
                    l_crescent(p,Vector2(47.+i*18.,29.+i*7.)*rise,z+i*PI,4.36,-.43,3.81,rim if i else c,.74*a)
                if k==2:l_fragments(p,t,13,65.,c,.82*a,-.41,2.84)

func l_strong_skill(t:float,x:float,u:float,a:float):
    var k=lumen_grade
    var s=lumen_scale
    var lift=out(x)
    var go=out(u)
    var f=out(t*1.75)
    var rot=t*3.67
    var at=Vector2(maxf(99.,eyes.x+68.),-151.)
    var cast=bloom+Vector2(47.,-19.)
    cast.x=maxf(cast.x,eyes.x+65.)
    var rear=chest+Vector2(-104.,7.)
    var floor_p=ground+Vector2(0.,-20.)
    var chill=l_c(L_AZURE)
    var hot=lumen_hot
    var white=lumen_rim
    var ochre=l_c(L_BRASS)
    var eased=sine(t)
    var subtle=a*(.67 if k==0 else .86 if k==1 else 1.)
    match lumen_id:
        "DEFEND_IRONCLAD":
            # Follow the actual plate, including the short and late Bash links.
            var hit_after=unit((clock-cue)/.26)
            var dest=body+Vector2(125.+14.*hit_after,-11.)
            var p=grip.lerp(dest,lift)
            if k==0:
                l_flash(p+Vector2(29.,-31.)*lift,14.*eased,.25,L_IVORY,a)
            for j in k:
                var side=-1. if j==1 else 1.
                var r=Vector2(54.+13.*j,84.+11.*j)*lift
                l_crescent(p,r,-1.21+j*PI,2.67,-.14,5.6,chill if j==0 else hot,a)
                l_mark(p+Vector2(49.*side,8.)*lift,Vector2(14.,24.)*lift,-.28*side,white,a)
            if k==2:
                for d in [-1.,1.]:
                    l_stream(p+Vector2(d*24.,-30.),p+Vector2(d*79.,-42.),p+Vector2(d*61.,-113.),6.,L_RUBY,a,.2*u,lift)
        "BATTLE_TRANCE":
            # Gathering cards cross a narrowing slit which seals shut.
            var p=cast+Vector2(27.,27.)
            var stop=smoothstep(.33,.59,t)
            var r=(33.+14.*go)*s
            for j in [-1.,1.]:
                var pos=p+Vector2(0.,j*35.*(1.-stop))
                l_dash(pos-Vector2(r,0.),pos+Vector2(r,0.),2.8,chill,subtle*lift)
            l_flash(p,23.*stop,.0,white,a)
            if stop>.01:
                l_sabre(p-Vector2(r,0.),p+Vector2(r,0.),0.,7.*s,white,a,.23*u,stop)
            if k>0:
                l_cog(p,r,-rot,ochre,subtle*.78,1.-stop)
                if k==2:l_moon(p,54.*go,-rot,hot,a)
        "BLOODLETTING":
            # The red bead forms at the wrist, beyond the damage number.
            # Release after the game's self-damage burst, while the hand opens.
            var p=chest+Vector2(-83.,38.)
            var amount=3 if upgraded else 2
            var bead=26.*s*out(t*4.25)*(1.-smoothstep(.43,.68,t))
            if bead>.8:
                var peak=p-Vector2(0.,bead*1.91)
                var tip_l=p-Vector2(bead,0.)
                var tip_r=p+Vector2(bead,0.)
                draw_circle(p,bead*1.09,fade(L_NIGHT,.94*a))
                poly([peak,tip_l,tip_r],fade(hot,a))
                draw_circle(p,bead,fade(hot,a))
                l_crescent(p,Vector2.ONE*bead*.78,.19,2.74,.21,bead*.26,white,a)
                glow(p,Vector2.ONE*bead*2.38,hot,.47*a)
            for i in amount:
                var part=unit((t-.419-.047*i)*2.51)
                if part<=.001:continue
                var q=rear+Vector2(-71.+49.*i,-64.-17.*(i%2))
                var bend=rear+Vector2(-142.+45.*i,79.-i*59.)
                var at1=out(part*.69)
                var g=arc_path(p,bend,q,at1)
                l_stream(p,bend,q,7.4*s,hot,a,at1-.54,at1)
                l_stream(p,bend,q,2.3*s,white,a,at1-.41,at1)
                l_flash(g,(26.+k*4.)*sine(part),.37,ochre,a)
                quartz(g,11.*s*sine(part),22.*s*sine(part),i*.18-.22,a,ochre)
            if k>0:l_crescent(p,Vector2.ONE*42.*lift,rot,4.73,.11,7.,hot,a)
            if k==2:l_thorn(floor_p,rear+Vector2(0.,119.),rear-Vector2(0.,69.),f,5.93,hot,a)
        "SHRUG_IT_OFF":
            var p=shoulder+Vector2(-48.,14.)
            l_crescent(p,Vector2(45.,32.)*s*lift,2.91,2.43,-.52,11.4,chill,a)
            for i in 2+k:
                var j=float(i)
                var g=p+Vector2(-25.-48.*go,8.+j*13.-27.*go)
                l_dash(g+Vector2(38.,8.),g-Vector2(23.,2.),4.7,chill,a)
                quartz(g,7.4*s,15.*s,-rot*.44-i,a,white)
            if k==2:l_crescent(rear,Vector2(43.,53.)*lift,rot,3.77,.13,5.,L_RUBY,subtle)
        "TREMBLE":
            # A deliberately irregular, short vibration instead of camera shake.
            for j in 2+k:
                var left=cast+Vector2(16.+j*26.,-17.-11.*j)
                var pts=[]
                for i in 7:
                    var b=(-1. if i%2 else 1.)*(8.+6.*sin(rot*7.+i+j))
                    pts.append(left+Vector2(b*eased,i*12.))
                ward_line(pts,fade(L_NIGHT,.78*a*eased),8.8*s)
                ward_line(pts,fade(hot,a*eased),5.7*s)
                if j%2==0:ward_line(pts,fade(white,a*eased),1.73)
            if lumen_box.size.x>.0 and k>0:
                for d in [-1.,1.]:
                    var v1=lumen_aim+Vector2(d*62.,25.)
                    l_dash(v1-Vector2(16.*d,58.),v1,6.,white,a*sine(u))
                    if k==2:l_dash(v1+Vector2(24.*d,-71.),v1+Vector2(16.*d,-8.),5.,hot,a*sine(u))
        "STOKE":
            # Feeding hand, returning hand.
            var n=clampi(lumen_charge,0,6)
            var top=at+Vector2(8.,-35.)
            for j in n:
                var q=unit((u-.07*j)*1.92)
                var theta=-.85+.36*j
                var g=top+along(theta)*94.*out(q)
                leaf_card(g,(1.13+.14*k)*sine(q),theta,a,ochre if upgraded else white)
            for j in k+1:
                var g=at+Vector2(34.+29.*j,59.)
                flame(g,16.*s,(86.+41.*j)*lift,t,j,hot,subtle)
            if k==2:l_crescent(at,Vector2(97.,27.)*lift,rot*2.,4.61,-.45,6.,L_FIRE,a)
        "BURNING_PACT":
            var p=cast+Vector2(12.,.0)
            for j in (3 if upgraded else 2):
                var q=unit((u-j*.087)*1.55)
                var end=at+Vector2(36.-j*26.,74.)
                var g=arc_path(p,p+Vector2(83.-j*21.,-56.),end,q)
                leaf_card(g,1.23*s*sine(q),q*1.42-j*.44,a,ochre)
            if k>0:
                var r=58.*s*lift
                for j in 5:
                    var d=along(j*TAU/5.+rot*.21)
                    quartz(p+d*r,4.,10.,d.angle()+1.571,a,ochre)
            if k==2:
                for d in [-1.,1.]:l_thorn(p,p+Vector2(78.*d,-46.),p+Vector2(54.*d,41.),f,3.6,L_RUBY,subtle)
        "TRUE_GRIT":
            var p=at+Vector2(24.,23.)
            l_mark(p,Vector2(21.,32.)*lift,.17,chill,subtle)
            for j in k:
                l_rock(p+Vector2(-55.+71.*j,32.*(1.-go)),19.*lift,rot*.58,white,a)
            if k==2:
                l_crescent(floor_p,Vector2(143.,18.)*lift,rot,4.9,-.06,4.3,hot,subtle)
                l_fragments(p,u,12,83.,chill,a,-1.53,2.96,-8.)
        "DOMINATE":
            var n=clampi(lumen_charge+1,1,5)
            var p=cast+Vector2(32.,-8.)
            if lumen_box.size.x>0.:
                var from=lumen_aim+Vector2(-59.,36.)
                var t1=unit((u-.04)*1.73)
                for j in n:
                    var bend=p.lerp(from,.44)+Vector2(-12.,-53.+j*23.)
                    var u1=unit(t1-.091*j)
                    comet(from,bend,p,u1,6.3*s,ochre,a)
                    var tint_j=ochre if j%2==0 else white
                    l_stream(from,bend,p,6.2*s,tint_j,.87*a,u1-.27,u1)
                    l_flash(arc_path(from,bend,p,u1),24.*sine(u1),rot,tint_j,a)
            var pull=out(u*1.72)
            l_fletch(p+Vector2(0.,38.-94.*pull),Vector2.UP,23.*s*pull,ochre,a)
            for j in k:
                var d=Vector2(12.+j*21.,7.)
                l_crescent(p,Vector2(48.+j*13.,23.+j*11.)*lift,-rot,4.84,.24,3.6,hot,a)
                l_razor(p+d,26.*lift,-1.47,white,a)
            if k==2:l_flower(rear,24.*go,-rot,hot,a)
        "TAUNT":
            var g=cast+Vector2(36.,-12.)
            for j in 1+k:
                var progress=unit(1.63*t-.13*j)
                var pos=g+Vector2(48.*out(progress),9.-13.*j)
                var hold=a*sine(progress)
                l_crescent(pos,Vector2(23.,34.)*s,-1.67,3.79,-.2,9.74,ochre if j==0 else hot,hold)
                l_dash(pos-Vector2(52.,-37.),pos+Vector2(12.,32.),5.83,white,hold)
            if k==2 and lumen_box.size.x>.0:
                l_thorn(lumen_aim+Vector2(-62.,33.),lumen_aim+Vector2(0.,98.),lumen_aim+Vector2(67.,6.),go,4.3,hot,subtle)
        "SECOND_WIND":
            var n=clampi(lumen_charge,0,6)
            for j in n:
                var v=unit(1.47*t-.042*j)
                var pos=floor_p+Vector2(51.+v*53.,-18.-v*153.+j*13.)
                l_crescent(pos,Vector2(35.,20.)*s,rot+j,3.66,-.51,6.3,chill,a*sine(v))
            for j in k:
                var pos=floor_p+Vector2(11.+j*37.,-63.)
                l_crescent(pos,Vector2(121.,24.)*s,rot*1.31+j*1.47,4.86,-.18*j,10.7,chill if j==0 else L_MAUVE,a)
        "OFFERING":
            var g=rear+Vector2(0.,38.)
            l_flower(g,(36.+9.*k)*lift,rot*.45,hot,a,6)
            l_stream(floor_p,g-Vector2(27.,-88.),g,5.9*s,hot,.86*a,.34*u,lift)
            for j in 2+k:
                var th=j*TAU/(2.+k)+rot
                var pos=g+along(th)*Vector2(38.,57.)*f
                l_flash(pos,(16.+k*3.)*f,th,ochre,a)
            if k==2:l_thorn(floor_p,g+Vector2(-74.,138.),g-Vector2(0.,48.),f,4.8,hot,subtle)
        "ARMAMENTS":
            var pos=at+Vector2(3.,2.)
            l_cog(pos,60.*s*lift,rot*.46,ochre,a*.84,.21*go)
            l_mark(pos,Vector2(28.,41.)*lift,.0,chill,a)
            for j in 1+k:
                var v=unit((t-.09*j)*1.31)
                var q=pos+Vector2(12.*j,16.+j*14.-77.*out(v))
                l_fletch(q,Vector2.UP,22.*s,ochre,a*sine(v))
            if k==2:l_crescent(pos,Vector2.ONE*81.*lift,-rot,4.01,-.17,8.,hot,a)
        "COLOSSUS":
            for j in 2+k:
                var base=floor_p+Vector2(-92.+j*41.,0.)
                var h=(109.+29.*j)*f
                var pos=base-Vector2(0.,h)
                l_dash(base,pos,7.4,chill,subtle)
                quartz(pos,6.2,14.,.0,a,white)
                if k>0:l_dash(pos-Vector2(14.,0.),pos+Vector2(14.,0.),3.,chill,a)
            if k==2:
                for j in [-1.,1.]:
                    var q=at+Vector2(54.*j,-11.)
                    l_sabre(q,q+Vector2(28.*j,-128.),-31.*j,5.7,hot,subtle,.38*u,lift)

# Power invocations use the earlier sibling of the SpineSprite. Their broad
# strokes can silhouette the character but cannot paint over eyes or hands.
func l_vow(t:float,x:float,u:float,a:float):
    var k=lumen_grade
    var s=lumen_scale
    var o=out(u)
    var f=out(x)
    var lift=out(t*1.68)
    var spin=clock*3.61
    var mid=Vector2(lumen_body.x,-159.)
    var left=mid+Vector2(-119.,-31.)
    var right=mid+Vector2(111.,-27.)
    var base=Vector2(0.,-15.)
    var rear=shoulder+Vector2(-53.,-14.)
    var foot_v=mid+Vector2(71.,75.)
    var hot=lumen_hot
    var gold=l_c(L_BRASS)
    var white=lumen_rim
    var cool=l_c(L_AZURE)
    var shadow=l_c(L_VIOLET)
    var mint=l_c(L_MINT)
    var vis=a*(.91 if k==2 else .74) if lumen_known else a
    match lumen_id:
        "AGGRESSION":
            # A worn attack leaves the discard arc, passes through a forge
            # and returns to the hand with a golden cross.
            var start=base+Vector2(-148.,-13.)
            var bend=left+Vector2(-79.,-112.)
            var end=left+Vector2(24.,-31.)
            var move=unit(t*1.68)
            var g=arc_path(start,bend,end,move)
            l_stream(start,bend,end,9.8*s,gold,a,move-.62,move)
            leaf_card(g,1.76*s,-.53+.85*move,a,gold if move>.58 else hot)
            l_razor(g,23.*s,-1.23,white,a)
            l_flash(g+Vector2(17.,-22.),18.*s*o,0.,L_IVORY,a)
            var p=right+Vector2(5.,-2.)
            l_cog(p,51.*lift*s,spin,gold,a,.28*o)
            for j in 2+k:
                var d=p+Vector2((j-.5)*12.,27.+23.*j-64.*o)
                l_dash(d+Vector2(-21.,19.),d,4.61,hot,a)
                l_dash(d+Vector2(21.,19.),d,4.61,hot,a)
            if k==2:l_sabre(start+Vector2(0.,-38.),p-Vector2(0.,111.),109.,13.,L_RUBY,a,.51*u,lift)
        "JUGGERNAUT":
            # A shield drives a punch of energy out to the right.
            var g=right+Vector2(8.,36.)
            l_mark(g,Vector2(47.,74.)*s*f,-.12,cool,a)
            for j in 2+k:
                var v=unit(1.61*t-.078*j)
                var pos=g+Vector2(26.+129.*out(v),11.-j*13.)
                l_sabre(g+Vector2(0.,13.*j),pos,(j-1.)*17.,6.71*s,gold if j==0 else hot,a)
                l_razor(pos,22.*s,.0,white,a*sine(v))
            for j in 1+k:
                var g2=left+Vector2(21.*j,34.+22.*j)
                l_cog(g2,52.*s*f/(1.+j*.46),spin*(1. if j%2 else -1.),cool,a*.82)
            l_fragments(g,u,14+3*k,136.*s,white,a,-.07,1.62)
        "HELLRAISER":
            # A fan of strike cards transforms into thrown swords.
            var rr=5+k*2
            for j in rr:
                var theta=-2.97+j*2.79/(rr-1.)
                var d=along(theta)
                var e=mid+d*Vector2(148.,138.)*s
                var g=mid+d*Vector2(121.,123.)*s
                var transit=unit((t-.046*j)*1.93)
                var v=out(transit)
                leaf_card(g,1.08*s,theta+PI*.5,a*f,hot,transit*.97)
                l_razor(e+d*v*21.,48.*s*transit,theta,gold if j%2==0 else hot,a)
                l_dash(g-d*24.,e+d*34.,3.2,white,a*transit)
                if k==2:l_flash(e+d*39.,10.55*v,theta,L_FIRE,a)
            l_crescent(mid,Vector2(147.,140.)*s*lift,PI,PI,.0,6.,hot,a)
            if k>0:l_fragments(mid,t,19,204.*s,L_FIRE,a,-1.57,2.87,-6.)
        "CORRUPTION":
            # Cards blacken from their lower edge as two thorn stems close.
            for dir in [-1.,1.]:
                var b=base+Vector2(226.*dir,-41.)
                var q=mid+Vector2(dir*98.,-146.)
                var start=base+Vector2(31.*dir,-37.)
                l_thorn(start,b,q,lift,9.2*s,shadow,a,10)
                l_thorn(start,mid+Vector2(201.*dir,-101.),mid+Vector2(168.*dir,46.),lift,5.7*s,L_CLARET,a,7)
                var at=mid+Vector2(dir*126.,-13.)
                leaf_card(at,1.65*s,dir*.36,a,shadow,unit(t*1.29))
                l_flower(q,20.*s*o,spin*dir,L_RUBY,a,6)
                for j in k:
                    var b2=b+Vector2(dir*38.*(j+1),-65.)
                    l_stream(start,b2,q+Vector2(dir*(29.+j*13.),0.),6.6,hot if j==1 else L_VIOLET,a,.39*u,lift)
                if k==2:l_moon(at,49.*s*lift,spin*dir,white,a)
            glow(base,Vector2(183.,37.)*f,L_VIOLET,a*.47)
        "TANK":
            # The left wing receives impacts, the other cups the ally.
            for d in [-1.,1.]:
                var col=hot if d<0. else cool
                var at=mid+Vector2(d*121.,10.)
                var r=Vector2(42.,71.)*s*f
                l_mark(at,r,.23*d,col,a)
                for j in 2+k:
                    var tip_at=at+Vector2(d*(39.+21.*j),-116.+32.*j)
                    l_stream(at,at+Vector2(56.*d,-19.),tip_at,(9.+j)*s,col,a,.23*u,lift)
                    l_stream(at,at+Vector2(48.*d,-17.),tip_at,2.3,white,a,.23*u,lift)
                var pos=at+Vector2(0.,53.)
                l_crescent(pos,Vector2(68.,21.)*s*lift,spin,4.96,.0,3.6,col,a)
            l_stream(left,right+Vector2(-143.,250.),right,4.7,white,a,.0,lift)
        "VICIOUS":
            var p=left
            for j in 1+k:
                var e=p+Vector2(14.*j,-71.+54.*j)
                var v=unit(t*1.53-.087*j)
                var panel=e+Vector2(-42.*(1.-v),58.*(1.-v))
                l_stream(p+Vector2(-45.,92.),p+Vector2(-88.,14.),panel,5.7,gold,vis*.83,.41*v,v)
                leaf_card(panel,1.42*s*v,-.51+.68*v,vis,hot if j==0 else gold)
                l_flash(panel,11.*s*sine(v),spin,gold,vis)
                l_dash(e-Vector2(27.,-82.),e+Vector2(32.,3.),3.7,gold,vis*sine(v))
            if k==2:l_thorn(left+Vector2(17.,119.),left+Vector2(-83.,2.),left-Vector2(0.,117.),lift,5.7,L_MAUVE,vis)
        "RUPTURE":
            for d in [-1.,1.]:
                var g=mid+Vector2(119.*d,-35.)
                var phase_v=unit(1.37*t-.087*d)
                var throb=1.+.34*pow(maxf(.0,sin(t*11.)),4.)
                quartz(g,12.*f*throb,28.*f*throb,.31*d,vis,hot)
                var pts=[g+Vector2(-54.,0.),g+Vector2(-24.,1.),g+Vector2(-13.,8.),g+Vector2(-5.,-31.*throb),g+Vector2(9.,17.),g+Vector2(15.,0.),g+Vector2(47.,0.)]
                ward_line(pts,fade(white,vis*sine(phase_v)),1.94)
                if k==2:l_crescent(g,Vector2(32.,51.)*s*lift,spin*d,4.62,.39*d,4.8,L_RUBY,vis)
        "INFERNO":
            var p=mid+Vector2(0.,-13.)
            for j in 2+k:
                var theta=(j-(1.+k)*.5)*.77-1.57
                var g=p+along(theta)*Vector2(144.,136.)*s*f
                var u1=unit(t*1.36-.036*j)
                l_crescent(p,Vector2(159.,155.)*s*f,theta-.29,.51,.0,9.3,L_FIRE,vis)
                flame(g,14.5,54.*sine(u1),t,j,hot,vis)
                if k==2:l_razor(g,25.*s*f,theta,white,vis)
            l_fragments(p,t,10+6*k,188.,L_FIRE,vis,-1.57,3.07,-33.)
        "CRIMSON_MANTLE":
            var root=chest+Vector2(-28.,2.)
            for i in 1+k:
                var g=root+Vector2(-188.+i*14.,-51.+67.*i+cos(spin+i)*24.)
                var m=root+Vector2(-89.,-88.+42.*i)
                l_stream(root,m,g,14.-i*2.,L_CLARET,vis,.0,lift)
                l_stream(root,m+Vector2(0.,13.),g,2.61,white,vis,.0,lift)
                if k==2:l_flower(g,15.*lift,spin+i,L_RUBY,vis)
        "INFLAME":
            for sign_i in [-1.,1.]:
                for j in k:
                    var anchor=base+Vector2(sign_i*(103.+j*26.),-18.)
                    var top=anchor+Vector2(54.*sign_i,-201.-j*26.)
                    l_sabre(anchor,top,65.*sign_i,8.61,L_FIRE if j==0 else L_RUBY,vis,.49*u,lift)
                    l_flash(top,13.*o,spin,white,vis)
                if k==2:flame(base+Vector2(sign_i*151.,-13.),21.,117.*lift,t,sign_i,hot,vis)
        "UNMOVABLE":
            for d in [-1.,1.]:
                var g=base+Vector2(157.*d,-65.)
                for j in k+1:
                    var p=g+Vector2(d*j*21.,-37.*j)
                    quartz(p,17.*lift,56.*lift,.12*d,vis,hot if j==2 else cool)
                    l_dash(p+Vector2(d*12.,32.),p-Vector2(d*4.,57.),5.*s,white,vis)
                    l_dash(p-Vector2(19.,21.),p+Vector2(19.,-8.),4.,white,vis)
                if k==2:l_mark(g+Vector2(0.,-113.),Vector2(33.,58.)*f,-.12*d,hot,vis)
        "FEEL_NO_PAIN":
            var g=left+Vector2(-31.,32.)
            l_crescent(g,Vector2(47.,57.)*lift,spin,4.8,.0,9.*s,cool,vis)
            for j in 3+k:
                var th=spin*.61+j*TAU/(3.+k)
                var p=g+along(th)*Vector2(54.,68.)*lift
                quartz(p,10.3*s,24.*f,th+.44,vis,white if j==0 else cool)
                l_dash(g,p,5.4,white,vis)
            if k==2:l_mark(g,Vector2(23.,37.)*lift,.0,hot,vis)
        "CRUELTY":
            var g=right+Vector2(23.,-12.)
            for sign_i in [-1.,1.]:
                l_thorn(g+Vector2(-71.*sign_i,106.),g+Vector2(76.*sign_i,-8.),g+Vector2(32.*sign_i,-76.),lift,6.35,hot,vis)
                l_razor(g+Vector2(sign_i*(54.-18.*o),-52.+96.*o),34.*s*f,1.57+.52*sign_i,white,vis)
            if k==2:l_claw(left,56.*f,-.71,o,white,vis)
        "PYRE":
            for j in 2+k:
                var th=PI+.34+j*(PI-.68)/(1.+k)
                var g=mid+along(th)*Vector2(151.,179.)*lift
                l_crescent(g,Vector2(23.,21.)*f,.08,2.89,.0,4.,gold,vis)
                flame(g,12.,48.*f,t,j,L_FIRE,vis)
                if k==2:l_flash(g-Vector2(0.,24.),11.,spin,white,vis)
        "DARK_EMBRACE":
            for d in [-1.,1.]:
                var g=mid+Vector2(d*162.,-3.)
                for i in 1+k:
                    var v=unit(t*1.41-.11*i)
                    var p=arc_path(base,g+Vector2(d*141.,-14.),g-Vector2(d*47.,121.),v)
                    leaf_card(p,1.1*s*sine(v),d*(.82-1.33*v),vis,shadow)
                    if k==2:l_flash(p+Vector2(7.,-21.),12.*sine(v),spin,hot,vis)
        "STAMPEDE":
            for j in 2+k:
                var g=base+Vector2(121.*o-183.+j*62.,-33.-j*3.)
                l_dash(g+Vector2(-83.,-3.),g+Vector2(21.,-18.),4.1,gold,vis)
                l_crescent(g,Vector2(21.,27.)*lift,-1.08,5.07,-.65,9.4,white,vis)
                if j==0 or j==2:
                    var at1=g+Vector2(-61.,-108.)
                    l_sabre(at1-Vector2(81.,12.),at1+Vector2(53.,-22.),11.,7.31*s,gold,vis,.51*u,lift)
                if k==2:l_razor(g+Vector2(39.,-33.),39.*lift,-.47,hot,vis)
        "DEMON_FORM":
            # Horned eclipse framing the existing transformation, never the face.
            for d in [-1.,1.]:
                var top=mid+Vector2(d*102.,-184.)
                var start=mid+Vector2(d*98.,67.)
                var bend=mid+Vector2(d*244.,-72.)
                l_stream(start,bend,top,17.*s,L_NIGHT,vis,.14*u,lift)
                l_stream(start,bend+Vector2(12.*d,0.),top,5.87,L_RUBY,vis,.14*u,lift)
                for j in k+1:
                    var e=mid+Vector2((154.+j*17.)*d,-102.+57.*j)
                    quartz(e,7.2*f,19.*f,-.29*d,vis,white)
                if k==2:l_thorn(start,bend+Vector2(44.*d,0.),top,lift,6.7,shadow,vis,9)
        "STONE_ARMOR":
            for d in [-1.,1.]:
                for j in 1+k:
                    var a1=base+Vector2((145.+33.*j)*d,-22.-(26.+59.*j)*f)
                    l_rock(a1,(22.+8.*j)*lift,spin*.67+j,gold,vis)
                    if j>=1:l_crescent(a1,Vector2.ONE*(39.+j*6.)*lift,spin+j,3.02,.58,5.4,white,vis)
                    if k==2:quartz(a1,5.74,16.*f,.32*d,vis,hot)
        "BARRICADE":
            for d in [-1.,1.]:
                var p=base+Vector2(153.*d,-36.)
                var e=p-Vector2(0.,138.*f)
                l_dash(p,e,9.3,cool,vis)
                var r=Vector2(28.,44.)*lift
                l_mark(e,r,.0,white,vis)
                if k==2:
                    l_stream(e,e+Vector2(d*43.,-24.),e+Vector2(62.*d,86.),11.7,L_CLARET,vis)
                    l_flash(e-Vector2(0.,46.),19.*f,spin,hot,vis)
        "JUGGLING":
            var p=left+Vector2(-32.,11.)
            for track in k:
                var anchor=p+Vector2(0.,37.+18.*track)
                l_stream(anchor-Vector2(77.,0.),anchor-Vector2(0.,201.-track*27.),anchor+Vector2(77.,0.),4.7,hot if track else gold,vis,.38*u,lift)
            for j in 3:
                var v=fposmod(t+j/3.,1.)
                var g=p+Vector2((v-.5)*136.,37.-111.*sine(v))
                var col=[mint,gold,hot][j]
                var flight=sine(v)
                var delta=Vector2((v-.5)*21.,-19.)
                if j==2:
                    leaf_card(g+delta,(1.26+.24*k)*flight,spin*.51-.27,vis,white)
                leaf_card(g,(1.21+.22*k)*flight,spin*.51,vis,col)
                l_flash(g,17.*flight,spin,col,vis)
                l_crescent(g,Vector2.ONE*34.*flight,spin,5.41,.25,5.2,col,vis)
                if k==2:l_stream(g+Vector2(-21.,33.),g+Vector2(-19.,-3.),g,4.2,col,vis*flight)

# Persistent power details. One canvas in the character's rear plane.
# Each occupies a different piece of negative space around the silhouette.
var kept_mask:int=0
var kept_strong:int=0
var kept_wall:bool=false
var kept_light:float=.0
var kept_return:float=-1.
var kept_faint:float=-1.
var kept_last:float=0.
var kept_count:int=0
var kept_cues:Dictionary={}
var kept_have_pose:bool=false
func keep_sync(mask:int,stack:int,form:String,wall:bool,level:int):
    if kept_mask==mask and kept_strong==stack and kept_wall==wall and skin==form and reprise_grade==level:return
    kept_strong=stack
    kept_wall=wall
    reprise_grade=level
    lumen_reduced=level<=1
    skin=form
    lumen_grade=2 if skin=="witch" else 1 if skin=="strength" else 0
    lumen_rim=[L_IVORY,L_BRASS,Color("#ff94da")][lumen_grade]
    lumen_hot=[L_RUBY,Color("#ff702c"),Color("#fb205d")][lumen_grade]
    kept_count=0
    for i in 8:
        var b:int=1<<i
        if mask&b:
            kept_count+=1
            if not (kept_mask&b):kept_cues[b]=clock
    kept_mask=mask
    keep_quiet(.44)

func keep_after_recall(seconds:float):
    kept_return=clock+seconds
    kept_light=0.

func keep_quiet(seconds:float):
    kept_faint=maxf(kept_faint,clock+seconds)

func keep_pose():
    if not is_instance_valid(hero) or not hero.is_inside_tree():return
    var sk:Object=hero.call("get_skeleton")
    if not sk:return
    if pose_skeleton!=sk:
        pose_skeleton=sk
        pose_handles.clear()
    var dt=clampf(clock-kept_last,0.,.0667)
    kept_last=clock
    var target_light=.0 if clock<kept_return else .29 if clock<kept_faint else 1.
    kept_light=lerpf(kept_light,target_light,1.-exp(-dt*(21. if target_light<kept_light else 5.4)))
    var ease=1.-exp(-dt*11.) if kept_have_pose else 1.
    chest=chest.lerp(point("a3_sternum"),ease)
    shoulder=shoulder.lerp(point("a3_shoulderR"),ease)
    ground=ground.lerp(point("a3_root"),ease)
    body=body.lerp(point("a3_hips"),ease)
    kept_have_pose=true

func keep_alpha(bit:int)->float:
    var u=smoothstep(.13,.64,clock-float(kept_cues.get(bit,0.)))
    var crowd=1./(1.+maxi(0,kept_count-2)*.098)
    var weight=.80 if kept_wall and bit in [2,8,32] else 1.
    var grade=.78 if lumen_reduced else 1.
    return u*kept_light*crowd*grade*weight*(.91+.047*lumen_grade)*(1.08 if kept_strong&bit else 1.)

func keep_draw():
    if not kept_have_pose or kept_mask==0 or kept_light<.008:return
    var s=clock
    var air=sin(2.25*s)
    var hz=cos(1.8*s)
    var base=ground+Vector2(0.,-7.)
    var c=chest
    var lit=lumen_grade>0
    var night=lumen_grade==2
    var gilt=L_BRASS if not night else Color("#ffc1ec")
    var filigree=.61 if kept_count>=5 or lumen_reduced else .92
    var a:float
    # Mantle. A double-fold split sash, anchored at the rear shoulder.
    if kept_mask&1:
        a=keep_alpha(1)
        var anchor=shoulder+Vector2(1.,-13.)
        var e1=anchor
        var e2=anchor
        var e3=anchor
        var e4=anchor
        var deep=Color("#530c29")
        var top=Color("#bb2246")
        for step in 19:
            var t=float(step)/18.
            var f=sin(t*6.1-s*2.3)*t
            var q=anchor+Vector2(-t*123.+f*11.,-17.*sin(t*3.9)+t*43.+11.*f)
            var span=t*(42.+5.*air)+10.*sine(t)
            var e=q+Vector2(12.*t,span*.38)
            var g=q+Vector2(7.*t,span*.66+7.*f)
            var r=q+Vector2(18.*t,span+8.*f)
            var h=.5+.5*sin(t*9.7-s*2.34)
            if step>0:
                strip(e1,e2,e,q,fade(top,.94*a),fade(deep,a),fade(deep,a),fade(top.lerp(L_RUBY,.55*h),a))
                strip(e2,e3,g,e,fade(deep,.95*a),fade(L_CLARET,a),fade(top,a),fade(deep,a))
                strip(e3,e4,r,g,fade(L_CLARET,.87*a),fade(deep,a),fade(deep,a),fade(top,.87*a))
                draw_line(e1,q,fade(Color("#ffbd97"),a*.92),1.55,true)
                draw_line(e4,r,fade(L_RUBY,a*.83),1.41,true)
                draw_line(e3,g,fade(L_RUBY,a*.66),1.3,true)
                if lit:
                    # An embroidered border follows the folds, not a free
                    # particle emitter. The brocade divides into two tails.
                    draw_line(e4.lerp(e3,.42),r.lerp(g,.42),fade(gilt,a*.72),2.15,true)
                    if step in [12,15,18]:
                        diamond(q.lerp(e,.52),4.8,2.3,-.31+.42*f,fade(gilt,a))
                    if night and step>5:
                        var offset=Vector2(1.,9.+14.*t+5.*f)
                        draw_line(e4+offset,r+offset,fade(L_RUBY,a*.94),4.*t,true)
                        if step%4==1:diamond(r+offset,8.2,3.4,.96+.36*f,fade(gilt,a))
            e1=q
            e2=e
            e3=g
            e4=r
        ward_line([e1,e2,e3,e4],fade(L_BRASS,a*.81),1.16)
        diamond(e1,6.,3.,.83,fade(L_BRASS,a))
    # Inferno. Low coal and falling sparks. Clear of the health bar.
    if kept_mask&2:
        a=keep_alpha(2)
        for d in [-1.,1.]:
            var at=base+Vector2((154. if kept_wall else 98.)*d,-6.)
            glow(at+Vector2(0.,-17.),Vector2(39.,47.),L_FIRE,a*.71)
            if lit:
                var curl=at+Vector2(d*18.,-13.)
                var mid=at+Vector2(d*36.,-42.-7.*air)
                var end=at+Vector2(d*3.,-62.+7.*hz)
                l_stream(curl,mid,end,5.1 if night else 3.2,gilt,a*filigree)
                if night:
                    flame(at+Vector2(d*16.,-3.),9.,61.+9.*hz,s*.79,d,L_RUBY,a)
                    l_flash(end,10.+3.*air,-.14,L_RUBY,a)
            for j in 3:
                var at2=at+Vector2((j-1)*13.,2.)
                var wave=sin(s*4.+j+d)
                flame(at2,8.+j*.71,(22.+12.*j+10.*wave),s*.86,j,L_FIRE,a*.95)
                l_dash(at2,at2+Vector2(wave*5.,-26.-10.*wave),2.9,L_BRASS,a*.78)
        l_crescent(base,Vector2(119.,12.),PI,.98*PI,.0,4.5,L_FIRE,a*.82)
        for i in (6 if lumen_reduced else 10):
            var u=fposmod(s*.56+.618*i,1.)
            var p=base+Vector2(-105.+22.*i+9.*sin(i+u*5.),-5.-u*(25.+34.*l_n(i)))
            var k=a*sine(u)
            glow(p,Vector2(11.,22.),L_FIRE,k*.76)
            diamond(p,7.*sine(u),1.66,1.66+.15*air,fade(L_BRASS,k))
        glow(base+Vector2(0.,-6.),Vector2(133.,26.),L_FIRE,a*(.43+.06*hz))
    # Cards enter and leave the dark wing on the left, behind the hair.
    if kept_mask&4:
        a=keep_alpha(4)
        var f=body+Vector2(-154. if kept_mask&1 else -134.,13. if kept_mask&1 else -9.)
        for i in 3:
            var angle=TAU*i/3.+s*1.24
            var p=f+along(angle)*Vector2(36.,46. if kept_mask&1 else 57.)
            var k=a*(.7-.27*cos(angle))
            glow(p,Vector2.ONE*32.,L_VIOLET,.39*k)
            leaf_card(p,.60+.14*sin(angle),.51*cos(angle),k,L_MAUVE)
        l_crescent(f,Vector2(39.,63.),.97+s*1.24,2.49,.21,2.3,L_VIOLET,a*.64)
        if lit:
            l_crescent(f,Vector2(48.,63.),1.91,2.37,.21,2.7,gilt,a*filigree)
            if night:
                for j in 3:
                    var feather=f+Vector2(-28.-6.*j,37.-16.*j)
                    l_stream(feather,feather+Vector2(-29.,1.),feather+Vector2(-34.+3.*j,-25.+9.*air),5.4,L_MAUVE,a*filigree)
    # Feel No Pain. Faceted ward outside the hem on the sword side.
    if kept_mask&8:
        a=keep_alpha(8)
        for i in 3:
            var p=base+Vector2(80.+i*14.+4.*cos(s*1.6+i),-53.-i*18.+5.*sin(s*2.+i))
            glow(p,Vector2(13.,32.),L_AZURE,.38*a)
            quartz(p,5.+i,13.+3.*i,-.48+i*.13,a,L_AZURE)
            if lit:
                var g=p+Vector2(13.,5.)
                l_dash(g-Vector2(3.,13.),g+Vector2(4.,9.),2.4,gilt,a)
                if night:
                    l_stream(g,g+Vector2(17.,-2.),g+Vector2(15.,-23.-3.*air),4.8,L_RUBY,a*filigree)
    # Pyre. A tiny suspended oil lamp above the right shoulder.
    if kept_mask&16:
        a=keep_alpha(16)
        var p=c+Vector2(111.+4.*air,-38.+6.*hz)
        var f=1.+.065*sin(s*5.1)
        glow(p,Vector2(37.,46.)*f,L_FIRE,.71*a)
        l_crescent(p,Vector2(16.,19.),.14,2.86,0.,4.9,L_BRASS,a)
        diamond(p,13.*f,5.8,1.48+.093*air,fade(L_FIRE,a))
        l_flash(p,9.+1.5*air,.2,L_IVORY,a)
        if lit:
            for d in [-1.,1.]:
                var v=p+Vector2(d*18.,-14.)
                l_dash(v,p+Vector2(d*12.,13.),2.5,gilt,a)
                if night:l_stream(v+Vector2(0.,11.),v+Vector2(11.*d,-2.),v+Vector2(18.*d,-18.+6.*hz),4.7,L_RUBY,a)
            l_dash(p-Vector2(18.,14.),p+Vector2(18.,-14.),2.9,gilt,a)
        for j in 1+lumen_grade:
            diamond(p+Vector2(sin(s*2.4+j)*6.,-18.-j*6.+3.*air),3.5,1.5,.73,fade(L_BRASS,a*.87))
    # Corruption. Black thorn boughs rise from the floor, outside the skirt.
    if kept_mask&32:
        a=keep_alpha(32)
        for d in [-1.,1.]:
            var q=base+Vector2(d*(148.+6.*air),-89.+hz*7.)
            var root=base+Vector2(d*46.,-3.)
            var b=base+Vector2(d*155.,-1.)
            l_stream(root,b,q,6.,L_NIGHT,a)
            l_stream(root,b+Vector2(d*3.,3.),q,1.6,L_MAUVE,a*.91)
            for i in 4:
                var v=arc_path(root,b,q,.24+.18*i)
                diamond(v,10.+i*1.3,2.8,(-.44+.32*i)*d,fade(L_PLUM,a))
                l_dash(v,v+Vector2(12.*d,-13.),2.3,L_MAUVE,.82*a)
                if lit:
                    diamond(v+Vector2(d*12.,-13.),5.6,3.1,.71,gilt*Color(1.,1.,1.,a))
            if night:
                l_thorn(root,b+Vector2(22.*d,-9.),q+Vector2(d*25.,-8.),1.,4.2,L_RUBY,a*filigree,5)
    # Juggling. Three glass beads in a rising cascade, away from the head.
    if kept_mask&64:
        a=keep_alpha(64)
        var p=c+Vector2(122.,51.)
        l_crescent(p,Vector2(37.,22.),2.97,3.46,-.28,2.1,L_MINT,a*.56)
        for i in 3:
            var u=fposmod(.53*s+i/3.,1.)
            var v=p+Vector2((u-.5)*79.,9.-29.*sine(u))
            var stone=L_MINT
            if lit:
                stone=[L_MINT,L_BRASS,(L_RUBY if night else L_IVORY)][i]
                var h=6.+2.*sin(s*3.+i)
                l_dash(v+Vector2(-h*1.53,4.*cos(u*PI)),v,2.35,stone,a*.67)
                if night:diamond(v+Vector2(0.,11.+2.*air),6.7,2.7,1.44,fade(stone,a*filigree))
            glow(v,Vector2.ONE*17.,stone,.48*a)
            draw_circle(v,5.7,fade(stone,a*.83))
            draw_arc(v,5.4,.0,5.76,14,fade(L_IVORY,a),1.,true)
            l_flash(v-Vector2(1.,1.),4.,.65,L_IVORY,a)
    # Rupture. A heartbeat inside a hanging red garnet, at the upper left.
    if kept_mask&128:
        a=keep_alpha(128)
        var p=c+Vector2(-105.+4.*hz,-56.+6.*air)
        var k=pow(maxf(0.,sin(s*3.7)),8.)
        glow(p,Vector2.ONE*(24.+16.*k),L_RUBY,a*.72)
        quartz(p,7.+3.*k,15.+4.*k,.05,a,L_RUBY)
        l_crescent(p,Vector2.ONE*(14.+6.*k),-.8,4.73,s*.57,2.,L_RUBY,a*.83)
        diamond(p+Vector2(0.,17.+6.*k),4.,1.75,1.571,fade(L_IVORY,a))
        if lit:
            for d in [-1.,1.]:
                var b=p+Vector2(8.*d,2.)
                var e=p+Vector2(d*(28.+7.*k),-7.)
                l_stream(b,p+Vector2(22.*d,9.),e,3.,gilt,a*filigree)
                if night:
                    l_stream(b+Vector2(0.,5.),p+Vector2(33.*d,26.),e+Vector2(5.*d,-8.),4.82,L_RUBY,a)
                    l_flash(e,5.+8.*k,.61,L_IVORY,a*filigree)

const ASH_BILLOWS=[] # Generated by Hiro.Build

