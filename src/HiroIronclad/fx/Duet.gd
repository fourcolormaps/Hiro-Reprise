extends Node2D
# Units are world pixels in the game's stage, relative to the host.
const WHITE=Color("#fff6dc")
const BLUSH=Color("#fff0f6")
const ROSE=Color("#ff81ac")
const PINK=Color("#ffbad7")
const ICE=Color("#9ae9ff")
const IRIS=Color("#9698ef")
const GOLD=Color("#ffcb72")
const WINE=Color("#90113d")
const VERMILION=Color("#ff3544")
const JADE=Color("#80ffcf")
const VIOLET=Color("#685eae")
const INK=Color("#311535")
const NIGHT=Color("#1b264c")
static var radiance:GradientTexture2D
static var circle_basis:PackedVector2Array=PackedVector2Array()
var actor:Node2D
var guest:Node2D
var scene:String=""
var elapsed:float=0.
var length:float=0.
var tempo:float=1.
var juice:float=1.
var special:bool=false
var tea:bool=false
var note:String=""
var noted:float=-10.
var double_flower:bool=true
var awake:bool=false
var form:int=0
var side:float=1.
var anchor1:Object
var anchor2:Object
var anchor3:Object

func _ready():
    if not radiance:
        var grad=Gradient.new()
        grad.offsets=PackedFloat32Array([0.,.085,.25,.52,.8,1.])
        grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.9),Color(1,1,1,.49),Color(1,1,1,.18),Color(1,1,1,.028),Color(1,1,1,0)])
        radiance=GradientTexture2D.new()
        radiance.gradient=grad
        radiance.width=128
        radiance.height=128
        radiance.fill=GradientTexture2D.FILL_RADIAL
        radiance.fill_from=Vector2(.5,.5)
        radiance.fill_to=Vector2(1.,.5)
func sat(x:float)->float:return clampf(x,0.,1.)
func s01(x:float)->float:
    var v=sat(x)
    return v*v*(3.-2.*v)
func out(x:float)->float:return 1.-pow(1.-sat(x),3.)
func dir(a:float)->Vector2:return Vector2(cos(a),sin(a))
func fade(c:Color,a:float)->Color:return Color(c,clampf(c.a*a,0.,1.))
func noise1(i:float)->float:return fposmod(sin(13.7*i+1.9)*125.39,1.)
func pulse(x:float)->float:return sin(PI*sat(x))
func blend(a:Vector2,b:Vector2,c:Vector2,t:float)->Vector2:return a.lerp(b,t).lerp(b.lerp(c,t),t)
func bloom(p:Vector2,r:float,color:Color,alpha:float,squash:float=1.):
    if r<=0 or alpha<.001:return
    var s=Vector2(r,r*squash)
    draw_texture_rect(radiance,Rect2(p-s,s*2.),false,fade(color,alpha))
func cut(p:Vector2,a:float,r:float,w:float,c:Color):
    if r<.28 or w<.05 or c.a<.002:return
    var v=dir(a)
    var u=v.orthogonal()
    draw_colored_polygon(PackedVector2Array([p+v*r,p+u*w,p-v*r,p-u*w]),c)
func wink(p:Vector2,r:float,a:float,c:Color,opacity:float):
    if opacity<.015 or r<.1:return
    bloom(p,r*1.75,c,.55*opacity)
    cut(p,a,r,.111*r,fade(c,opacity))
    cut(p,a+PI*.5,.68*r,.12*r,fade(WHITE,opacity))
    draw_circle(p,r*.112,fade(WHITE,opacity),true,-1,true)
func flake(p:Vector2,r:float,a:float,c:Color,alpha:float,fold:float=1.):
    if r<.12 or alpha<.015:return
    var v=dir(a)*r
    var u=v.orthogonal()*.51*fold
    var z=p-v*.72
    # The indentation stays in the outer tip of each sakura petal.
    draw_colored_polygon(PackedVector2Array([z,p-u*.74,p+v*.61-u*.84,p+v-u*.44,p+v*.73,p+v+u*.41,p+v*.62+u*.94,p+u*.89]),fade(c,alpha))
    if r>3.:
        draw_line(z,p+v*.71,fade(ROSE,alpha*.7),maxf(.7,r*.093),true)
func blossom(p:Vector2,r:float,a:float,alpha:float,crimson:bool=false):
    if alpha<.01 or r<=.1:return
    bloom(p,r*2.,VERMILION if crimson else ROSE,.38*alpha)
    for i in range(5):
        var theta=a+TAU*i/5.
        var radial=dir(theta)*r
        if crimson:
            cut(p+radial*.43,theta,.64*r,.322*r,fade(VERMILION if i%2==0 else WINE.lightened(.16),alpha))
            cut(p+radial*.37,theta,.39*r,.078*r,fade(WINE,.69*alpha))
        else:
            flake(p+radial*.406,r*.67,theta,BLUSH if i%2==0 else PINK,alpha,1.16)
        draw_line(p,p+radial*.38,fade(GOLD if crimson else ROSE,.94*alpha),maxf(.66,r*.055),true)
        if r>7.:draw_circle(p+radial*.38,.064*r,fade(WHITE,alpha),true,-1,true)
    draw_circle(p,r*.19,fade(WINE if crimson else ROSE,alpha),true,-1,true)
    draw_circle(p,.083*r,fade(GOLD if crimson else WHITE,alpha))
