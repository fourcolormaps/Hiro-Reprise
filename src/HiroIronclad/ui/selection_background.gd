extends Control

const ART_SIZE=Vector2(6688,3764)
const CYCLE: float=14.0
var rig_version: String="seated_v4"
var screen: Control
var subview: SubViewport
var plane: Node2D
var backdrop: TextureRect
var parent_pose: Transform2D
var elapsed: float=0.0
var materials: Array[ShaderMaterial]=[]
var petals: Array[Sprite2D]=[]
var ready_for_review: bool=false
var petals_enabled: bool=true

func _ready() -> void:
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    # Let the character select postfix mount the pair first. Load the layered
    # throne only when this instance is the visible background (including fallback).
    set_process(false)
    visibility_changed.connect(on_visibility_changed)
    call_deferred("build_if_shown")

func build_if_shown() -> void:
    if plane!=null or not is_inside_tree() or is_queued_for_deletion() or not is_visible_in_tree():return
    # Dread places AnimatedBg directly in a SubViewport. Measure it in
    # that canvas, before the grayscale pass and the outer screen crop.
    var canvas := get_parent().get_parent()
    screen=canvas as Control
    subview=canvas as SubViewport
    plane=Node2D.new();plane.name="LayeredArtwork";add_child(plane)
    var config: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://HiroIronclad/ui/connected_layers.json"))
    var weights_a: Texture2D=load("res://HiroIronclad/ui/rig_weights_a.res")
    var weights_b: Texture2D=load("res://HiroIronclad/ui/rig_weights_b.res")
    var shader: Shader=load("res://HiroIronclad/ui/selection_motion.gdshader")
    var bounds: Array=config.flow_bounds
    for row in config.layers:
        var rect=TextureRect.new();rect.name=row.id;rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
        rect.position=Vector2(row.origin[0],row.origin[1]);rect.size=Vector2(row.extent[0],row.extent[1])
        rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        rect.texture=load("res://HiroIronclad/ui/"+str(row.id)+".res")
        rect.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        var mat=ShaderMaterial.new();mat.shader=shader
        mat.set_shader_parameter("rig_weights_a",weights_a);mat.set_shader_parameter("rig_weights_b",weights_b)
        mat.set_shader_parameter("canvas_origin",rect.position);mat.set_shader_parameter("canvas_extent",rect.size)
        mat.set_shader_parameter("paint_origin",Vector2(row.paint_origin[0],row.paint_origin[1]))
        mat.set_shader_parameter("paint_extent",Vector2(row.paint_extent[0],row.paint_extent[1]))
        mat.set_shader_parameter("flow_bounds",Vector4(bounds[0],bounds[1],bounds[2],bounds[3]))
        mat.set_shader_parameter("motion_kind",float(row.kind))
        rect.material=mat;materials.append(mat);plane.add_child(rect)
        if row.kind==0:
            backdrop=rect
    var petal_texture: Texture2D=load("res://HiroIronclad/ui/petal_hd.res")
    for i in range(8):
        var petal=Sprite2D.new();petal.name="SourcePetal"+str(i);petal.texture=petal_texture
        petal.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        plane.add_child(petal);petals.append(petal)
    if screen!=null:screen.resized.connect(fit_screen)
    if subview!=null:subview.size_changed.connect(fit_screen)
    get_parent().item_rect_changed.connect(fit_screen)
    fit_screen();call_deferred("fit_screen")
    set_process(true)
    set_demo_time(0.0);ready_for_review=true

func on_visibility_changed() -> void:
    if plane==null and is_visible_in_tree():call_deferred("build_if_shown")
    set_process(plane!=null and is_visible_in_tree())

func _process(delta: float) -> void:
    if is_visible_in_tree():
        # The game applies its own background zoom after some viewport
        # resizes. A transform-only change can occur after item_rect_changed.
        if not parent_pose.is_equal_approx(get_parent().get_transform()):
            fit_screen()
        set_demo_time(elapsed+delta)

func set_petals_visible(enabled: bool) -> void:
    petals_enabled=enabled
    for petal in petals:
        petal.visible=enabled

