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
var purchase_flight:bool=false
var shop_decoration:bool=true
var extra_sparks:bool=true
var double_flower:bool=true
var awake:bool=false
var form:int=0
var side:float=1.
var anchor1:Object
var anchor2:Object
var anchor3:Object

func _ready():
    if not radiance:prepare_ink(false)
func prepare_ink(_dust:bool):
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
    if not extra_sparks:return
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
    if which=="gift":
        # Reuse a flower during the natural exchange. Don't restart the
        # arc and snap the flower back to Ema on a quick shop close.
        var phase=fposmod(elapsed+5.78,8.)
        purchase_flight=phase<.24 or phase>5.64
        noted=elapsed if purchase_flight else elapsed+maxf(-.39,2.65-phase)-1.22
        return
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
    var extra=purchase_flight and delivery>=0. and delivery<1.
    var z=Vector2(0,-10.+1.5*sin(elapsed*2.4))
    var end=palm+z
    var k=sat(delivery/.56 if extra else (t-1.3)/1.36)
    var a=sat(1.65*pulse(k))
    var bright=.61+.39*sin(elapsed*3.1)
    if shop_decoration:
        bloom(pin,36.,PINK,.24+.24*bright)
        wink(pin,7.+3.*bright,elapsed*1.3,WHITE,.55+.38*bright)
    var u=s01(k)
    if a>0.:
        thread(pin,mid,end,maxf(0,u-.63),u,2.4,PINK,a)
        thread(pin+Vector2(1,-1),mid-Vector2(3,8),end,maxf(0,u-.5),u,1.,GOLD,a*.81)
        blossom(blend(pin,mid,end,u),9.6,elapsed*1.74,a)
    var linger=(s01((t-2.51)*4.)-s01((t-5.)*1.4))
    if extra:
        linger=pulse((delivery-.49)*2.)
    if linger>.001:
        bloom(palm+z,42.,GOLD,.44*linger)
        blossom(palm+z,11.8,elapsed*.46,linger)
        if not shop_decoration:return
        for i in range(5):
            var q=fposmod(elapsed*.7+i*.202,1.)
            wink(palm+Vector2(24.*cos(i*8.2+q),-10.-45.*q),5.*pulse(q),q,WHITE,linger*pulse(q))
    if shop_decoration and delivery>=0. and delivery<1.:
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
    anchor1=bone(h,"a3_sword")
    anchor2=bone(h,"a3_palm")
    anchor3=bone(h,"a3_sternum")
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



# Timepieces on the stage use the actor's local coordinates.
var grade:int=2
var saved_hand:Object
var hand_back:Object
var guard:float=0.
var grew:float=-2.
var rose_head:Object
var hem:Object
var eyes:Object
var prevstep:float=-1.
func intensity(tier:int):grade=tier
func fortify(value:int):
    if value>guard:grew=elapsed
    guard=float(value)
var n1_last:bool=false
var n1_blossom=Vector2.ZERO
func n1_last_stand():
    n1_last=true
    rose_head=bone(actor,"n1_pin")
    anchor2=bone(actor,"n1_inlay")
func find_hands(partner:Node2D):
    saved_hand=bone(partner,"save")
    hand_back=bone(actor,"n1_hand" if n1_last else "d_kneel_support")
func plan_reprise():
    length={"rp_fall":1.47,"rp_fall_shadow":1.47,"rp_rewind":1.61,"rp_reach":1.47,"rp_catch":1.48,
        "rp_gate":1.42,"rp_bell":1.25,"rp_gesture":1.45,"rp_win":2.18,"rp_garden":2.48,
        "rp_aura":0.,"rp_gaze":0.,"rp_bastion":0.}.get(scene,.87)
    if length<=0. or scene in ["rp_gesture","rp_fall","rp_fall_shadow"]:tempo=1.
    if scene=="rp_fuel":length=12.
    rose_head=bone(actor,"a3_pins")
    hem=bone(actor,"a3_edge3")
    eyes=bone(actor,"a3_gaze")
func tick_reprise(dt:float):
    if not is_instance_valid(guest):return
    if scene=="rp_reach":
        guest.modulate=Color(1.,.96,1.,s01((elapsed-.08)*4.)*(1.-s01((elapsed-.89)*2.03))*.93)
    elif scene=="rp_garden":
        guest.modulate=Color(1.,1.,1.,s01((elapsed-.025)*5.5)*(1.-s01((elapsed-1.65)*1.38)))
func reprise():
    match scene:
        "rp_fall","rp_fall_shadow": last_flower()
        "rp_rewind": unwind()
        "rp_catch": entwined()
        "rp_gaze","rp_aura": regalia()
        "rp_bastion": rampart()
        "rp_gate","rp_bell": overture()
        "rp_gesture": habit()
        "rp_win","rp_garden": encore()
        "rp_fuel": fire_circle()
        "rp_final": final_stroke()
var victim=Vector2(690,-178)
func goal(where:Vector2):
    victim=where
    length=.76
func final_stroke():
    var t=sat(elapsed/.76)
    var appear=s01(t*7.1)
    var k=appear*(1.-s01((t-.37)/.54))
    var axis=dir(-.54)
    var first=victim-axis*252.
    var end=first.lerp(victim+axis*289.,appear)
    var p=(first+end)*.5
    var half=first.distance_to(end)*.53
    bloom(victim,181.,WINE,k*.66,.81)
    if grade>0:
        lattice(victim,66.+28.*out(t*1.83),-.73+.28*out(t*2.),k*.57,GOLD,8)
        arc(victim,113.+19.*out(t),1.,t*4.,TAU*.8,1.65,ROSE,k)
    cut(p,-.54,half,17.*k,fade(INK,k))
    cut(p,-.54,half*1.07,11.*k,fade(VERMILION,k))
    cut(p,-.54,half,5.4*k,fade(WHITE,k))
    cut(p+Vector2(-21,23),-.54,half*.73,2.1*k,fade(GOLD,k))
    wink(victim,50.,-.54,BLUSH,k)
    if grade>0:
        shards(victim,t,8.1,GOLD,VERMILION,255.,count_for(21),-.54,1.)
    if grade>=2:
        for i in count_for(10):
            var a=-.54+(noise1(i)-.5)*1.15+(PI if i%2 else 0.)
            var pos=victim+dir(a)*(42.+178.*noise1(i+7))*out(t*1.1)
            flake(pos,9.+4.*noise1(i+2),i+t*5.,PINK if i%3 else GOLD,pulse(t))