func thread(a:Vector2,b:Vector2,c:Vector2,from:float,to:float,w:float,tint:Color,opacity:float):
    if opacity<=.005 or to-from<.001:return
    var q=blend(a,b,c,from)
    for i in range(1,16):
        var u=i/15.
        var v=blend(a,b,c,lerpf(from,to,u))
        draw_line(q,v,fade(tint,opacity*u),maxf(.55,w*u),true)
        q=v
func bone(n:Node2D,key:String)->Object:
    if not is_instance_valid(n):return null
    var sk:Object=n.call("get_skeleton")
    return sk.call("find_bone",key) if sk else null
func coord(b:Object,fallback:Vector2)->Vector2:
    if not is_instance_valid(b):return fallback
    var tr:Transform2D=b.call("get_global_transform")
    return to_local(tr.origin)
func stage_pair(h:Node2D,e:Node2D,rest:bool):
    scene="camp" if rest else "shop"
    actor=h
    guest=e
    tea=rest
    anchor1=bone(h,"lap" if rest else "palm")
    anchor2=bone(e,"steam" if rest else "blossom")
    awake=true
func ground(h:Node2D,e:Node2D,rest:bool):
    scene="shadows"
    tea=rest
    actor=h
    guest=e
    awake=true
    queue_redraw()
    set_process(false)
func moment(which:String):
    note=which
    # Native smoke and the fade to night cover the first two seconds of sleep.
    # Animate the return of colour as the player wakes up.
    noted=elapsed+(2.49 if which=="rest" else 0.)
func _process(dt:float):
    if not awake:return
    if (scene.begins_with("ui_") or scene=="menu" or scene=="salon") and not is_visible_in_tree():return
    if scene in ["menu","salon"]:fit_painting()
    if not is_instance_valid(actor) or actor.is_queued_for_deletion():
        queue_free()
        return
    if scene in ["shop","camp"] and not is_instance_valid(guest):
        queue_free()
        return
    elapsed+=dt*tempo
    if scene.begins_with("rp_"):
        tick_reprise(dt)
    if length>0. and elapsed>length:
        queue_free()
        return
    queue_redraw()
func _draw():
    if not awake or not is_instance_valid(actor):return
    if scene=="hearth":
        kindling()
        return
    if scene=="cabinet":
        footlights()
        return
    if scene=="home":
        home()
        return
    if scene in ["rain","promise","salon","menu"]:
        panorama()
        return
    if scene.begins_with("rp_"):
        reprise()
        return
    if scene.begins_with("ui_"):
        interface_art()
        return
    if scene=="shadows":
        if not is_instance_valid(guest):return
        if tea and not actor.visible:
            var point=to_local(guest.global_position)
            bloom(point,169,Color("#0d070e"),.82,.14)
            bloom(point,114,Color.BLACK,.7,.113)
            return
        for s in [actor,guest]:
            var base=to_local(s.global_position)
            bloom(base+Vector2(0,-3),132 if tea else 152,Color("#0d070e"),.82,.18)
            bloom(base,85 if tea else 69,Color.BLACK,.69,.105)
        return
    if scene=="shop":
        shop()
    elif scene=="camp":
        camp()
    else:
        battle()
func shop():
    var palm=coord(anchor1,Vector2(-10,-367))
    var pin=coord(anchor2,Vector2(4,-412))
    var mid=(palm+pin)*.5+Vector2(-47,-16)
    var delivery=(elapsed-noted-.34)/1.63 if note=="gift" else -1.
    var t=fposmod(elapsed+5.78,8.)
    var k=sat(delivery/.56 if delivery>=0 and delivery<1. else (t-1.3)/1.36)
    var a=sat(1.65*pulse(k))
    var bright=.61+.39*sin(elapsed*3.1)
    bloom(pin,36.,PINK,.24+.24*bright)
    wink(pin,7.+3.*bright,elapsed*1.3,WHITE,.55+.38*bright)
    var u=s01(k)
    if a>0.:
        thread(pin,mid,palm,maxf(0,u-.63),u,2.4,PINK,a)
        thread(pin+Vector2(1,-1),mid-Vector2(3,8),palm,maxf(0,u-.5),u,1.,GOLD,a*.81)
        blossom(blend(pin,mid,palm,u),9.6,elapsed*1.74,a)
    var linger=(s01((t-2.51)*4.)-s01((t-5.)*1.4))
    var z=Vector2(0,-8.+2.2*sin(elapsed*2.4))
    if delivery>0. and delivery<1.:
        linger=maxf(linger,pulse((delivery-.49)*2.))
    if linger>.001:
        bloom(palm+z,42.,GOLD,.44*linger)
        blossom(palm+z,11.8,elapsed*.46,linger)
        for i in range(5):
            var q=fposmod(elapsed*.7+i*.202,1.)
            wink(palm+Vector2(24.*cos(i*8.2+q),-10.-45.*q),5.*pulse(q),q,WHITE,linger*pulse(q))
    if delivery>=0. and delivery<1.:
        for i in range(10):
            var x=sat((delivery-.4-i*.014)*2.4)
            var v=dir(i*2.4)*Vector2(68.,51.)
            flake(palm+v*out(x)+Vector2(0,66.*x*x),5.,i*2.73+x*6.,PINK if i%2 else VERMILION,pulse(x))
var camp_act:int=1
var fireside:String=""
var warmth:int=2
func story(n:int,s:String,tier:int):
    camp_act=n
    fireside=s
    warmth=tier
    if camp_act==3:
        var stem="together_"+s+"_"
        anchor1=bone(guest,stem+"hiro")
        anchor2=bone(guest,stem+"ema")
        anchor3=bone(guest,stem+"touch")
    else:
        anchor3=bone(actor,"campfire_head")