# The breathing curve has three slightly different lengths per loop.
# Ramp the shoulders up a little faster than they relax. The pause at
# the bottom lets the collar settle before the next inhalation.
func _breath(t: float) -> float:
    var a: float=TAU*t/CYCLE
    var phase: float=3.0*a+0.21*sin(a+0.25)+0.11*sin(2.0*a-0.65)+0.42
    phase+=0.28*(1.0-cos(phase))
    return (-cos(phase)*0.93+0.07*cos(phase*2.0))*(0.93+0.07*sin(a-0.3))

# C2 ease. No abrupt changes of speed or acceleration at the joins.
func _ease(v: float) -> float:
    var x: float=clampf(v,0.0,1.0)
    return x*x*x*(10.0+x*(-15.0+x*6.0))

func _gesture(t: float, start: float, crest: float, end: float) -> float:
    if t<start or t>end:
        return 0.0
    if t<crest:
        return _ease((t-start)/(crest-start))
    return _ease((end-t)/(end-crest))

# The dangling lower leg has its own cadence. Two releases with
# different impulses, free decay and a long rest in between.
func _swing(u: float, rise: float, period: float, decay: float, span: float) -> float:
    if u<=0.0 or u>=span:
        return 0.0
    var w: float=TAU/period
    var s: float=u-rise
    if s<0.0:
        # Deliberate lift, matched in position, speed and acceleration
        # to the damped free return from the top of the arc.
        var v: float=u/rise
        var k: float=0.5*rise*rise*(w*w+decay*decay)
        return _ease(v)-k*v*v*v*(1.0-v)*(1.0-v)
    return (cos(w*s)+decay*sin(w*s)/w)*exp(-decay*s)*_ease((span-u)/1.28)

func _leg(t: float) -> float:
    var u: float=fposmod(t-0.14,CYCLE)
    return 2.34*_swing(u,0.79,2.04,0.51,5.85)+1.83*_swing(u-7.62,0.88,2.23,0.56,5.83)

# Joint values in 1672x941 rig space. All art is sampled at native resolution.
# Angles here are degrees. The GPU receives radians and precalculated rotations.
func motion_sample(t: float) -> Dictionary:
    t=fposmod(t,CYCLE)
    var a: float=TAU*t/CYCLE
    var b: float=_breath(t)
    var lift: float=1.48*b
    var shift: float=0.36*sin(2.0*a-0.7)+0.25*b
    var roll: float=0.15*sin(a+0.55)+0.055*b
    var tilt: float=-0.62*roll+0.19*_breath(t-0.17)+0.31*sin(2.0*a-0.73)
    var hair: float=1.18*sin(2.0*a-0.90)+0.86*_breath(t-0.29)
    var tie: float=-0.66*sin(2.0*a-1.10)+0.67*_breath(t-0.22)
    var leg: float=_leg(t)
    var ankle: float=-0.32*_leg(t-0.17)+0.20*_gesture(t,7.68,8.14,8.79)
    # Slightly turn the wrist at the end of the forearm movement. Both
    # the handle and all fingers use this exact composite transform.
    var elbow: float=1.42*_gesture(t,4.12,5.42,6.98)-0.26*_gesture(t,6.21,7.06,7.93)
    elbow+=0.47*_gesture(t,10.47,11.70,13.41)
    var wrist: float=0.69*_gesture(t,4.40,5.70,7.13)-0.14*_gesture(t,6.49,7.24,8.23)
    wrist+=0.22*_gesture(t,10.77,11.91,13.67)
    return {"t":t,"lift":lift,"shift":shift,"roll":roll,"tilt":tilt,"hair":hair,"tie":tie,
        "breath":b,"leg":leg,"ankle":ankle,"elbow":elbow,"wrist":wrist}

func _joints(first: float, second: float) -> Vector4:
    var theta: float=deg_to_rad(first)
    var phi: float=deg_to_rad(second)
    return Vector4(cos(theta),sin(theta),cos(phi),sin(phi))