func count_for(n:int)->int:
    return maxi(1,roundi(n*(.25+.36*grade)))
func beam(x:Vector2,y:Vector2,thick:float,c:Color,k:float):
    if k<.007 or x.distance_squared_to(y)<.2:return
    draw_line(x,y,fade(c,k*.18),maxf(.64,5.*thick),true)
    draw_line(x,y,fade(c,k),maxf(.45,thick),true)
func lattice(center:Vector2,r:float,spin:float,light:float,tint:Color,n:int):
    if r<3. or light<.007:return
    var stride=TAU/n
    arc(center,r,1.,0.,TAU,4.,INK,light*.82)
    arc(center,r,1.,0.,TAU,1.4,GOLD,light)
    arc(center,r*.93,1.,0.,TAU,1.6,tint,light)
    arc(center,r*.82,1.,0.,TAU,.75,GOLD,light*.88)
    for i in range(n):
        var a=spin+stride*i
        var p=center+dir(a)*r*.88
        var m=center+dir(a)*r*.53
        var u=dir(a-stride*.34)*r*.6+center
        var v=dir(a+stride*.34)*r*.6+center
        var j=center+dir(a)*r*.23
        draw_colored_polygon(PackedVector2Array([j,u,p,v]),fade(tint,light*(.12 if i%2 else .19)))
        draw_polyline(PackedVector2Array([j,u,p,v,j]),fade(tint,light*.76),1.15,true)
        draw_line(j,m,fade(GOLD,light*.62),.87,true)
        cut(p,a,r*.073,r*.023,fade(GOLD,light))
        cut(p,a,r*.043,r*.014,fade(BLUSH,light))
        if grade>=1:
            var q=center+dir(a+stride*.5)*r*.77
            arc(q,r*.05,1.,0.,TAU,1.,GOLD,.71*light)
            draw_line(q,center+dir(a+stride*.5)*r*.42,fade(GOLD,.39*light),.72,true)
func clock_hands(p:Vector2,r:float,rot:float,k:float,c:Color):
    var n=60 if grade>0 else 12
    for i in range(n):
        var v=dir(TAU*i/n)
        var section=(n==12 or i%5==0)
        draw_line(p+v*r*(.873 if section else .95),p+v*r,fade(c,k*(1. if section else .62)),2.1 if section else .83,true)
    for j in 2:
        var a=-PI/2.+rot/(12. if j else 1.)
        var tip=p+dir(a)*r*(.61 if j else .92)
        beam(p-dir(a)*r*.21,tip,2. if j else 1.32,c,k)
        cut(tip-dir(a)*r*.065,a,r*.091,r*.027,fade(c,k))
    draw_circle(p,5.,fade(c,k),true,-1,true)
    draw_circle(p,3.,fade(WINE,k),true,-1,true)
func last_flower():
    var t=elapsed
    if scene=="rp_fall_shadow":
        var k=1.-s01((t-1.25)*4.8)
        bloom(Vector2(-16,-66),228.,INK,k*.45,.65)
        var u=sat((t-1.)*2.15)
        if u>0.:
            arc(Vector2(-70,-6),26.+126.*out(u),.107,0.,TAU,1.5,VERMILION,pulse(u)*.61)
            arc(Vector2(-70,-6),30.+85.*out(u),.091,0.,TAU,1.,BLUSH,pulse(u)*.52)
        return
    var a=1.-s01((t-1.17)*3.4)
    var u=sat((t-.16)/.67)
    var v=sat((t-.83)/.25)
    var point=Vector2(-25.-106.*u-12.*out(v),-274.+262.*u*u-14.*sin(v*PI))
    if n1_last:
        if t<.16:n1_blossom=coord(rose_head,point)
        point=n1_blossom.lerp(point,s01(u*1.35))
    elif t<.16:point=offset(rose_head,-77.,-122.,point)
    # A separate jewelled tassel releases before the flower scatters.
    var jewel=point+dir(t*6.2-1.2)*lerpf(17.,8.,u)
    draw_line(point,jewel,fade(GOLD,a*.76),1.0,true)
    cut(jewel,t*6.2-1.2,5.5,2.2,fade(GOLD,a))
    cut(jewel,t*6.2-1.2,4.,1.5,fade(VERMILION,a))
    blossom(point,12.5-3.*v,t*6.,a*(1.-s01((t-1.)*4.8)),true)
    wink(jewel,7.,t*2.5,GOLD,a*(.51+.48*cos(t*17.)))
    var amount=count_for(10)
    for i in amount:
        var m=sat((t-.73-i*.012)/.56)
        var w=dir(2.4*i)
        var end=Vector2(-144+77.*w.x,-8.-6.*w.y)
        var s=blend(Vector2(-117,-62),Vector2(-152,-24)+w*66.,end,m)
        flake(s,5.+3.*noise1(i),6.*m+i,VERMILION if i%3 else ROSE,pulse(m)*a,.36+.57*absf(cos(5.*m+i)))
func unwind():
    var t=elapsed
    var k=s01(t*3.9)*(1.-s01((t-1.01)/.58))
    var q=s01((t-.2)/.92)
    var p=Vector2(-67,-152)
    var r=135.+36.*out(t*3.)+18.*s01((t-.95)*3.)
    bloom(p,r*1.55,NIGHT,k*.95)
    bloom(p,r*1.42,IRIS,k*.64)
    lattice(p,r,-q*.58,k*.9,IRIS.lerp(PINK,q),12)
    clock_hands(p,r*1.06,-.13-TAU*2.*q,k,GOLD.lerp(BLUSH,q))
    for j in range(3):
        var a=-q*TAU*(1.+.16*j)+j*2.1
        arc(p,r+8.*j,1.,a,.74,2.+j,PINK,k*.56)
        wink(p+dir(a)*(r+8.*j),9.,-q*7.,WHITE,k)
    if grade>=2:
        var m=s01((t-.28)/.82)
        for i in count_for(18):
            var poly=dir(2.4*i+.55*q)
            var v=p+poly*(r*(1.51-.57*m)+39.*(1.-m)*noise1(i))
            cut(v,i*2.4-.2+q*4.,(17.-9.*q)*noise1(i+3),2.8,fade(ICE,k*.86))