func camp():
    var lap=coord(anchor1,Vector2(36,-20))
    var cup=coord(anchor2,Vector2(603,-41))
    if camp_act==3:
        shared_fire(lap,cup)
    elif fireside!="":
        first_visit(lap,cup)
    else:
        before_camp(lap,cup)
    response(lap,cup)
func shared_fire(lap:Vector2,other:Vector2):
    var join=coord(anchor3,(lap+other)*.5)
    var t=fposmod(elapsed,8.)/8.
    if fireside=="tea":
        var steam=join+Vector2(0,-26)
        for i in 2:
            var prev=steam
            for j in range(1,16):
                var a=j/15.
                var v=steam+Vector2(3.6*sin(a*7.3-2.4*elapsed+i*2.2),-a*(19.+5.*i))
                draw_line(prev,v,fade(BLUSH,(1.-a)*.42),1.23,true)
                prev=v
        bloom(join,19.,GOLD,.31+.14*cos(elapsed*1.2))
        if t>.32 and t<.48:wink(join+Vector2(5,-9),6.,.12,GOLD,pulse((t-.32)/.16))
    elif fireside=="petal":
        bloom(join,27.,PINK,.27+.1*cos(elapsed))
        var spread=sat((t-.24)/.59)
        if spread>0. and spread<1.:
            wink(join,9.,-1.2+spread,BLUSH,pulse(spread*2.))
            for i in range(warmth+1):
                var u=sat(spread*1.5-i*.12)
                var p=join+Vector2(u*(42.+7.*i)+11.*sin(9.*u+i)*u,124.*u*u-18.*u)
                flake(p,3.5,2.6*u+i,PINK if i%2 else BLUSH,pulse(u))
    elif warmth>0:
        for i in 2:
            var u=fposmod(t*2.+i*.5,1.)
            var p=join+Vector2(-19.+7.*sin(6.*u),-33.-25.*u)
            draw_circle(p,1.+pulse(u),fade(BLUSH,.54*pulse(u)),true,-1,true)
    # fine embers just below the seat, keeping both faces clear
    for i in range(3+warmth*2):
        var q=fposmod(t*2.+noise1(i),1.)
        var p=other+Vector2(74-165*noise1(i+.7)+11*cos(q*7.),119-139.*q)
        draw_circle(p,.66+noise1(i+.2),fade(GOLD,pulse(q)*.81),true,-1,true)
func first_visit(lap:Vector2,cup:Vector2):
    # A small gift can cross the fire, while the two people stay on their seats.
    var t=fposmod(elapsed,8.)
    var target=lap if fireside=="tea" else offset(anchor3,-38,-178,lap+Vector2(-31,-87))
    if fireside=="doze":
        for i in range(4+warmth*2):
            var q=fposmod(elapsed*.21+noise1(i),1.)
            var p=lap.lerp(cup,noise1(i+.4)) + Vector2(16.*sin(i+q*6.),61.-158*q)
            bloom(p,5.,GOLD,.23*pulse(q))
            draw_circle(p,1.2,fade(GOLD,.82*pulse(q)))
        return
    var q=sat((t-.68)/3.24)
    var alpha=s01((t-.58)/.43)*(1.-s01((t-5.73)/1.07))
    var middle=(target+cup)*.5+Vector2(-10,-127)
    var here=blend(cup,middle,target,s01(q))
    if alpha>0.:
        for i in range(1,3+warmth*2):
            var u=s01(sat(q-i*.015))
            var tail=blend(cup,middle,target,u)
            draw_circle(tail,1.26,fade(PINK,alpha*pulse(q)*(.96-i*.09)),true,-1,true)
        if fireside=="petal":
            bloom(here,26.,PINK,alpha*.39)
            blossom(here,8.1,.48+q*5.3,alpha)
        else:
            var hot=here+Vector2(0,-8)
            bloom(hot,22.,GOLD,alpha*.43)
            draw_arc(hot+Vector2(7,1),4.6,-1.77,1.81,18,fade(GOLD,alpha),1.6,true)
            draw_rect(Rect2(hot+Vector2(-8,-4),Vector2(16,10)),fade(WINE,alpha))
            draw_rect(Rect2(hot+Vector2(-8,-4),Vector2(16,10)),fade(GOLD,alpha),false,1.4,true)
            draw_line(hot+Vector2(-5,0),hot+Vector2(4,0),fade(PINK,alpha),1.4,true)
            for i in 2:
                for j in 13:
                    var p=hot+Vector2(2.*sin(elapsed*3.+i*2.8+j*.41),-6.-j*1.4)
                    draw_circle(p,1.1,fade(WHITE,alpha*(.53-.04*j)))
func before_camp(lap:Vector2,cup:Vector2):
    var mid=(cup+lap)*.5+Vector2(-4,-165)
    for i in range(2):
        var prev=cup
        for j in range(1,15):
            var u=j/14.
            var s=cup+Vector2(sin(7.*u-elapsed*2.4+2.7*i)*(3.+u*7.)+u*5.,-u*(31.+9.*i))
            draw_line(prev,s,fade(BLUSH,.49*pow(1.-u,1.2)),1.1+.5*u,true)
            prev=s
    var t=fposmod(elapsed+2.48,9.)
    var q=sat((t-1.15)/3.45)
    var from_left=int(floor((elapsed+2.48)/9.))%2==1
    var p=lap if from_left else cup
    var r=cup if from_left else lap
    var u=s01(q)
    var v=blend(p,mid,r,u)+Vector2(0.,9.*sin(q*PI*5.))
    var a=sat(pulse(q)*3.)
    if a>0.:
        bloom(v,31.,GOLD if from_left else PINK,.37*a)
        blossom(v,7.7,elapsed*1.12,a,from_left)
        for i in range(8):
            var l=sat(q-i*.014)
            var w=blend(p,mid,r,s01(l))+Vector2(0.,9.*sin(l*PI*5.))
            draw_circle(w,1.3,fade(GOLD if from_left else BLUSH,a*(1.-i*.12)),true,-1,true)
    if t>4.35 and t<6.74:
        var f=pulse((t-4.35)/2.39)
        bloom(r,42.,PINK,f*.40)
        blossom(r+Vector2(0,-6),9.,elapsed*.4,f,from_left)
