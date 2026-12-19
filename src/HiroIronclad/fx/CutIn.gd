extends Node2D
# Single-purpose viewport overlay. No input, camera mutation, full-screen tint or gameplay clock.
var hero:Node2D
var family:String
var portrait:Texture2D
var rate:float
var clock:float=0.
var life:float
var opacity:float=0.
var paper:Vector2
var mag:float
const ROSE=Color("#ffa6b6")
const PEARL=Color("#ffefe5")
const RUBY=Color("#ff154e")
const GOLD=Color("#ffd488")
const INK=Color("#150c1c")
const HOT=Color("#ffeddf")
func configure(actor:Node2D,kind:String,image:Texture2D,speed:float):
    hero=actor
    family=kind
    portrait=image
    rate=speed
    life=.55 if kind=="attack" else .68 if kind=="skill" else .76
var extra_sparks:bool=true
func _ready():
    z_index=0
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    process_priority=24
    queue_redraw()
func _process(dt:float):
    advance(dt)
func advance(dt:float):
    clock+=dt*rate
    if clock>=life or not is_instance_valid(hero) or not hero.is_inside_tree():
        queue_free()
        return
    queue_redraw()
func col(c:Color,a:float=1.)->Color:
    return Color(c,clampf(opacity*a,0.,1.))
func unit(x:float)->float:return clampf(x,0.,1.)
func glide_out(t:float)->float:return 1.-pow(1.-unit(t),3.)
func shine(p:Vector2,r:float,a:float,hue:Color=PEARL):
    if r<.8:return
    var t=Vector2.from_angle(a)
    var l=t.orthogonal()
    for q in [1.,.46]:
        var x=t*r*q
        var y=l*r*.57*q
        var z=x*.103
        var w=y*.16
        var c=col(hue,.95 if q>.5 else 1.)
        draw_colored_polygon(PackedVector2Array([p-x,p-w,p+x,p+w]),c)
        draw_colored_polygon(PackedVector2Array([p-y,p-z,p+y,p+z]),c)
    draw_circle(p,r*.11,col(Color.WHITE))
func blade(p:Vector2,dir:Vector2,h:float,c:Color):
    if dir.length()<.5 or h<.05:return
    var n=dir.normalized().orthogonal()*h
    if h<1.2:
        draw_line(p-dir,p+dir,c,h,true)
        return
    draw_colored_polygon(PackedVector2Array([p-dir,p-n,p+dir,p+n]),c)
func pixel_scale()->Vector2:
    return Vector2(mag,mag*float(portrait.get_height())/float(portrait.get_width()))
func section(v:PackedVector2Array):
    var uv=PackedVector2Array()
    for p in v:uv.append(paper+p/pixel_scale())
    draw_polygon(v,PackedColorArray([col(Color.WHITE)]),uv,portrait)
func image_at(uv:Vector2)->Vector2:return (uv-paper)*pixel_scale()
func border(a:PackedVector2Array,c:Color,width:float):
    draw_polyline(a,c,width,true)
func _draw():
    if not portrait:return
    var t=unit(clock/life)
    opacity=smoothstep(0.,.126,t)*(1.-smoothstep(.72,1.,t))
    if opacity<.005:return
    # Place the panel below both HUD rows and left of the played card.
    var screen=get_viewport_rect().size
    var scale_ui=minf(screen.x/1920.,screen.y/1080.)
    var ratio=.689 if family=="attack" else .616 if family=="skill" else .606
    var px=284. if family=="attack" else 239. if family=="skill" else 222.
    var anchor=Vector2(px*scale_ui,maxf(252.*scale_ui,screen.y*.212))
    var viewport_to_item=get_global_transform_with_canvas().affine_inverse()
    var local=Transform2D(0.,Vector2.ONE*(scale_ui*ratio),0.,anchor)
    draw_set_transform_matrix(viewport_to_item*local)
    match family:
        "attack":attack_frame(t)
        "skill":skill_frame(t)
        "power":power_frame(t)
    draw_set_transform_matrix(Transform2D.IDENTITY)