func entwined():
    var t=elapsed
    var hand=offset(saved_hand,57.,18.,Vector2(-104,-100))
    var hers=coord(hand_back,Vector2(-109.,-89.))
    if n1_last:hers=hers.lerp(coord(anchor2,hers),.58)
    elif t>.75:hers=hers.lerp(offset(anchor2,-85.,-28.,Vector2(0.,-160.)),s01((t-.75)*4.))
    var k=s01((t-.21)*5.8)*(1.-s01((t-.88)*3.3))
    var p=hand.lerp(hers,.36)
    if k>0.:
        thread(hand,hand.lerp(hers,.5)+Vector2(0.,26.),hers,0.,1.,2.3,GOLD,k)
        bloom(p,42.,PINK,k*.47)
        wink(p,19.*pulse((t-.44)*2.3),-t*1.8,BLUSH,k)
        blossom(p,6.5,-t*3.,k)
        var u=sat((t-.51)*2.18)
        arc(p,5.+109.*out(u),1.,0.,TAU,2.,WHITE,pulse(u)*.75)
    var pin=Vector2(-21,-268)
    if n1_last:pin=coord(rose_head,pin)
    elif t>.765:pin=offset(rose_head,-76.,-126.,pin)
    var n=count_for(18)
    for i in n:
        var u=sat((t-.38-.019*i)/.71)
        var v=dir(i*2.4)
        var v0=Vector2(-86.+174.*v.x,-11.-20.*noise1(i+5))
        var pos=blend(v0,Vector2(-43.,-173.)+Vector2(197.,148.)*v,pin,s01(u))
        var tint=VERMILION if i%3 else BLUSH
        flake(pos,6.+3.*noise1(i),i*2.41-7.*u,tint,pulse(u),.8)
    wink(pin,19.,-3.*t,WHITE,pulse((t-.94)*1.93))
func habit():
    var t=sat(elapsed/length)
    var pin=offset(rose_head,-75.,-130.,Vector2(-29.,-264.))
    if crown==2:
        wink(pin,10.,3.*t,GOLD,pulse(t*1.55))
        flake(pin+Vector2(-53.*t,72.*t*t),5.,t*7.,VERMILION,pulse(t))
    elif crown==3:
        var eye=coord(eyes,Vector2(15,-247))
        bloom(eye,35.,VERMILION,pulse(t)*.48)
        cut(eye,.1,28.*pulse(t),1.,fade(WHITE,pulse(t)*.67))
    else:
        var v=offset(rose_head,39.,-25.,Vector2(29,-236))
        for i in 3:
            var z=sat(2.*t-i*.18-.44)
            bloom(v+Vector2(28.*z,-22.*z*z),7.+7.*z,ICE,pulse(z)*.19,.45)
func regalia():
    var t=elapsed
    var k=.61+.24*cos(t*2.16)
    var p=coord(hem,Vector2.ZERO)
    if scene=="rp_gaze":
        var eye=coord(eyes,Vector2(18,-244))
        var z=sin(t*2.16)
        bloom(eye,14.+4.*z,VERMILION,.24+.13*k,.61)
        cut(eye,.06,7.+5.*k,.68,fade(ROSE,.53*k))
        # Three pieces of filigree follow the skirt instead of the screen origin.
        var q=p+Vector2(-6,-9)
        for i in range(-2,3):
            var a=Vector2(18.*i,-1.8*i*i+1.6*cos(t*2.-i*.4))
            cut(q+a,PI*.5-i*.13,6.-absf(i),1.5,fade(GOLD,k*.72))
            cut(q+a,PI*.5-i*.13,3.4,1.,fade(VERMILION,k))
            if i<2:draw_line(q+a+Vector2(2,-1),q+a+Vector2(15,-2.2*i),fade(GOLD,k*.5),.77,true)
        return
    var s=Vector2(-8,-153)
    bloom(s,212.,WINE,.47*k)
    bloom(s+Vector2(0,-31),154.,VIOLET,.3*k)
    var r=146.+5.*sin(t*.97)
    for j in range(3):
        var a=t*.277+j*TAU/3.
        arc(s,r,1.,a,1.56,1.14,VERMILION,k*.54)
        arc(s,r-6.,1.,a+.42,.67,.85,GOLD,k*.62)
        var q=s+dir(a)*r
        cut(q,a,9.,3.,fade(ROSE,k*.84))
        cut(q,a,6.,1.4,fade(INK,k))
    arc(Vector2.ZERO,122.,.133,0.,TAU,1.65,WINE,.77)
    arc(Vector2.ZERO,111.,.14,0.,TAU,.9,ROSE,.54*k)
    for j in count_for(11):
        var u=fposmod(t*.248+j*.327,1.)
        var x=(83.+47.*noise1(j)+14.*cos(t+j))*(1 if j%2 else -1)
        var m=Vector2(x,-24.-u*257.)
        flake(m,4.+2.*noise1(j+3),t+2.*j,VERMILION if j%3 else VIOLET,pulse(u)*.92,.6)
func rampart():
    var t=elapsed
    var heat=clampf(guard/36.,0.,1.)
    var extra=pulse((t-grew)*2.)
    var v=s01(t*3.7)
    var a=v*(.24+.37*heat+.28*extra)
    for i in range(-2,3):
        var x=69.*i
        var h=(116.-21.*absf(i)+24.*heat+11.*extra)*v
        if h<=19.:continue
        var p=Vector2(x,-12)
        var top=p-Vector2(0,h+31.)
        var tint=IRIS.lerp(ICE,.44+.22*cos(i+t*2.))
        var pts=PackedVector2Array([p+Vector2(-32.,0),p+Vector2(-32.,18.-h),top,p+Vector2(32.,18.-h),p+Vector2(32.,0.)])
        draw_colored_polygon(pts,fade(tint,a*.19))
        draw_polyline(pts,fade(tint,a*.82),2.,true)
        draw_polyline(PackedVector2Array([top+Vector2(-26,51),top+Vector2(0,10),top+Vector2(26,51)]),fade(GOLD,a),1.,true)
        for j in range(-1,2):
            var start=top+Vector2(15.*j,47.+9.*absf(j))
            draw_line(start,p+Vector2(15.*j,-2),fade(tint,a*.54),1.,true)
        blossom(top+Vector2(0,40),9.,.4,a*.95,true)
        wink(top,5.+6.*extra,t,GOLD,a)
    arc(Vector2(0.,-12.),181.,.096,PI,PI,1.6,ICE,a)
    bloom(Vector2(0.,-34.),156.,IRIS,extra*.5,.38)