func response(lap:Vector2,cup:Vector2):
    var m=(elapsed-noted)/1.68
    if m<0. or m>=1.:return
    var warm=note=="smith"
    for place in [lap,cup]:
        for i in range(15):
            var x=sat(m*1.3-i*.022)
            var delta=Vector2((noise1(i)-.5)*131*out(x),-x*(64+55*noise1(i+.4))+27.*x*x)
            if warm:wink(place+delta,6.*pulse(x),.35,GOLD,pulse(x))
            else:flake(place+delta,5.+noise1(i)*1.9,i+x*5.,PINK if i%2 else BLUSH,pulse(x))
        bloom(place,102,GOLD if warm else JADE,pulse(m)*.38)
var slope:float=0.
var rerun:float=-1.
var crown:int=0
func configure(h:Node2D,key:String,speed:float,power:int,small:bool,paired:bool,mode:int):
    actor=h
    scene=key
    tempo=speed
    juice=clampf(.84+power*.016,.86,1.19)
    special=small
    double_flower=paired
    form=mode
    crown=power
    length={"arrival":1.12,"arrival_light":1.04,"ward":.64,"parry":.46,"shatter":.66,"hurt":.44,"restore":1.05,"restore_glow":.92,"rewind":1.07,"win":2.3,"win_light":1.9,"embrace":.64,"shelter":1.38}.get(scene,.58)
    anchor1=bone(h,"sword")
    anchor2=bone(h,"free_hand")
    anchor3=bone(h,"torso")
    if scene.begins_with("rp_"):
        plan_reprise()
    awake=true
func reunion(partner:Node2D):
    guest=partner
    if scene=="rp_garden" and special:anchor3=bone(partner,"arrival_blossom")
    guest.modulate=Color(1,1,1,0)
func renew(power:int):
    if scene in ["arrival","arrival_light","win","win_light"]:return
    juice=minf(1.25,maxf(juice,.86+power*.016)+.065)
    if elapsed<.065:return
    elapsed=minf(.067,elapsed*.29)
    slope+=.83
func offset(b:Object,x:float,y:float,fallback:Vector2)->Vector2:
    if not is_instance_valid(b):return fallback
    var tr:Transform2D=b.call("get_global_transform")
    return to_local(tr*Vector2(x,y))
func arc(p:Vector2,r:float,ratio:float,a:float,d:float,width:float,tint:Color,alpha:float):
    if alpha<.006 or r<.04 or d==0.:return
    var total=clampi(int(abs(d)*12.),5,80)
    if ratio==1.:
        draw_arc(p,r,a,a+d,total+1,fade(tint,alpha),maxf(.42,width),true)
        return
    var pts=PackedVector2Array()
    pts.resize(total+1)
    if a==0. and d==TAU:
        if circle_basis.size()!=total+1:
            circle_basis.resize(total+1)
            for i in range(total+1):circle_basis[i]=dir(TAU*float(i)/total)
        var axes=Vector2(r,r*ratio)
        for i in range(total+1):pts[i]=p+circle_basis[i]*axes
    else:
        for i in range(total+1):
            var v=dir(a+d*float(i)/total)*r
            pts[i]=p+Vector2(v.x,v.y*ratio)
    draw_polyline(pts,fade(tint,alpha),maxf(.42,width),true)
func shards(p:Vector2,t:float,size:float,from:Color,to:Color,distance:float,count:int,lean:float,end:float):
    for j in range(count):
        var seed=noise1(j+.1+slope)
        var a=TAU*float(j)/count+seed*.4+.5
        var u=sat(t*(1.12+seed*.39)-noise1(j+11)*.16)
        var v=dir(a)*Vector2(1.,.83)*distance*(.55+seed*.54)
        var h=p+v*(u*1.48-u*u*.48)+Vector2(lean*u,end*u*u)
        var k=1.-s01((u-.47)/.52)
        var c=from.lerp(to,seed)
        var r=size*(.48+seed*.73)*k
        if r<.32:continue
        var e=dir(a+u*(2.45+seed*5.6))
        var y=e.orthogonal()*(.08+.33*abs(sin(j+5.3*u)))
        var z=PackedVector2Array([h-e*r,h-y*r,h+e*r*.56+y*r*.34,h+y*r*1.35])
        draw_colored_polygon(z,fade(c,k*.96))
        draw_line(z[0],z[1],fade(WHITE,k*.89),1.1,true)
        if j%3==0:wink(h,r*.57,a,WHITE,k)
