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

