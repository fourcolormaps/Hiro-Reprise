shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D rig_weights_a : filter_linear, repeat_disable;
uniform sampler2D rig_weights_b : filter_linear, repeat_disable;
uniform vec2 canvas_origin = vec2(0.0);
uniform vec2 canvas_extent = vec2(6688.0,3764.0);
uniform vec2 paint_origin = vec2(0.0);
uniform vec2 paint_extent = vec2(6688.0,3764.0);
uniform vec4 flow_bounds = vec4(730.0,40.0,1460.0,520.0);
uniform float motion_kind = 0.0;
uniform vec4 posture = vec4(0.0);
uniform vec4 cloth = vec4(0.0);
uniform vec4 joints = vec4(1.0,0.0,1.0,0.0);
varying vec4 vertex_tint;

void vertex(){vertex_tint=COLOR;}

// Small angle rotations about the waist and neck (< 1 degree).
vec2 arc(vec2 radius, float angle) {
    return vec2(-radius.y,radius.x)*angle-0.5*angle*angle*radius;
}

vec2 body_flow(vec2 p){
    vec2 uv=(p+vec2(0.5))/vec2(1672.0,941.0);
    vec4 a=texture(rig_weights_a,uv);
    float chest=texture(rig_weights_b,uv).r;
    float spine=1.0-smoothstep(320.0,453.0,p.y);
    float arms=smoothstep(868.0,1062.0,p.x)*(1.0-smoothstep(1222.0,1309.0,p.x));
    // The back of the chair, belt, knees and supported elbow stay planted.
    // Shoulder motion decays along the outstretched arm to the palm.
    float left_hand=1.0-smoothstep(863.0,1050.0,p.x);
    vec2 trunk=posture.xy+arc(p-vec2(1120.0,452.0),posture.z);
    vec2 delta=trunk*spine*arms;
    delta+=vec2(0.30*posture.x,0.44*posture.y)*left_hand;
    // Carry the neck with the trunk. Keep the face and eyes rigid.
    float head=(1.0-smoothstep(269.0,307.0,p.y))*smoothstep(960.0,1042.0,p.x)*(1.0-smoothstep(1210.0,1260.0,p.x));
    delta+=head*arc(p-vec2(1137.0,294.0),posture.w);
    delta.y+=0.60*(cloth.x-cloth.w)*head;
    delta*=a.r;
    delta+=chest*cloth.x*vec2(0.43*clamp((p.x-1135.0)/85.0,-1.0,1.0),-0.36);
    delta.x+=cloth.z*a.g+cloth.y*(0.82*a.b-0.64*a.a);
    delta.y+=0.25*cloth.y*(a.b+a.a);
    return delta;
}

// Undo rigid parent rotation followed by child rotation in local space.
// Using the same lookup for the hand and the handle eliminates slip.
vec2 undo(vec2 p, vec2 hinge, vec2 rot){
    vec2 d=p-hinge;
    return hinge+vec2(rot.x*d.x+rot.y*d.y,-rot.y*d.x+rot.x*d.y);
}

// Center of the rounded front knee, just inside its bright contour.
// The source seam crosses the joint obliquely. It is NOT a second hinge.
// Use a single rigid inverse on the entire shin, including the proximal
// highlight. Taper only on the femur side of the actual bend.
const vec2 KNEE=vec2(886.0,378.0);
const vec2 ALONG=vec2(-0.714,0.700);
vec2 tibia(vec2 p){
    vec2 shin=undo(p,KNEE,joints.xy);
    float along=dot(shin-KNEE,ALONG);
    float into_thigh=smoothstep(881.0,910.0,shin.x);
    float socket=smoothstep(-35.0,-10.0,along)*(1.0-into_thigh);
    return mix(p,shin,socket);
}

vec2 lower_leg(vec2 p){
    const vec2 ankle=vec2(610.0,649.0);
    vec2 shin=tibia(p);
    float along=dot(shin-KNEE,ALONG);
    vec2 foot=undo(shin,ankle,joints.zw);
    return mix(shin,foot,smoothstep(308.0,365.0,along));
}

// The old plate contains a small overlap of the upper shin, ending
// just ABOVE the cushion. Move that overlap by the identical rotation.
// Keep the rear knee and the rest of the seat completely independent.
vec2 socket_plate(vec2 p){
    vec2 q=tibia(p);
    vec2 d=q-KNEE;
    float along=dot(d,ALONG);
    float across=dot(d,vec2(0.700,0.714));
    float overlap=(1.0-smoothstep(55.0,75.0,along))*smoothstep(-67.0,-47.0,across)*(1.0-smoothstep(10.0,20.0,across));
    return mix(p,q,overlap);
}