func crest(p:Vector2,r:float,a:float):
    if a<.01:return
    var pts=PackedVector2Array([Vector2(-1,-.55),Vector2(-.49,-.05),Vector2(0,-.94),Vector2(.49,-.05),Vector2(1,-.55),Vector2(.71,.45),Vector2(-.71,.45)])
    for i in range(pts.size()):pts[i]=p+pts[i]*r
    draw_colored_polygon(pts,fade(WINE,a*.78))
    pts.append(pts[0])
    draw_polyline(pts,fade(GOLD,a),maxf(.65,r*.081),true)
    for i in [0,2,4]:wink(pts[i],r*.25,.13,GOLD,a)
    cut(p+Vector2(0,r*.04),-1.57,r*.36,r*.18,fade(WHITE,a))
func battle():
    var t=sat(elapsed/length)
    var hand=offset(anchor2,-85,-28,Vector2(56,-164))
    var chest=offset(anchor3,14,-144,Vector2(0,-182))
    var tip=offset(anchor1,626,181,Vector2(136,-156))
    match scene:
        "arrival": clock_face(t)
        "arrival_light": wake(t,hand,tip)
        "ward","shatter","parry": glass(t,chest)
        "hurt": recoil(t,chest)
        "restore","restore_glow": recover(t,chest,hand)
        "rewind": turn_back(t)
        "win","win_light": curtain(t,hand,tip)
        "embrace": returning(t,hand)
        "shelter": shelter(t)
func turn_back(t:float):
    var p=Vector2(-11.,-152.)
    var q=s01(t)
    var alpha=sat(1.67*pulse(t))
    var r=117.+56.*out(t*3.)-18.*s01((t-.76)/.24)
    var angle=-PI*.21-3.99*q
    arc(p,r,1.,angle-2.*PI*q,TAU,3.,WINE,alpha)
    arc(p,r,1.,angle,TAU,1.4,GOLD,alpha)
    arc(p,r-11,1.,angle,TAU,1.35,BLUSH,.8*alpha)
    for i in range(48):
        var ray=dir(i*TAU/48.)
        var major=i%4==0
        draw_line(p+ray*(r-3.),p+ray*(r-(17. if major else 7.)),fade(GOLD if major else BLUSH,alpha),2.1 if major else .9,true)
        if i%12==0:blossom(p+ray*r,9.,t,alpha)
    for j in range(2):
        var theta=angle if j==0 else -PI*.72-.33*q
        var size=r*(.94 if j==0 else .69)
        var c=GOLD if j==0 else BLUSH
        var pt=p+dir(theta)*size
        draw_line(p,pt,fade(c,alpha),2.65,true)
        cut(pt,theta,12.,4.,fade(c,alpha))
        arc(p,size,1.,theta,.96 if j==0 else .4,1.8,c,alpha*.55)
        wink(pt,11.+4.*pulse(t),t,c,alpha)
    bloom(p+dir(angle)*r,54.,PINK,.58*alpha)
func clock_face(t:float):
    var p=Vector2(-10.,-151.)
    var a=s01(t*6.)*(1.-s01((t-.52)/.47))
    var r=123.+50.*out(t*2.5)-57.*s01((t-.56)/.44)
    var rot=1.7-3.2*out(t)
    bloom(p,r*1.45,WINE,.7*a)
    bloom(p,r*.99,VERMILION,.26*a)
    arc(p,r,1.,0.,TAU,4.7,WINE,.88*a)
    arc(p,r,1.,0.,TAU,1.45,GOLD,.85*a)
    arc(p,r-14,1.,0.,TAU,1.1,ROSE,.76*a)
    arc(p,r-19,1.,0.,TAU,1.15,WHITE,.37*a)
    for i in range(60):
        var v=dir(TAU*i/60.)
        var major=i%5==0
        draw_line(p+v*(r-2.),p+v*(r-(14. if major else 6.)),fade(WHITE if major else GOLD,.88*a if major else .62*a),2.2 if major else 1.,true)
        if major:
            cut(p+v*(r-24.),v.angle(),7.,3.,fade(PINK if i%2==0 else GOLD,.96*a))
            if i%15==0:wink(p+v*r,13.,rot,WHITE,.94*a)
    for i in range(6):
        var th=TAU*i/6.+rot*.12
        var v=dir(th)
        var cen=p+v*r*.43
        # Interlocking lancets behind the hands of the clock.
        arc(cen,r*.46,1.,th-1.7,3.4,1.3,ROSE,.55*a)
        arc(p,r+5.,1.,th,TAU/8.,1.7,VERMILION,.76*a)
        arc(p,r+8.,1.,th+.2,TAU/9.,.94,BLUSH,.78*a)
    for pair in [[rot*2.63-.36,.94],[rot*.76+3.07,.67]]:
        var v=dir(pair[0])
        var end=p+v*r*pair[1]
        draw_line(p-v*31,end,fade(VERMILION,a),6.,true)
        draw_line(p-v*31,end,fade(WHITE,a),1.8,true)
        cut(end-v*10,v.angle(),18.,4.,fade(GOLD,a))
        wink(end,17.,rot,WHITE,a)
    for i in range(19):
        var u=sat(t*1.32-noise1(i)*.28)
        var th=i*2.4-1.32*u
        var pt=p+dir(th)*(r*.58+119.*(1.-u))
        flake(pt,6.+4.*noise1(i+.6),th-.5,BLUSH if i%3==0 and double_flower else VERMILION,pulse(u))
    bloom(Vector2(-21,-8),243.,VERMILION,.43*a,.18)
    for j in range(3):
        arc(Vector2(-14,-9),138.+j*18.+(t-.5)*44.,.17,rot+j*2.,4.8,2.1,ROSE if j%2 else GOLD,a*.83)