func set_demo_time(value: float) -> void:
    elapsed=fposmod(value,CYCLE)
    var m: Dictionary=motion_sample(elapsed)
    var torso:=Vector4(m.shift,-m.lift,deg_to_rad(m.roll),deg_to_rad(m.tilt))
    var cloth:=Vector4(m.breath,m.hair,m.tie,_breath(elapsed-0.17))
    var arm: Vector4=_joints(m.elbow,m.wrist)
    materials[0].set_shader_parameter("posture",torso)
    materials[0].set_shader_parameter("cloth",cloth)
    var leg: Vector4=_joints(m.leg,m.ankle)
    materials[0].set_shader_parameter("joints",leg)
    materials[1].set_shader_parameter("joints",leg)
    materials[2].set_shader_parameter("joints",arm)
    materials[3].set_shader_parameter("joints",arm)
    if not petals_enabled:
        return
    for i in range(petals.size()):
        var u: float=fposmod(elapsed/CYCLE+float(i)/8.0,1.0)
        var petal: Sprite2D=petals[i]
        var phi: float=u*TAU+float(i)*1.67
        var path:=Vector2(0.63+float(i%4)*0.125-u*0.15+0.021*sin(phi*1.7),-0.13+1.28*u+0.012*cos(phi*2.7))
        petal.position=ART_SIZE*path
        petal.rotation=sin(phi*1.4)*0.82+float(i)*0.56
        var span: float=0.25+float(i%3)*0.11
        petal.scale=Vector2(span,span*(0.77+0.23*sin(phi*3.4)))
        var fade: float=_ease(u*8.0)*_ease((1.0-u)*8.0)*smoothstep(0.445,0.50,path.x)
        # Soft distance falloff keeps the eyes, face and grasp unobstructed.
        fade*=smoothstep(0.92,1.48,((path-Vector2(0.68,0.22))/Vector2(0.062,0.130)).length())
        fade*=smoothstep(0.90,1.45,((path-Vector2(0.76,0.235))/Vector2(0.034,0.076)).length())
        petal.modulate=Color(1,1,1,0.50*fade)

func fit_screen() -> void:
    # A skin switch can detach this background before its queued layout pass.
    if not is_inside_tree() or is_queued_for_deletion():
        return
    var host := get_parent() as CanvasItem
    if not is_instance_valid(host) or not is_instance_valid(backdrop):
        return
    var bounds := Vector2.ZERO
    if is_instance_valid(subview):
        bounds=subview.get_visible_rect().size
    elif is_instance_valid(screen):
        bounds=screen.size
    if bounds.x<1.0 or bounds.y<1.0:
        return
    var transform_in_screen: Transform2D=host.get_transform()
    var zoom_parent: Vector2=transform_in_screen.get_scale()
    if minf(zoom_parent.x,zoom_parent.y)<0.0001:
        return
    parent_pose=transform_in_screen
    scale=Vector2.ONE/zoom_parent
    size=bounds
    position=transform_in_screen.affine_inverse().origin
    var cover: Vector2=size/ART_SIZE
    # Keep the source proportions. Never push the head or the grounded
    # shoe out of shot on an ultrawide, or cut off the hand in 4:3.
    var zoom: float=minf(maxf(cover.x,cover.y),minf(cover.x*1.1112,cover.y*1.038))
    plane.scale=Vector2.ONE*zoom
    plane.position=(size-ART_SIZE*zoom)*0.5
    # Only the unmoving backdrop can extend past the authored artwork.
    # Feather its edges into the ambient colour of the actual painting.
    var pad: Vector2=((size/zoom-ART_SIZE)*0.5).max(Vector2.ZERO)
    if pad.x<1.0:
        pad.x=0.0
    if pad.y<1.0:
        pad.y=0.0
    backdrop.position=-pad
    backdrop.size=ART_SIZE+pad*2.0
    materials[0].set_shader_parameter("canvas_origin",backdrop.position)
    materials[0].set_shader_parameter("canvas_extent",backdrop.size)

func _exit_tree() -> void:
    if is_instance_valid(subview) and subview.size_changed.is_connected(fit_screen):subview.size_changed.disconnect(fit_screen)
    if is_instance_valid(screen) and screen.resized.is_connected(fit_screen):screen.resized.disconnect(fit_screen)
    var parent=get_parent()
    if is_instance_valid(parent) and parent.item_rect_changed.is_connected(fit_screen):parent.item_rect_changed.disconnect(fit_screen)