func overture():
    var t=elapsed
    var lift=s01((t-.06)*3.3)
    var k=lift*(1.-s01((t-.73)/.65))
    var p=Vector2(-7,-158)
    var j=clampi(crown,1,3)
    var r=97.+61.*lift+18.*t
    if scene=="rp_gate":
        var hue=[PINK,ICE,VERMILION][j-1] as Color
        bloom(p,r*1.44,WINE,.58*k)
        if j==1:
            arc(p,r,1.,-PI*.33,TAU*lift,1.63,GOLD,k*.95)
            arc(p,r*.945,1.,-PI*.33,-TAU*lift,1.2,PINK,k*.74)
            for i in range(8):
                var a=i*PI*.25+lift*.87
                var v=p+dir(a)*r
                blossom(v,12.-4.*(i%2),t+i,k,i%2==1)
        elif j==2:
            for i in range(-2,3):
                var v=Vector2(i*73,-31.)
                var u=out((t-.067*absf(i))/.47)
                var m=(273.-52.*absf(i))*u
                beam(v,v-Vector2(0.,m),1.15,hue,k)
                var top=v-Vector2(0.,m)
                cut(top+Vector2(0,29),PI*.5,48.,13.,fade(ICE,k*.32))
                cut(top+Vector2(0,29),PI*.5,41.,6.,fade(IRIS,k*.53))
                wink(top,13.,t,GOLD,k)
            arc(p,r*.9,.81,-t*4.,TAU*lift,1.6,IRIS,k)
        else:
            lattice(p,r,.69*lift,k,VERMILION,12)
            crest(p-Vector2(0,r-1),23.,k)
            for i in 5:
                var a=-PI*.5+(i-2)*.31
                beam(p+dir(a)*r,p+dir(a)*(r+36.-11.*absf(i-2)),1.,GOLD,k*.76)
        return
    var tip=offset(anchor1,626.,181.,Vector2(104,-220))
    var u=sat((t-[.19,.35,.38][j-1])/.64)
    var a=pulse(u)
    var tint=[PINK,ICE,VERMILION][j-1] as Color
    wink(tip,19.,t*2.7,WHITE,a)
    for i in count_for(12):
        var f=sat(u*1.38-i*.017)
        var v=Vector2(-120.+260.*noise1(i+8),-18.)
        var m=Vector2(53.*cos(i+t),(-125.-152.*noise1(i))*out(f))
        flake(v+m,5.8,4.*u+i*1.63,tint if i%3 else BLUSH,pulse(f)*.73)
func encore():
    var t=elapsed
    var finish=crown==2
    if scene=="rp_garden":
        var k=s01(t*2.6)*(1.-s01((t-1.42)*1.02))
        var p=Vector2(-56,-117)
        bloom(p,272.,WINE,k*.48)
        bloom(p,206.,PINK,k*.3)
        if finish:lattice(p,163.+11.*out(t),-.25*t,.63*k,GOLD,10)
        if special and is_instance_valid(anchor3) and t>.48:
            var flower=coord(anchor3,p)
            var l=pulse((t-.48)/1.14)
            bloom(flower,21.,GOLD,l*.48)
            wink(flower+Vector2(2,-2),7.,.2+t,WHITE,l)
        var m=sat((t-.25)/1.87)
        for i in count_for(18):
            var s=Vector2(-251.+421.*noise1(i+10),-4.)
            var u=sat((t-i*.031-.31)/1.34)
            var d=s+Vector2(24.*sin(3.*u+i),-49.*noise1(i)*out(u))
            var c=d+Vector2(8.*sin(i+2.*u),-8.)
            beam(s,c,.75,JADE,pulse(u)*.49)
            blossom(c,7.+5.*noise1(i+6),t*.35+i,pulse(u),i%3==1)
        arc(Vector2(-54,0),216.*out(m*3.),.094,0.,TAU,1.35,BLUSH,pulse(m))
        return
    if finish:
        # A held stroke of light on the first accent. No hit stop or changes
        # to simulation time, card logic or reward presentation.
        var m=sat((t-.355)/.51)
        var strk=Vector2(51,-167)
        var dirn=dir(-.49)
        var e=s01(m*6.)
        var f=1.-s01((m-.34)*1.58)
        var weight=e*f
        var from=strk-dirn*141.
        var to=strk+dirn*213.
        beam(from,from.lerp(to,e),4.2,VERMILION,weight)
        cut(strk+dirn*21.,-.49,171.*e,8.*weight,fade(BLUSH,weight))
        cut(strk+dirn*22.,-.49,184.*e,2.6*weight,fade(WHITE,weight))
        wink(strk+dirn*67.,28.,t,WHITE,weight)
        if grade>=2:shards(strk,m,6.,GOLD,VERMILION,145.,count_for(15),-.47,1.)
    if special:
        var q=sat((t-.28)/1.62)
        var rootpt=Vector2(-76,-214)
        var iend=Vector2(-23.,-265.)
        thread(Vector2(-204,-193),Vector2(-144,-292),iend,maxf(0,q*2.-.62),minf(1.,q*2.),2.,GOLD,pulse(q))
        for i in count_for(16):
            var z=sat(1.52*q-i*.024)
            var p=rootpt+Vector2(164.*cos(i*2.4),-90.*absf(sin(i*2.4)))*out(z)+Vector2(0.,184.*z*z)
            flake(p,4.+3.*noise1(i+4),i+z*4.,BLUSH if i%3 else VERMILION,pulse(z),.84)
        blossom(iend,8.,t,pulse(q))
    else:
        wink(offset(anchor1,610.,181.,Vector2(93,-222)),13.,t,GOLD,pulse((t-.67)/.86))

func chapter(which:String,g:int):
    grade=g
    actor=self
    scene=which
    length=0.
    awake=true
    if scene in ["menu","salon"]:fit_painting()
func fit_painting():
    if has_meta("album"):return
    # Native menu art is authored on a padded 2560-wide canvas which can pan.
    # Fit the real viewport in its local coordinates, preserving the logo layer.
    var pic:Control=get_parent()
    var frame:Control=pic.get_parent()
    var box=frame.get_global_transform_with_canvas().affine_inverse()*get_viewport_rect()
    if scene=="salon":
        # Retain both faces. Extra width runs off the left, extra height
        # below the buttons. Keep the particles in the same painted frame.
        var framed=Vector2(maxf(box.size.x,box.size.y*1.62),maxf(box.size.y,box.size.x/1.94))
        box.position.x=box.end.x-framed.x
        box.size=framed
    if pic.position.distance_squared_to(box.position)>.002:pic.position=box.position
    if pic.size.distance_squared_to(box.size)>.002:pic.size=box.size