func wake(t:float,hand:Vector2,tip:Vector2):
    var c=BLUSH if double_flower else GOLD
    var path=s01(t/.41)
    var p=blend(Vector2(-152,-239),Vector2(-39,-324),hand,path)
    var a=sat(t*12.)*(1.-s01((t-.46)/.24))
    thread(Vector2(-152,-239),Vector2(-39,-324),hand,maxf(0,path-.6),path,2.1,PINK,a)
    blossom(p,10.+6.*pulse(path),t*5.,a,!double_flower)
    var b=pulse((t-.28)/.48)
    wink(tip,29.*b,1.35*t,WHITE,b)
    if b>0.:
        arc(tip,35.-26.*b,1.,t*4.,5.56,1.36,GOLD,b)
        for j in range(9):
            var u=sat((t-.29-.013*j)*2.29)
            var x=tip+dir(j*2.4)*(12.+57.*u)
            cut(x,j*2.4,11.*pulse(u)+.01,1.14,fade(c,pulse(u)))
    for j in range(12):
        var w=dir(TAU*j/12.+.46)
        var u=sat((t-.44-.023*noise1(j))*1.91)
        var z=Vector2(0,-6)+w*Vector2(196,33)*out(u)+Vector2(0,-24.*pulse(u))
        flake(z,8.,j+u*6.,VERMILION if j%2==1 else c,pulse(u))
func shield_pt(p:Vector2,r:float,v:Vector2)->Vector2:
    return p+Vector2(v.x*.55-v.y*.095,v.y)*r
func glass(t:float,chest:Vector2):
    var br=scene=="shatter"
    var touch=scene=="parry"
    var p=Vector2(101+clampf(chest.x*.23,-10,13),-151)
    var r=112.*juice
    var a=1.-s01((t-.49)*2.)
    var step=out(t*4.)
    if br:
        r*=1.+.08*step
        a=1.-s01((t-.08)/.29)
    elif touch:
        p.x-=19.*pulse(t)
        r*=1.+.095*step
        a=1.-s01((t-.34)/.66)
    else:
        p.x-=29.*(1.-step)
        r*=.47+.53*step
        a*=s01(t*7.)
        if special:
            r*=.78
            p.x+=18.
            a*=.74
    var tone=BLUSH if double_flower else WHITE
    if a>.005:
        bloom(p,r*1.02,ICE,.37*a,1.32)
        var corners=PackedVector2Array()
        var inner=PackedVector2Array()
        for i in range(10):
            var v=dir(-PI*.5+i*TAU/10.)
            corners.append(shield_pt(p,r,v))
            inner.append(shield_pt(p,r*.85,v))
        for i in range(10):
            var q=corners[i]
            var s=corners[(i+1)%10]
            var z=inner[i]
            var h=inner[(i+1)%10]
            draw_colored_polygon(PackedVector2Array([p,z,h]),fade(NIGHT if i%2 else IRIS,a*.37))
            draw_colored_polygon(PackedVector2Array([q,s,h,z]),fade(ICE if i%2 else IRIS,a*.57))
            draw_line(q,s,fade(NIGHT,.71*a),5.6,true)
            draw_line(q,s,fade(ICE,.97*a),2.35,true)
            draw_line(z,h,fade(GOLD,.9*a),1.68,true)
            draw_line(z,p,fade(ICE,.44*a),1.,true)
            cut(z,(p-z).angle(),6.,2.5,fade(WHITE,a))
            if i%2==0:
                var ray=(q-p).normalized()
                wink(q,r*.09,i*.71,WHITE,a)
                var loop=PackedVector2Array()
                for j in range(25):
                    var u=j/24.
                    var v=dir(-PI*.5+(i-.88+1.76*u)*TAU/10.)
                    loop.append(shield_pt(p,r*(.19+.61*pulse(u)),v))
                draw_polyline(loop,fade(WHITE,a*.82),1.73,true)
        bloom(p,36.,BLUSH,a)
        blossom(p,r*.211,.32+t*.55,a,!double_flower)
        if !br:crest(shield_pt(p,r,Vector2(0,-1.01)),12.5,a)
    if br:
        if t<.32:
            for j in range(7):
                var q=p
                for i in range(4):
                    var u=dir(j*2.39+.35*float(i%2))*Vector2(1.,1.3)*23.
                    var s=q+u+dir(i*1.75+j)*8
                    draw_line(q,s,fade(WHITE,a),2.4,true)
                    q=s
        bloom(p,129.,WHITE,.76*(1.-s01(t*2.8)))
        wink(p,113.*(1.-t),.18,GOLD,1.-s01(t*3.9))
        # Prismatic fragments follow ballistic arcs. Retain a clear face.
        shards(p,t,18.,ICE,IRIS,119.,21,35.,97.)
        shards(p,t,7.,BLUSH,GOLD,170.,13,48.,72.)
        for i in range(7):
            var d=dir(i*2.39)*Vector2(70,80)
            flake(p+d*out(t)+Vector2(44.*t,118.*t*t),6.,d.angle()+t*5.,tone,pulse(t))
    elif touch:
        wink(p+Vector2(18,-1),52.*(1.-t),.4,GOLD,a)
        shards(p+Vector2(15,1),t,8.,WHITE,ICE,88.,12,50.,12.)
        arc(p,68.+34.*step,1.25,-1.47,2.96,2.6,WHITE,a)
    else:
        for i in range(11):
            var u=sat(t*1.31-noise1(i)*.23)
            var v=dir(i*2.4+u*1.3)
            var x=shield_pt(p,r+(1.-u)*37.,v)
            wink(x,7.8*pulse(u),i,WHITE,pulse(u)*.85)