func attack_frame(t:float):
    # Oblique wipe, parallel vermilion streaks, a tiny catchlight aligned with the new iris.
    var f=glide_out(t/.286)
    var bye=smoothstep(.742,1.,t)
    var l=-308.+bye*526.
    var r=-249.+f*557.
    var dir=Vector2(1.,-.057)
    var h=120.*(.41+.59*opacity)
    var dy=Vector2(-.22*h,h)
    var p=l*dir
    var q=r*dir
    var a=p-dy
    var b=q-dy
    var c=q+dy
    var d=p+dy
    var length=(r-l)*.5
    var over=Vector2.RIGHT*35.
    mag=696.+glide_out(t)*15.
    paper=Vector2(.492-.004*(1.-f)+.009*t,.452)
    draw_colored_polygon(PackedVector2Array([a-over,b+over*.64,c+over,d-over*.6]),col(INK,.95))
    section(PackedVector2Array([a,b,c,d]))
    for j in [-1,1]:
        var pos=(p+q)*.5+dy*j+Vector2(0,5.*j)
        blade(pos,dir*(length+42.),4.9,col(Color("#870b30")))
        blade(pos,dir*(length+47.),2.25,col(RUBY))
        blade(pos+Vector2(0,j*2.45),dir*(length+10.),.84,col(GOLD))
        var start=(q if j>0 else p)+Vector2(j*10.,0.)
        for i in 3:
            blade(start+Vector2(j*i*13.,0.),dy*1.03,5.-i,col(RUBY if i!=1 else HOT,.96-i*.2))
    var flash=sin(PI*unit((t-.135)/.52))
    if extra_sparks and f>.94 and flash>.012:
        var eye=image_at(Vector2(.27,.428))
        blade(eye,Vector2(42.,-9.)*flash,1.8,col(RUBY,.59))
        blade(eye,Vector2(19.,-4.)*flash,.95,col(HOT,.93))
        shine(eye,10.*flash,-.112,HOT)
    var chase=unit((t-.23)/.52)
    if chase>0. and chase<1.:
        var pos=image_at(Vector2(.492,.814).lerp(Vector2(.905,.39),chase))
        var lit=sin(PI*chase)
        blade(pos,Vector2(64.,-33.)*lit,3.3,col(HOT,.9))
        shine(pos,26.*lit,-.48)
    for i in 12:
        var x=fmod(i*37.73+t*569.,693.)-344.
        var u=unit((x+344.)/693.)
        blade(Vector2(x,(-1. if i%2==0 else 1.)*(123.+(i%5)*4.2)-x*.059),dir*(13.+i*2.)*sin(u*PI),1.18,col(GOLD if i%4==0 else RUBY,.77))
func bow(x:float)->float:
    return pow(maxf(0.,1.-pow(absf(x),4.)),.55)
func skill_frame(t:float):
    # The portrait itself is never squashed. A curved aperture opens vertically.
    var op=glide_out(t/.29)*(1.-smoothstep(.77,1.,t))
    var h=144.*(.1+.9*op)
    var w=307.+op*13.
    mag=679.+11.*glide_out(t)
    paper=Vector2(.515-.01*t,.465+.035*(1.-op)+.011*t)
    var top=PackedVector2Array()
    var bottom=PackedVector2Array()
    var lens=PackedVector2Array()
    for i in 65:
        var x=float(i)/32.-1.
        var y=bow(x)*h
        var p=Vector2(x*w,x*8.)
        top.append(p-Vector2(0,y))
        bottom.append(p+Vector2(0,y))
    lens.append_array(top)
    for j in range(63,0,-1):lens.append(bottom[j])
    draw_colored_polygon(lens,col(INK))
    section(lens)
    for line in [top,bottom]:
        border(line,col(Color("#4e1129")) ,6.)
        border(line,col(ROSE),2.35)
        border(line,col(PEARL),.85)
    for j in [-1,1]:
        var s=Vector2(j*w,8*j)
        var qs=PackedVector2Array()
        for i in 45:
            var u=float(i)/44.
            var x=float(j)*(1.-1.53*u)
            qs.append(Vector2(x*(w+27.),x*8.-j*(h+8.)*bow(x)-j*13.*sin(u*PI)))
        border(qs,col(ROSE,.79),1.2)
        var index=clampi(roundi(44.*unit((t-.115)/.71)),0,44)
        shine(qs[index],10.*sin(PI*float(index)/44.),t*.73)
        blade(s,Vector2(34.,1.4),3.4,col(ROSE))
        shine(s,13.*op,-.2)
    var petal=image_at(Vector2(.701,.425))
    var wave=unit((t-.17)/.72)
    if wave>0. and wave<1.:
        var a=sin(wave*PI)
        var r=23.+48.*glide_out(wave)
        draw_arc(petal,r,PI*.1+t*3.,PI*.1+t*3.+a*4.5,48,col(ROSE,.72*a),1.6,true)
        shine(petal+Vector2.from_angle(PI*.1+t*3.+a*4.5)*r,13.*a,t*1.3)
        shine(petal+Vector2(1,2),14.*a,-.2,Color("#ffdeea"))
        for j in [-1.,1.]:
            var keystone=petal+Vector2.from_angle(PI*.7*wave+j*1.59)*r
            var axis=Vector2.from_angle(-.67-.12*j)
            blade(keystone,axis*(18.*a),6.*a,col(RUBY,.78))
            blade(keystone,axis*(14.*a),3.*a,col(PEARL,.91))
    for i in 14:
        var u=fmod(i*.618+t,1.)
        var pos=Vector2(-295.+fmod(99.*i,576.)+38.*u,-(u-.5)*282.+sin(i*2.)*13.)
        if absf(pos.x)<98. and pos.y<31.:continue
        shine(pos,(2.5+float(i%4)*1.6)*sin(u*PI),.07*i+t*.4,ROSE)