func panorama():
    var viewport:Control=get_parent()
    var area=viewport.size
    if area.x<32. or area.y<24.:return
    var s=maxf(area.x/1672.,area.y/941.)
    var inset=(area-Vector2(1672.,941.)*s)*.5
    draw_set_transform(inset,0.,Vector2(s,s))
    var t=elapsed
    if scene in ["rain","menu"]:
        var main=scene=="menu"
        if main:
            var glow=.63+.17*sin(t*.89)+.12*sin(t*1.64)
            bloom(Vector2(1611,281),267.,GOLD,.37*glow)
            bloom(Vector2(981,363),135.,PINK,.27*glow)
            wink(Vector2(1499,663),13.,.13*t,GOLD,.23+.6*pow(.5+.5*cos(t*1.36),7.))
            for j in count_for(33):
                var p=Vector2(43.+911.*noise1(j+7.5),550.+116.*noise1(j+31.1))
                var a=pow(.5+.5*sin(t*(.91+noise1(j))+j*4.51),3.)
                bloom(p,5.+7.*noise1(j),GOLD,.68*a)
        else:
            bloom(Vector2(1094,667),171.,ICE,.071+.06*sin(1.17*t),.38)
            bloom(Vector2(636,398),690.,NIGHT,.56,.95)
        for i in count_for(142 if main else 196):
            var seed=noise1(i+5.1)
            var y=fposmod(t*(317.+467.*seed)+1112.*noise1(i),1070.)-74.
            var x=fposmod(1905.*noise1(5.77*i+64.)-y*.206,1860.)-88.
            var pos=Vector2(x,y)
            var k=.067+.17*seed*seed
            if main and x<720.:k*=.34
            if x>1070. and x<1405. and y>190. and y<443.:k*=.19
            draw_line(pos,pos+Vector2(-4.54,22.)*(.51+seed),fade(BLUSH if i%5==0 else ICE,k),.39+seed*.69,true)
        for i in count_for(25):
            var z=fposmod(t*.71+.87*i,1.)
            var p=Vector2(33.+1507.*noise1(i+2.7),714.+216.*noise1(i-.37))
            if not main and p.x>740. and p.x<1303.:continue
            var radius=6.+43.*z
            arc(p,radius,.13,0.,TAU,.86,ICE,pulse(z)*.48)
            bloom(p,42.*z,WHITE,pulse(z)*.23,.083)
        if main:
            for i in count_for(13):
                var u=fposmod(t*(.045+.061*noise1(i))+noise1(i+8.8),1.)
                var p=Vector2(1609.-1611.*u,541.+293.*noise1(i+1.4)+cos(11.*u+i)*51.)
                flake(p,3.+8.*noise1(i+4),i+8.*u,WINE.lerp(VERMILION,noise1(i+12.)),pulse(u)*.95,.13+.86*absf(sin(u*10.+i)))
        else:
            var v=fposmod(t*.6,1.)
            var drop=Vector2(1135.,691.)
            arc(drop,9.+137.*out(v),.16,0.,TAU,1.3,PINK,.55*pulse(v))
            wink(drop,10.,-.17,GOLD,pow(.5+.5*cos(t*3.),4.)*.81)
    elif scene=="promise":
        var u=.5+.5*cos(.98*t)
        bloom(Vector2(226,684),340.,GOLD,.14+.19*u,.63)
        bloom(Vector2(1245,537),88.,PINK,.21+.19*u)
        wink(Vector2(1233,557),16.,t*.26,GOLD,.22+.56*u*u)
        for i in count_for(69):
            var seed=noise1(i+1.31)
            var p=Vector2(77.+1540.*noise1(.44+i),9.+508.*noise1(1.17*i))
            if p.x>1019. and p.y>152.:continue
            var q=pow(.5+.5*cos(t*(.47+seed)+i),6.)
            wink(p,2.+5.2*seed,.26,WHITE,.78*q)
        bloom(Vector2(706,417),734.,NIGHT,.49,.83)
    elif scene=="salon":
        var light=.5+.5*cos(.91*t)
        bloom(Vector2(802,98),312.,VERMILION,.17+.21*light)
        bloom(Vector2(1501,123),237.,BLUSH,.22+.18*(1.-light))
        for i in 5:
            var x=819.+234.*cos(t*.24+i*1.7)
            var span=18.+19.*noise1(i)
            var beampts=PackedVector2Array([Vector2(x,-15.),Vector2(x+span,-15.),Vector2(x-203.+span*4.,597.),Vector2(x-253.,597.)])
            var colours=PackedColorArray([fade(GOLD,.038),fade(BLUSH,.072),Color.TRANSPARENT,Color.TRANSPARENT])
            draw_polygon(beampts,colours)
        for pair in [Vector2(995,44),Vector2(1049,383),Vector2(1301,202),Vector2(1504,136),Vector2(1482,384)]:
            var k=pow(.5+.5*sin(1.8*t+pair.x),10.)
            wink(pair,7.+6.*k,t*.24,WHITE,k*.9)
        if grade>=1:
            var phase=fposmod(t*.157,1.)
            var s0=Vector2(332,692)
            var s1=Vector2(960,425)
            var control=Vector2(858,557)
            var p=blend(s0,control,s1,phase)
            bloom(p,42.,VERMILION,.36*pulse(phase),.47)
            wink(p,5.,.13,PINK,.83*pulse(phase))
    if scene in ["promise","salon"]:
        for i in count_for(41):
            var seed=noise1(i+.39)
            var u=fposmod(t*(.042+.073*seed)+i*.1759,1.)
            var x=773.+994.*noise1(1.7*i+9.) if scene=="salon" else 1815.*noise1(i+.71)
            var p=Vector2(x-303.*u+cos(u*9.3+i*1.7)*61.,-35.+1033.*u+29.*sin(u*7.+i))
            var a=sat(pulse(u)*3.)*.93
            if p.x>950. and p.y<438. and p.x<1550.:a*=.13
            if scene=="salon" and p.x<630.:a*=.24
            var color=VERMILION if i%3==0 and scene=="salon" else BLUSH if i%2 else PINK
            flake(p,2.+seed*6.,t+i+3.*u,color,a,.18+.77*absf(cos(i+t)))
    draw_set_transform(Vector2.ZERO)
    if scene=="promise" and not has_meta("album"):
        var center=area*Vector2(.5,.49)
        # The soft panel follows the native victory caption. End the gradient
        # before the edge of Ema's face and omit it in the picture gallery.
        var col=Color(.026,.018,.078,.61)
        var xs=[-.204,-.151,.151,.204]
        var ys=[-.091,-.056,.056,.091]
        for row in 3:
            for j in 3:
                var points=PackedVector2Array()
                var colors=PackedColorArray()
                for step in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
                    var xx=j+step.x
                    var yy=row+step.y
                    points.append(center+Vector2(xs[xx],ys[yy])*area)
                    colors.append(col if xx in [1,2] and yy in [1,2] else Color(col,0.))
                draw_polygon(points,colors)
        for k in [-1.,1.]:
            var p=center+Vector2(0.,.069*area.y*k)
            draw_line(p-Vector2(area.x*.169,0),p+Vector2(area.x*.169,0),fade(GOLD,.46),1.,true)
            cut(p,0.,11.,3.,fade(GOLD,.88))
    if scene=="menu" and not has_meta("album"):bloom(area*Vector2(.41,.746),area.y*.349,INK,.65,.81)