vec2 arm_and_grip(vec2 p,bool sleeve){
    vec2 forearm=undo(p,vec2(1340.0,330.0),joints.xy);
    vec2 hand=undo(forearm,vec2(1291.0,241.0),joints.zw);
    if(!sleeve) return hand;
    vec2 local=mix(hand,forearm,smoothstep(242.0,274.0,forearm.y));
    return mix(local,p,smoothstep(276.0,331.0,forearm.y));
}

void fragment(){
    vec2 p=(canvas_origin+UV*canvas_extent)*0.25-vec2(0.5);
    vec2 q=p;
    if(motion_kind<0.5){
        if(p.x>=flow_bounds.x&&p.y>=flow_bounds.y&&p.x<=flow_bounds.z&&p.y<=flow_bounds.w){
            vec2 source=p;
            if(p.x>775.0&&p.x<914.0&&p.y>302.0&&p.y<463.0) source=socket_plate(p);
            for(int i=0;i<3;i++){q=source-body_flow(q);}
        }
    }else if(motion_kind<1.5){
        q=lower_leg(p);
    }else{
        q=arm_and_grip(p,motion_kind<2.5);
    }
    vec2 uv=((q+vec2(0.5))*4.0-paint_origin)/paint_extent;
    vec4 paint=vec4(0.0);
    if(all(greaterThanEqual(uv,vec2(0.0)))&&all(lessThanEqual(uv,vec2(1.0))))paint=texture(TEXTURE,uv);
    // The crossed-leg matte includes a hairline reflection from the
    // planted knee. Only the plate owns that reflection. Decontaminate
    // the moving edge from a few texels inside its own shaded fabric.
    if(motion_kind>0.5 && motion_kind<1.5 && q.x>842.0 && q.x<890.0 && q.y>412.0 && q.y<469.0){
        float radius=length((q-vec2(889.0,465.0))*vec2(1.10,1.0));
        float rim=(1.0-smoothstep(44.0,48.0,radius))*(1.0-smoothstep(875.0,887.0,q.x))*(1.0-smoothstep(459.0,469.0,q.y));
        vec4 interior=textureLod(TEXTURE,uv-vec2(13.0,11.0)/paint_extent,1.25);
        if(interior.a>0.90){
            paint.rgb=mix(paint.rgb,min(paint.rgb,interior.rgb*paint.a*0.90),rim);
        }
    }
    // Lifting the shoe reveals a narrow join in the original hidden floor.
    // Continue the two adjacent floor colours across this join (background
    // only). Keep this in world space so the light cannot follow the foot.
    if(motion_kind<0.5 && p.y>584.0 && p.y<733.0 && p.x>457.0 && p.x<690.0){
        float floor_line=smoothstep(679.0,714.0,p.y);
        float edge_a=1214.0-p.y-17.0*floor_line;
        float edge_b=1264.0-p.y-5.0*floor_line;
        float u=(p.x-edge_a)/(edge_b-edge_a);
        if(u>0.0 && u<1.0){
            vec2 dim=vec2(1672.0,941.0);
            vec4 left=textureLod(TEXTURE,(vec2(edge_a,p.y)+0.5)/dim,1.5);
            vec4 right=textureLod(TEXTURE,(vec2(edge_b,p.y)+0.5)/dim,1.5);
            right=mix(left,right,smoothstep(617.0,643.0,p.y));
            float blend=smoothstep(584.0,611.0,p.y)*(1.0-smoothstep(710.0,733.0,p.y));
            blend*=smoothstep(0.0,0.23,u)*(1.0-smoothstep(0.79,1.0,u));
            paint=mix(paint,mix(left,right,u),blend);
        }
    }
    if(motion_kind<0.5 && (canvas_origin.x<-0.5 || canvas_origin.y<-0.5)){
        vec2 d=min(uv,1.0-uv);
        float edge=canvas_origin.x<-0.5?d.x:d.y;
        if(edge<0.044){
            vec2 light_uv=clamp(uv,vec2(0.026),vec2(0.974));
            vec3 room=textureLod(TEXTURE,light_uv,8.8).rgb;
            float falloff=smoothstep(-0.25,0.048,edge);
            vec3 ambient=mix(vec3(0.015,0.003,0.008),room,falloff*0.72);
            paint=mix(vec4(ambient,1.0),paint,smoothstep(0.0,0.044,edge));
        }
    }
    COLOR=paint*vec4(vertex_tint.rgb*vertex_tint.a,vertex_tint.a);
}