func recoil(t:float,chest:Vector2):
    var p=chest+Vector2(29,16)
    var a=(1.-s01(t*2.96))*(.62 if special else 1.)
    var s=juice*(.8 if special else 1.)
    bloom(p,102.*s,WINE,.73*a)
    bloom(p,47.*s,VERMILION,.7*a)
    for i in range(3):
        var th=.53+1.48*i
        var v=dir(th)
        cut(p+v*t*26.,th,(92.-t*58.)*s,6.*s+.1,fade(VERMILION,.88*a))
        cut(p,th,(80.-t*46.)*s,1.86*s,fade(WHITE,.98*a))
    wink(p,29.*s,.18,WHITE,a)
    for j in range(13):
        var h=noise1(j+.3)
        var u=sat(t*1.22-h*.16)
        var v=dir(2.34*j+.66+slope)*Vector2(107.,78.)*s
        var q=p+v*out(u)+Vector2(-85.*u,81.*u*u)
        var z=sat((1.-u)*3.7)
        if j%2==0:flake(q,(6.+h*6.)*s,j*3.+u*7.,VERMILION if j%4==0 else WINE.lightened(.16),z)
        elif u<.83:cut(q,v.angle(),maxf(.2,13.*(1.-u)),1.5,fade(GOLD,z))
func recover(t:float,chest:Vector2,hand:Vector2):
    var a=sat(pulse(t)*1.61)
    var end=chest+Vector2(5,4)
    if scene=="restore_glow":
        bloom(end,170.,JADE,a*.54)
        bloom(Vector2(0,-15.),193.,JADE,a*.74,.22)
        for i in range(3):
            var w=sat(t*1.6-i*.19)
            arc(Vector2(0,-12.-w*90.),122.-19.*w,.21,t*5.+i*2.,3.9,2.,JADE,pulse(w))
        return
    var light=BLUSH if double_flower else JADE
    var k=sat(t/.66)
    var o=Vector2(-54.,-10.)
    if special:o=Vector2(-185.,-173.)
    var bridge=(o+end)*.5+Vector2(147 if !special else 17,-120)
    var alpha=pulse(k)
    var p=blend(o,bridge,end,s01(k))
    thread(o,bridge,end,maxf(0.,k-.57),k,2.65,JADE,.91*alpha)
    if alpha>.001:
        blossom(p,13.+6.*alpha,elapsed*2.,sat(2.*alpha),!double_flower)
    for j in range(14 if !special else 8):
        var u=sat(t*1.32-noise1(j)*.34)
        var angle=j*2.4+u*3.
        var pos=Vector2(109.*cos(angle)*(1.-.3*u),-15.-230.*u+32.*sin(angle))
        if j%3==1:
            flake(pos,6.+5.*noise1(j),j*3.+u*4.,light,pulse(u),.8+.19*sin(j+u*5.))
        else:
            wink(pos,10.*pulse(u),.32*sin(j),JADE if j%2==0 else WHITE,pulse(u))
    var b=pulse((t-.43)*1.8)
    bloom(end,74.,JADE,b*.54)
    bloom(end,31.,light,b*.82)
    for i in range(5):
        var v=dir(i*TAU/5.-.5)
        flake(end+v*(15.+44.*out((t-.52)*2.)),10.*b,v.angle(),light,b)
    if !special:
        var f=pulse((t-.2)*1.75)
        bloom(hand,45.,PINK,.47*f)
        wink(hand,12.*f,.17,WHITE,f)
func curtain(t:float,hand:Vector2,tip:Vector2):
    var k=elapsed
    var c=GOLD if form==1 else ROSE if form==3 else PINK
    var a=s01(t*5.)*(1.-s01((t-.54)*2.18))
    if scene=="win":
        var paired=is_instance_valid(guest)
        var p=Vector2(-79 if paired else 0,-185)
        var spread=200. if paired else 168.
        bloom(p,spread*1.45,WINE,.59*a)
        bloom(p,spread*1.12,GOLD,.27*a)
        var r=spread*(.71+.29*out(t*4.4))
        arc(p,r,1.,0.,TAU,2.6,GOLD,a*.89)
        arc(p,r-7.,1.,0.,TAU,1.1,BLUSH,a*.75)
        for j in range(12):
            var th=j*TAU/12.-1.57
            var v=dir(th)
            var f=p+v*r*.61
            arc(f,.36*r,1.,th-1.9,3.8,1.44,c,a*.77)
            cut(p+v*(r-8.),th,14.,3.9,fade(GOLD,a))
            wink(p+v*r,9.+5.*cos(j*2.1+t*7.),.5*t,WHITE,.92*a)
        for j in range(2):
            var side0=-1 if j==0 else 1
            for i in range(9):
                var s=sat((t-.021*i)*5.)
                if s<.01:continue
                var th=side0*(.28+i*.167)
                var v=Vector2(sin(th),-cos(th))
                var pos=p+v*(r+15.+7.*s)
                if i%3==1:blossom(pos,13.*s,th,a,j==0 or !double_flower)
                else:
                    cut(pos,side0*.74+th-1.57,14.*s,4.6*s,fade(GOLD,a))
                    cut(pos+v*9.,-side0*.47+th-1.57,10.*s,2.4*s,fade(WHITE,a*.78))
        crest(p+Vector2(0,-r-18),24. if crown<2 else 35.,a)
        if paired:
            var m=s01((k-.14)/.39)
            guest.position=Vector2(-165.-11.*(1.-m),1.)
            guest.modulate=Color(1,.91+.09*m,.93+.07*m,m*(1.-s01((t-.72)/.27)))
            bloom(guest.position+Vector2(0,-3),115.,INK,a*.94,.19)
            bloom(guest.position+Vector2(0,-119),152.,PINK,pulse(m)*.59)
        return
    var shine=pulse((k-.09)/.66)
    if shine>.002:
        wink(tip,32.*shine,.4+k,WHITE,shine)
        bloom(tip,41.,GOLD,shine*.45)
    for j in range(2):
        var b=1 if j==0 else -1
        var u=sat((t-.02*j)*1.44)
        var v=Vector2(195*b,-83.)
        var h=Vector2((122-19*j)*b,-375)
        var z=Vector2(-73+23*b,-326)
        var petal=blend(v,h,z,s01(u))
        var q=sat(pulse(u)*3.)
        thread(v,h,z,maxf(0.,s01(u)-.37),s01(u),2.69,c if j==1 else GOLD,q)
        blossom(petal,12.+3.*u,b*t*4.,q,j==0 or !double_flower)
    for j in range(22):
        var seed=noise1(j-.31)
        var u=sat(t*1.47-noise1(j+4.)*.44)
        var w=Vector2(-304.+488.*seed+30.*sin(u*4.+j),-339.+u*354.+19.*cos(j*5.))
        var q=pulse(u)
        if j%3==2:wink(w,10.*q,.1,GOLD,q)
        else:flake(w,5.+6.*noise1(j),u*5.+j,BLUSH if j%2==1 and double_flower else VERMILION,sat(q*1.7),.69+.25*cos(j+u*7.))