var stars:Array[float]=[]
var launched:int=0
var finish_time:float=-1.
func one_fuel():
    stars.append(elapsed)
    length=elapsed+12.
func one_flame(i:int):
    launched=i+1
    length=elapsed+4.
func release_fuel():
    finish_time=elapsed
    length=elapsed+.17
func fire_circle():
    var k=1. if finish_time<0. else 1.-s01((elapsed-finish_time)*6.)
    for i in range(launched,stars.size()):
        var t=elapsed-stars[i]
        var q=s01(t/.31)
        var place=float(i+.5)/maxf(1.,float(crown))
        var dest=Vector2(-29.,-134.)+dir(-3.08+place*2.37)*Vector2(132.,164.)
        var palm=Vector2(-10.+place*138.,-13.)
        var p=blend(palm,palm+Vector2(-155.,-65.),dest,q)
        var x=2.5*t+i*4.
        p+=Vector2(1.3*cos(x),3.*sin(x))
        if q<1.:
            thread(palm,palm+Vector2(-155.,-65.),dest,maxf(q-.61,0.),q,2.,GOLD,k)
            cut(p,x*.33,14.*(1.-q),8.*(1.-q),fade(PINK,k*(1.-q)))
        bloom(p,38.,VERMILION,k*.77)
        cut(p+Vector2(0.,-7.),PI*.5+sin(x)*.18,15.+3.*sin(x),6.,fade(VERMILION,k))
        cut(p,PI*.5,9.,4.,fade(GOLD,k))
        wink(p,8.,x,WHITE,k)


func lights(rate:float):
    actor=self
    scene="cabinet"
    tempo=rate
    awake=true
func footlights():
    var t=elapsed
    var p=Vector2(552,264)
    bloom(p,569.,Color("#5c173a"),.77,.89)
    bloom(p,441.,Color("#b45b67"),.31,.92)
    for i in 23:
        var a=float(i)*PI/22.
        var x=p+dir(a-PI)*315.
        beam(x,x+Vector2(0,274.),1.,GOLD,.05)
    for i in 3:arc(p,247.+13.*i,1.,0.,TAU,1.,GOLD,.12)
    for j in 60:
        var a=TAU*j/60.
        var x=p+dir(a)*247.
        if j%5==0:cut(x,a,11.,3.3,fade(GOLD,.33))
        else:draw_line(x-dir(a)*3.,x+dir(a)*3.,fade(GOLD,.14),1.25,true)
    var base=Vector2(552,519)
    bloom(base,443.,Color("#a33847"),.66,.16)
    bloom(base,373.,Color.BLACK,.82,.125)
    for i in 3:arc(base,309.+i*13.,.127,.0,TAU,1.2,GOLD,.16)
    for i in 25:
        var u=fposmod(noise1(i+.2)+t*(.035+noise1(i+.4)*.055),1.)
        var pos=Vector2(13.+1078.*noise1(i)+21.*sin(i+u*7.),574.-581.*u)
        var c=PINK if i%2 else GOLD
        if i%3==1:flake(pos,3.4+noise1(i)*3.,t*.72+i,c,pulse(u)*.53)
        else:draw_circle(pos,2.3,fade(c,pulse(u)*.54),true,-1,true)


func little_fire(act:int,speed:float):
    actor=self
    scene="hearth"
    tempo=speed
    camp_act=act
    awake=true
func kindling():
    var t=elapsed
    var p=Vector2.ZERO
    var candle=Color("#fac975") if camp_act==2 else Color("#ff9772")
    var heat=.31+.051*cos(5.8*t)+.06*sin(t*6.1)
    var source=p+Vector2(0,-44)
    bloom(source,225.,candle,heat*1.2)
    bloom(source,82.,VERMILION,.88)
    for i in 9:
        var a=TAU*i/9.
        var q=p+dir(a)*Vector2(56.,12.)-Vector2(0,11.)
        cut(q,-.2+sin(5.*a)*.25,18.,8.,INK)
        cut(q-Vector2(0,3.),-.2+sin(5.*a)*.25,13.,4.,BRASS.darkened(.27))
    for j in 3:
        cut(p-Vector2(0,15.),.41*j-.4,47.,7.,WINE)
        cut(p-Vector2(0,19.),.41*j-.4,47.,3.,BRASS)
    for j in 13:
        var v=fposmod(j*.24+t*(.63+.37*noise1(j)),1.)
        var a=2.1*j+t*1.57
        var q=p+Vector2(sin(a)*(1.-v)*26.+v*6.*cos(t*3.),-24.-v*(46.+54.*noise1(j+21.)))
        var r=8.+17.*(1.-v)
        bloom(q,32.,candle,(1.-v)*.57)
        cut(q,PI*.5+.18*sin(a),r,r*.53,fade(candle.lerp(ROSE,v),pulse(v*.9)*.73))
        cut(q,PI*.5+.18*sin(a),r*.69,r*.29,fade(GOLD.lerp(WHITE,.66),pulse(v)*.71))
    for i in 11:
        var u=fposmod(.09*i+t*.47,1.)
        var q=p+Vector2(sin(3.6*i+t)*u*32.,-42.-166.*u)
        wink(q,3.+noise1(i)*1.6,u*PI,candle,pulse(u))


