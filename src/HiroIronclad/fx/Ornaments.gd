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