func returning(t:float,hand:Vector2):
    var p=Vector2(97,-46)
    var m=Vector2(143,-229)
    var u=out(t)
    var at=blend(p,m,hand,u)
    thread(p,m,hand,maxf(0.,u-.6),u,2.,PINK,pulse(t))
    blossom(at,11.,3.*t,sat(2.*pulse(t)))
    wink(hand,15.*pulse(t),t,WHITE,pulse(t))
func shelter(t:float):
    var top=Vector2(-2,-343.+20.*(1.-out(t*4.)))
    var a=s01(t*5.)*(1.-s01((t-.61)*2.55))
    var radius=159.*(.54+.46*out(t*4.))
    bloom(top,148.,VERMILION,.38*a,.6)
    for j in range(8):
        var u=-1.+j*.25
        var v=u+.25
        var b=top+Vector2(radius*u,52.+31.*u*u)
        var e=top+Vector2(radius*v,52.+31.*v*v)
        # Pull the scallop along its radial line. This keeps the two triangles
        # disjoint at the steepest outer ribs throughout the opening.
        var m=top.lerp((b+e)*.5,.88)
        var fill=fade(VERMILION if j%2==0 else WINE,.82*a)
        draw_colored_polygon(PackedVector2Array([top,b,m]),fill)
        draw_colored_polygon(PackedVector2Array([top,m,e]),fill)
        draw_line(top,m,fade(BLUSH,.28*a),1.,true)
        draw_line(top,b,fade(GOLD,a*.8),1.2,true)
        draw_line(b,m,fade(ROSE,a),2.,true)
        draw_line(m,e,fade(ROSE,a),2.,true)
        wink(b,8.,.31,WHITE,a)
    blossom(top,14.,t,a)
    for i in range(16):
        var k=fposmod(t*1.5+i*.163,1.)
        var w=top+Vector2((1 if i%2==0 else -1)*(146.+noise1(i)*42.),79.+220.*k)
        draw_line(w,w+Vector2(-4,17),fade(ICE,a*pulse(k)),1.2,true)

# The illustration remains unwarped. Petals and water highlights are drawn in
# the same cropped 16:9 image coordinates on any native aspect ratio.
func first_light():
    scene="home"
    actor=self
    awake=true
func home():
    var parent:Control=get_parent()
    var area=parent.size
    if area.x<=0. or area.y<=0.:return
    var s=maxf(area.x/1672.,area.y/941.)
    var off=(area-Vector2(1672,941)*s)*.5
    var t=elapsed
    draw_set_transform(off,0.,Vector2(s,s))
    bloom(Vector2(979,283),270.,GOLD,.22+.105*sin(.93*t),.84)
    for i in range(39):
        var y=454.+noise1(i+.73)*74.
        var x=24.+697.*noise1(i+30.)
        var a=sin(t*(1.34+noise1(i))+i*2.49)
        if a>0.:
            bloom(Vector2(x,y),8.+21.*a,BLUSH,.57*a,.121)
            cut(Vector2(x,y),0.,11.*a,1.,fade(WHITE,.67*a))
    for j in range(38):
        var seed=noise1(j+3.)
        var u=fposmod(t*(.043+.078*seed)+noise1(j*.61),1.)
        var start=73.+1812.*noise1(j+8.4)
        var p=Vector2(start-345.*u+sin(j*12.7+u*9.)*58.,-55.+1054.*u+19.*cos(j+u*14.))
        var opacity=.93*sat(pulse(u)*3.)
        if p.y<449. and p.x>1080. and p.x<1540.:opacity*=.17
        var r=1.9+6.1*seed
        flake(p,r,j+u*8.,PINK if j%4!=2 else BLUSH,opacity,.14+.86*abs(sin(t*1.13+j)))
    # Pool of shadow for native localized captions, across the center.
    bloom(Vector2(776,521),751.,Color("#110d21"),.61,.85)
    draw_set_transform(Vector2.ZERO)
    draw_rect(Rect2(Vector2.ZERO,area),Color(.028,.014,.080,.085))