# The native controls retain their input, focus, tooltips, numbers and state.
var enamel:Texture2D
var plate_image:Control
var plate_glow:Control
var touched:float=-5.
var selected:bool=false
var now_energy:int=-1
var max_energy:int=3
var spin_from:float=0.
var spin_to:float=0.
var fraction_from:float=1.
var fraction_to:float=1.
var health:float=1.
var route:PackedVector2Array
const STEEL=Color("#251724")
const BRASS=Color("#a45c3a")
const CHERRY=Color("#500b21")
func ornament(kind:String,texture:Texture2D,tier:int):
    scene="ui_"+kind
    grade=tier
    enamel=texture
    actor=self
    length=0.
    awake=true
    if kind in ["vines","ink"]:set_process(false)
    queue_redraw()
func end_state(pic:Control,shine:Control):
    plate_image=pic
    plate_glow=shine
func energy(amount:int,capacity:int):
    if now_energy==amount and max_energy==capacity:return
    var start=lerpf(spin_from,spin_to,out((elapsed-touched)*2.))
    fraction_from=lerpf(fraction_from,fraction_to,out((elapsed-touched)*2.))
    spin_from=start
    spin_to=start+(amount-now_energy)*PI/4. if now_energy!=-1 else 0.
    now_energy=amount
    max_energy=maxi(capacity,1)
    fraction_to=sat(float(amount)/max_energy)
    touched=elapsed
func thorn(hp:float,defence:int):
    health=hp
    guard=defence
    queue_redraw()
func press(key:String):
    if key=="OnFocus":selected=true
    if key=="OnUnfocus":selected=false
    if key in ["OnPress","CallReleaseLogic"]:touched=elapsed
func ink_path(way:PackedVector2Array):
    route=way
    queue_redraw()
func interface_art():
    var view:Control=get_parent()
    if view.size.x<1.:return
    match scene:
        "ui_dial": energy_disc(view.size*.5)
        "ui_seal": seal_button(view.size*.5)
        "ui_vines": thorn_frame(view.size)
        "ui_stamp": stamp(view.size*.5)
        "ui_ink": brush()
        "ui_practice": practice(view.size*.5)
func energy_disc(p:Vector2):
    var t=elapsed
    var u=out((t-touched)/.43)
    var k=lerpf(fraction_from,fraction_to,u)
    var theta=lerpf(spin_from,spin_to,u)
    var boost=pulse((t-touched)/.5)
    var r=minf(p.x,p.y)*1.084
    var lit=Color("#ffca75") if now_energy<=max_energy else Color("#fffdca")
    var tint=VERMILION if now_energy<=max_energy else GOLD
    draw_circle(p,r*.974,Color("#140d17"),true,-1,true)
    bloom(p,r*1.63,tint,k*.47+boost*.36)
    arc(p,r*1.013,1.,0.,TAU,1.17,BRASS,.87)
    draw_set_transform(p,theta)
    if enamel:
        draw_texture_rect(enamel,Rect2(-Vector2.ONE*r,Vector2.ONE*2.*r),false,Color.WHITE.lerp(Color("#776472"),.67*(1.-k)))
    draw_set_transform(Vector2.ZERO)
    draw_circle(p,r*.416,Color("#250516"),true,-1,true)
    # Framed glass petals dim from the spent end; the energy display always
    # comes from the native label, including over-cap and zero-cost states.
    for j in 8:
        var a=-PI*.5+theta+j*PI*.25
        var q=p+dir(a)*r*.62
        var opacity=sat(k*8.-j)
        if opacity<1.:
            cut(q,a,r*.152,r*.102,fade(INK,.53*(1.-opacity)))
        var spark=opacity*(.54+.31*sin(t*2.7-j*.64)+boost*.64)
        bloom(q,16.,tint,spark)
        wink(q,4.3+boost*3.8,a,WHITE,spark*.94)
    var count=clampi(max_energy,1,16)
    for i in count:
        var angle=-PI*.5+TAU*i/count
        var length_one=TAU/count
        var y=clampf(k*count-i,0.,1.)
        arc(p,r*.984,1.,angle+.046,length_one-.092,2.8,STEEL,1.)
        if y>.001:arc(p,r*.984,1.,angle+.046,(length_one-.092)*y,2.15,lit,.91)
        var q=p+dir(angle)*r*.985
        cut(q,angle,5.,3.,fade(lit,.95))
    var head=-PI*.5+TAU*k
    var hand=p+dir(head)*r*.882
    cut(hand,head,r*.138,3.3,fade(GOLD,.97))
    wink(hand,8.+boost*7.,head,WHITE,.79+.16*sin(t*3.))
func foil_box(p:Vector2,hw:float,hh:float,r:float,c:Color):
    var shape=PackedVector2Array([p+Vector2(-hw-r,0.),p+Vector2(-hw,-hh),p+Vector2(-hw+27.,-hh),
     p+Vector2(-hw+31.,-hh+3.),p+Vector2(hw-31.,-hh+3.),p+Vector2(hw-27.,-hh),p+Vector2(hw,-hh),
     p+Vector2(hw+r,0.),p+Vector2(hw,hh),p+Vector2(hw-27.,hh),
     p+Vector2(hw-31.,hh-3.),p+Vector2(-hw+31.,hh-3.),p+Vector2(-hw+27.,hh),p+Vector2(-hw,hh)])
    draw_colored_polygon(shape,c)