func power_frame(t:float):
    # Seven facets of an aureole open from the middle, then fall away.
    var slide=glide_out(t/.32)
    var close=smoothstep(.76,1.,t)
    mag=641.+glide_out(t)*11.
    paper=Vector2(.5,.502-.012*t)
    var color=Color("#e5a553")
    var radius=151.*(.18+.82*slide)*(1.-.76*close)
    for i in range(2):
        var r=radius+5.+i*6.
        draw_arc(Vector2.ZERO,r,0.,TAU,112,col(color,.76),1.6,true)
        for j in 16:
            var dir=Vector2.from_angle(j*PI/8.+(-1 if i==0 else 1)*(.01+t)*.26)
            blade(dir*r,dir*(8.+5.*(j%2)),2.+i,col(GOLD,.79))
    for i in range(-3,4):
        var amp=glide_out((t-.044*abs(i))/.235)*(1.-smoothstep(.705+.021*abs(i),1.,t))
        if amp<.004:continue
        var x=i*86.
        var height=140.-absf(i)*10.
        var l=Vector2(x-43.2,0.)
        var r=Vector2(x+43.2,0.)
        var top=Vector2(x,(-height-17.)*amp)
        var down=Vector2(x,(height+17.)*amp)
        var up=Vector2(0,height*amp)
        var points=PackedVector2Array([l-up,top,r-up,r+up,down,l+up])
        draw_colored_polygon(points,col(Color("#231127")))
        section(points)
        for j in [-1,1]:
            var peak=top if j<0 else down
            var line=PackedVector2Array([l+up*j,peak,r+up*j])
            border(line,col(Color("#472337")) ,7.)
            border(line,col(color),3.3)
            border(line,col(Color("#fff0ba")),1.25)
            shine(peak,8.*amp,-PI*.5,GOLD)
            if abs(i)>1:
                var edge=r if i<0 else l
                draw_line(edge,edge+up*j,col(GOLD,.48),1.1,true)
        if abs(i)==3:
            var p=Vector2(i*100.5,0)
            blade(p,up*1.13,4.,col(GOLD))
            blade(p,Vector2.RIGHT*(32.*amp),6.,col(color))
            shine(p,21.*amp,-PI*.5)
    for i in 22:
        var u=fmod(float(i)*.5037+.87*t+.113*(i%4),1.)
        var p=Vector2((106.+fmod(float(i*37),206.))*(-1. if i%2 else 1.),(u-.5)*-280.)
        shine(p,sin(u*PI)*(4.+i%7),.38+u*.5,GOLD)
    var bright=sin(PI*unit((t-.25)/.54))
    for j in [-1.,1.]:
        var p=image_at(Vector2(.421,.332) if j<0. else Vector2(.515,.298))
        shine(p,8.*bright,-.21,Color("#ffedab"))
    var flare=unit((t-.27)/.57)
    if flare>0. and flare<1.:
        var palm=image_at(Vector2(.315,.69))
        var radius2=17.+38.*glide_out(flare)
        var a=sin(PI*flare)
        for j in 2:
            var start=PI*(j+flare*1.3)
            draw_arc(palm,radius2,start,start+PI*a*.74,30,col(GOLD,.95*a),2.,true)
            shine(palm+Vector2.from_angle(start+PI*a*.74)*radius2,12.*a,start,GOLD)

