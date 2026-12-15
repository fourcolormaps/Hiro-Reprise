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
func find_hands(partner:Node2D):
    saved_hand=bone(partner,"save")
    hand_back=bone(actor,"d_kneel_support")
func plan_reprise():
    length={"rp_fall":1.47,"rp_fall_shadow":1.47,"rp_rewind":1.61,"rp_reach":1.47,"rp_catch":1.48,
        "rp_gate":1.42,"rp_bell":1.25,"rp_gesture":1.45,"rp_win":2.18,"rp_garden":2.48,
        "rp_aura":0.,"rp_gaze":0.,"rp_bastion":0.}.get(scene,.87)
    if length<=0. or scene in ["rp_gesture","rp_fall","rp_fall_shadow"]:tempo=1.
    if scene=="rp_fuel":length=12.
    rose_head=bone(actor,"head")
    hem=bone(actor,"skirt_hem")
    eyes=bone(actor,"eye_attachment")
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
    if t<.16:point=offset(rose_head,-77.,-122.,point)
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
    if t>.75:hers=hers.lerp(offset(anchor2,-85.,-28.,Vector2(0.,-160.)),s01((t-.75)*4.))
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
    if t>.765:pin=offset(rose_head,-76.,-126.,pin)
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