func seal_button(p:Vector2):
    var age=elapsed-touched
    var k=pulse(age/.264)
    var active=1. if selected else 0.
    if is_instance_valid(plate_glow) and plate_glow.visible:
        active=maxf(active,plate_glow.modulate.a*.57)
    var enabled=true
    if is_instance_valid(plate_image):enabled=plate_image.modulate.r>.75
    var glass=GOLD if enabled else Color("#a59b96")
    var hue=CHERRY if enabled else Color("#322a36")
    var r=29.+k*2.
    var center=p+Vector2(-1,k*2.5)
    if active>.01 and enabled:bloom(center,187.,VERMILION,.53*active,.49)
    foil_box(center+Vector2(1,4),103.,40.,18.,Color("#190e16"))
    foil_box(center,104.,41.,19.,Color("#160a17"))
    foil_box(center,101.,39.,18.,BRASS)
    foil_box(center,100.,37.,17.,glass.darkened(.13))
    foil_box(center,99.,35.,17.,Color("#120b14"))
    foil_box(center,95.,32.,16.,hue)
    foil_box(center,91.,29.,14.,STEEL.lerp(hue,.28+.43*active))
    for i in [-1,1]:
        var a=center+Vector2(0,31.*i)
        draw_line(a+Vector2(-68.,0.),a+Vector2(68.,0.),fade(glass,.66),.99,true)
        draw_line(a+Vector2(-48.,-2.*i),a+Vector2(48.,-2.*i),fade(BRASS,.71),.62,true)
        cut(a,0.,14.,2.7,glass)
        cut(a,0.,9.,1.4,VERMILION if enabled else INK)
        var left=center+Vector2(-91,24*i)
        draw_line(left,left+Vector2(19.,0.),fade(glass,.74),1.,true)
        cut(left,.42*i,7.,2.52,glass)
        cut(left+Vector2(3.,-11.*i),1.61,5.,1.6,BRASS)
    var pin=center+Vector2(-102.,0.)
    cut(pin,0.,12.,8.,glass)
    cut(pin,0.,8.,5.,WINE)
    wink(pin,4.,.25,WHITE,.47+.38*active)
    var pos=center+Vector2(106.,.5+3.8*k)
    for i in [-1,1]:
        var end=pos+Vector2(i*13,43.)
        draw_colored_polygon(PackedVector2Array([pos+Vector2(i*4,15),end-Vector2(i*8,0.),end+Vector2(0.,-6.),end+Vector2(i*7.,0.),pos+Vector2(i*18.,12.)]),hue)
        draw_line(end+Vector2(i*6,0),pos+Vector2(i*16.,10.),fade(glass,.92),1.,true)
    draw_circle(pos+Vector2(1,2),r,INK,true,-1,true)
    if enamel:draw_texture_rect(enamel,Rect2(pos-Vector2.ONE*r,Vector2.ONE*r*2.),false,Color.WHITE if enabled else Color("#907e83"))
    var point=pos+Vector2(-15.,-18.)
    wink(point,3.4+active*5.7,-.37,GOLD,(.53+.3*sin(elapsed*2.71))*(1. if enabled else .18))
    if k>0.:arc(pos,r+18.*sat(age/.26),1.,0.,TAU,1.6,GOLD,k)
func thorn_frame(sz:Vector2):
    var w=sz.x
    if w<47. or sz.y<3.:return
    var line=GOLD if guard==0 else ICE
    var side_tint=VERMILION if health>.2 else Color("#ff846a")
    for i in [0,1]:
        var x0=0. if i==0 else w
        var sign_x=1. if i==0 else -1.
        var v=Vector2(x0,sz.y*.5)
        if i==0 and guard>0.:v.x+=21.
        for j in [-1.,1.]:
            var start=v+Vector2(1.*sign_x,.54*sz.y*j)
            var tip=Vector2(w*.5-j*sign_x*26.,start.y)
            draw_line(start,tip,fade(line,.69),1.12,true)
            var length_v=minf(58.,w*.23)
            var ctrl=start+Vector2(22.*sign_x,j*11.)
            thread(start+Vector2(sign_x*length_v,0.),ctrl,start,0.,1.,1.91,BRASS,.96)
            for u in range(4):
                var dirn=sign_x*(.31+j*(.54 if u%2==0 else -.39))
                var offset_x=5.+10.*u
                var o=start+Vector2(sign_x*offset_x,j*(2.+2.*sin(.91*u)))
                cut(o,dirn,5.8,1.69,fade(line if u%2 else side_tint,.79))
        if i>0 or guard==0.:
            draw_circle(v,8.1,STEEL,true,-1,true)
            blossom(v,8.1,-.34,1.,true)
func stamp(p:Vector2):
    var r=20.+1.3*cos(elapsed*2.67)
    var q=p+Vector2(0.,-3.)
    bloom(q,38.,WINE,.37)
    arc(q,r+2.,1.,elapsed*.5,TAU,1.6,BRASS,.98)
    var a=dir(elapsed*1.01)*r
    draw_circle(q+Vector2(.4,1.5),r,Color("#4f1919"),true,-1,true)
    if enamel:draw_texture_rect(enamel,Rect2(q-Vector2.ONE*r,Vector2.ONE*r*2.),false)
    wink(q+a,5.2,elapsed*.64,GOLD,.91)
    cut(q+Vector2(0,25.),PI*.5,7.,3.5,BRASS)
func brush():
    if route.size()<2:return
    var dark=Color("#67132b")
    for i in range(1,route.size()):
        var start=route[i-1]
        var finish=route[i]
        var d=start.direction_to(finish)
        var n=d.orthogonal()
        if start.distance_to(finish)<46.:continue
        var prev=start+d*23.
        var p=prev
        var q=finish-d*24.
        var ctrl=(p+q)*.5+n*minf(12.,.046*p.distance_to(q))*(1 if i%2 else -1)
        for j in range(1,23):
            var u=j/22.
            var end=blend(p,ctrl,q,u)
            draw_line(prev,end,fade(dark,.86),1.7+3.9*sin(PI*(.86*u+.12))*(1.1-u*.49),true)
            draw_line(prev+n*2.8,end+n*2.8,fade(BRASS,.61),.74,true)
            prev=end
        draw_circle(q,1.9,fade(dark,.87),true,-1,true)
        for j in 3:
            var s=q+d*(2.+j*1.64)+n*(3.-3.*j)
            draw_circle(s,.82,fade(dark,.64))

# Local target for the isolated card gallery. No gameplay node is involved.
func practice(p:Vector2):
    var k=pulse((elapsed-touched)/.38)
    var r=85.+3.*sin(elapsed*2.)-7.*k
    var a=elapsed*.154
    p.x+=k*14.
    bloom(p,209.,VERMILION,.25+.65*k)
    draw_circle(p,r,fade(INK,.79),true,-1,true)
    lattice(p,r,a,.76,BRASS.lerp(GOLD,k),8)
    arc(p,r+10.,1.,a,TAU,1.3,ROSE,.45)
    for j in 4:
        var axis=PI*.5*j
        cut(p+dir(axis)*(r+10.),axis,15.,4.,fade(GOLD,.81))
    blossom(p,30.+k*10.,-a,.92,true)
    wink(p,9.+22.*k,-a,GOLD,.67+k*.33)

