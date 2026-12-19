extends Control
signal read_book
signal album
signal fold
signal style_sample(slot:Control,style:String)
var has_card_styles:bool=false
const STYLE_IDS=["Classic","Simple","Vanilla"]
const STYLE_NAMES=["完整版 · 典藏","简洁版 · 原框","游戏原版"]
const STYLE_NOTES=["希罗卡框与升级流光","希罗插画与原版卡框","原版插画与原版卡框"]
signal write_book(raw:String,kind:int)
const IVORY=Color("#fff0da")
const GOLD=Color("#ebc486")
const ROSE=Color("#ffa391")
const DUST=Color("#c7afb4")
const DARK=Color("#150f19")
const EDGE=Color("#684651")
const CABINET=Color("#201621")
const RED=Color("#82203d")
const MID=Color("#352231")
const TABS=["登场与谢幕","角色与反馈","卡牌动作","出牌特写","同行故事","卡面选择","界面与遗物","角色音乐","出牌特效"]
const MOTTO=["从第一眼相遇，到最后一片花落。","用花、钟和光影，读懂每一次状态变化。","保留打出原牌的节奏，动作随实际结果变化。","左上角的三种画面可以单独开关。","两个人在火光中一点点靠近。","切换整套铁甲战士卡面。使用皮肤切换器时，其他角色皮肤保留自己的卡图。","保留原有读数和按键，只换上新的外观。","《如果再来一次》  ·  同一段旋律的三种编曲。","可为三类牌分别开关光效。更改任一选项，即可在预设基础上自定义。"]
const OPTIONS=[
[
["EnablePrologue","战斗开场","普通与首领开场的总开关"],
["EnableBossEntrance","首领开场","三幕分别使用不同的迎战姿势"],
["EnableIdleGestures","待机小动作","听风、整理发饰与短暂休憩"],
["EnableWitchRegalia","魔女形态细节","随装饰粒子开启，点亮眼睛与服饰"],
["EnableLastFlower","最后的花","力竭时跪下，花饰随之落地"],
["EnableRecall","死亡回溯","真正复活时，艾玛伸手拉住希罗"],
["EnableCurtainCall","战斗谢幕","战斗结束时的收势总开关"],
["EnableBossFinish","首领终结","最后一击留下短暂的斩光"],
["EnablePerfectVictory","无伤胜利","整场未失去生命时，艾玛跑向希罗"],
["EnableEmaEffects","艾玛的战斗演出","回溯、胜利、红伞与白樱"]
],[
["EnableGuardAndHurt","格挡与受击","举盾、挡下、碎盾与受伤"],
["EnableHealingBloom","恢复生命","获得实际治疗时，花瓣聚拢"],
["EnableImpactAccents","受击光效","受击、格挡与破防时的额外光影"],
["EnableAmbientEffects","装饰粒子","待机花瓣、魔女光晕与场景飘落物"],
["EnableFlashes","闪光点缀","出手、特写与演出中的亮星和眼部闪光"],
["MaxAmbientPetals","环境花瓣","待机时的数量上限",1,8,1],
["s0","力量 · 初醒","第一档力量门槛",1,997,1],
["s1","力量 · 盛放","第二档力量门槛",2,998,1],
["s2","力量 · 加冕","第三档力量门槛",3,999,1]
],[
["EnableSignatureMoves","卡牌动作总开关","统一控制所有卡牌的专属动作。关闭后保留基础动作，暂停相关光效。"],
["EnableSkillMoves","技能牌动作","技能牌专属动作与姿势"],
["EnablePowerMoves","能力牌动作","能力牌专属动作与姿势"]
],[
["EnableCutIns","出牌特写","左上角所有特写的总开关"],
["EnableFastCutIns","快速模式特写","瞬间模式仍会跳过特写"],
["EnableAttackCutIns","攻击 · 斩击","黑红绽裂，剑光掠过"],
["EnableSkillCutIns","技能 · 守护","闭目托起玫瑰花窗"],
["EnablePowerCutIns","能力 · 魔环","伸手唤醒猩红魔环"],
["CutInCooldownMs","特写间隔","单位为毫秒",0,60000,100]
],[
["EnableEmaScenes","同行场景","单人商店与营火中的艾玛"],
["EnableJourney","跨章节同行","隔火相望，逐渐靠近，最后并肩"],
["EnableCampGestures","营火随机互动","递茶、簪花或安静地依偎"],
["EnableDuoSelect","双人选人画面","下次选择角色时更新"],
["EnableHomecoming","通关插画","胜利结算的总开关"],
["EnablePromiseEnding","约定之后","本局经历过一次真正的复活"],
["EnableRainEnding","如果再来一次","在雨中的倒影里再见一面"]
],[
["EnableEmaCardArt","双人画总开关","仅适用于完整版卡图"],
["@TANK","肉盾","为她撑起一把伞"],
["@TWIN_STRIKE","双重打击","两道剑光相向而过"],
["@NOT_YET","时候未到","断裂的钟面，重新相握的手"],
["@DARK_EMBRACE","黑暗之拥","在黑暗里拥抱彼此"]
],[
["EnableRainMenu","主菜单 · 雨夜","关闭后恢复游戏原版主菜单"],
["EnableEnergyClock","玫瑰钟盘","能量变化时，花窗依次亮起"],
["EnableSealButton","结束回合","红黑金属与玫瑰封蜡"],
["EnableRoseRoute","地图笔迹","沿走过的路画线，印章标记当前位置"],
["EnableCrystalHealth","生命与格挡","蔷薇藤边框与水晶护盾"],
["EnableBloomRelic","燃烧之血","红花与白樱组成的火焰胸针"],
["EnableWarriorRelics","战士遗物","其余战士专属遗物及黑暗之血"]
],[
["EnableScore","战斗主题曲","仅在单人希罗战斗中接管配乐"],
["MusicVolume","主题曲音量","同时遵循游戏内音量",0,100,1],
["EnableScoreBoss","首领战变奏","低弦与战鼓，关闭后使用普通版"],
["EnableScoreWitch","魔女变奏","管风琴和晶铃，随变身接入"]
],[
["EnableAttackEffects","攻击牌特效","剑弧、蓄势、逐段命中与灰烬聚拢"],
["EnableSkillEffects","技能牌特效","护身、弃牌、消耗与抽牌的专属光影"],
["EnablePowerEffects","能力牌特效","能力施放时的光效和相关联动"],
["EnableAfterimages","攻击残影","重击时跟随希罗的短暂身影"],
["EnablePowerResponses","能力联动","能力触发时的额外回应，如消耗与抽牌"],
["EnablePersistentPowers","能力常驻光效","壁垒、斗篷等随实际能力保留至战斗结束"],
["EffectTier","装饰强度","0 至 3 档，影响光影层次",0,3,1]
]]
const PROFILES=["完整模式","精简模式","极简模式"]
const PROFILE_CODES=["Full","Reduced","Minimal"]
const NAV=[8,2,3,1,0,4,5,6,7]
var flush_timer:Timer
var pending:bool=false
var bad_write:bool=false
func book_saved():
    pending=false
    bad_write=false
    if is_instance_valid(line_note):
        line_note.text="已保存  ·  "+current_hint()
        line_note.add_theme_color_override("font_color",DUST)
func flush_book():
    if mode!="book" or not pending or bad_write:return
    flush_timer.stop()
    write_book.emit(JSON.stringify(draft),-1)
func edit(keep:String):
    draft.PresentationMode="Custom"
    pending=true
    bad_write=false
    flush_timer.start()
    redraw_page(keep)
func leave_page():
    if mode=="book":
        if bad_write:
            pending=false
        else:
            flush_book()
            if bad_write:return
    fold.emit()
func _exit_tree():
    flush_book()
func current_hint()->String:
    if group==0:return "下次触发时生效。关闭特殊演出仍保留基础动作。"
    if group==2:return "动作改动在下一场战斗完全生效。基础骨骼始终保留。"
    if group==3:return "特写还需开启相应的出牌特效，瞬间模式跳过。"
    if group==4:return "同行与插画在下一次进入相应场景时更新。"
    if group==5:return "即时切换，保留各张双人画的偏好。" if has_card_styles else "需要同时启用希罗卡牌模组 HiroCards。"
    if group==6:return "主菜单与战斗界面即时切换。遗物下次载入时更新。"
    if group==7:return "战斗配乐即时更新，并遵循游戏的音量设置。"
    if group==8:return "出牌光效随对应动作生效。关闭后保留角色动作。"
    return "角色反馈即时更新，力量档位只影响花瓣数量。"

var textface:SystemFont
var heavy:SystemFont
var mode:String=""
var draft:Dictionary={}
var group:int=8
var shell:Control
var contents:Control
var line_note:Label
var art:Texture2D
var confirm:bool=false
var has_focus:bool=false
var last:Control
func _ready():
    textface=SystemFont.new()
    textface.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei","Arial"])
    heavy=SystemFont.new()
    heavy.font_names=textface.font_names
    heavy.font_weight=700
    set_process_input(false)
    set_process(false)
func pane(c:Color,edge:Color=Color.TRANSPARENT,r:int=8,w:int=1,shade:int=0)->StyleBoxFlat:
    var s=StyleBoxFlat.new()
    s.bg_color=c
    s.set_corner_radius_all(r)
    s.set_border_width_all(w)
    s.border_color=edge
    s.anti_aliasing=true
    if shade:
        s.shadow_color=Color(0,0,0,.55)
        s.shadow_size=shade
        s.shadow_offset=Vector2(0,5)
    return s
func place(parent:Node,n:Control,x:float,y:float,w:float,h:float):
    parent.add_child(n)
    n.position=Vector2(x,y)
    n.size=Vector2(w,h)
    n.mouse_filter=Control.MOUSE_FILTER_IGNORE
func plate(parent:Node,x:float,y:float,w:float,h:float,c:Color,edge:Color=Color.TRANSPARENT,r:int=8,shade:int=0)->Panel:
    var box=Panel.new()
    place(parent,box,x,y,w,h)
    box.add_theme_stylebox_override("panel",pane(c,edge,r,1,shade))
    return box
func caption(parent:Node,txt:String,x:float,y:float,w:float,h:float,sz:int,c:Color,bold:bool=false,align:int=0)->Label:
    var l=Label.new()
    l.add_theme_font_override("font",heavy if bold else textface)
    l.add_theme_font_size_override("font_size",sz)
    l.add_theme_color_override("font_color",c)
    l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    l.horizontal_alignment=align
    l.clip_text=true
    l.text=txt
    place(parent,l,x,y,w,h)
    return l
func button(parent:Node,key:String,txt:String,x:float,y:float,w:float,h:float,sz:int,tinted:bool,act:Callable)->Button:
    var b=Button.new()
    b.name=key
    b.add_theme_font_override("font",heavy if tinted else textface)
    b.add_theme_font_size_override("font_size",sz)
    b.add_theme_color_override("font_color",IVORY if tinted else GOLD)
    b.add_theme_color_override("font_hover_color",Color.WHITE)
    b.add_theme_color_override("font_pressed_color",GOLD)
    b.add_theme_color_override("font_focus_color",Color.WHITE)
    b.add_theme_stylebox_override("normal",pane(RED if tinted else MID,Color("#dc9064") if tinted else EDGE))
    b.add_theme_stylebox_override("hover",pane(Color("#8e3046") if tinted else Color("#523347"),GOLD))
    b.add_theme_stylebox_override("pressed",pane(Color("#501b30"),IVORY))
    b.add_theme_stylebox_override("focus",pane(Color.TRANSPARENT,GOLD,8,2))
    b.text=txt
    b.pressed.connect(act)
    place(parent,b,x,y,w,h)
    b.mouse_filter=Control.MOUSE_FILTER_STOP
    b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    return b
func bookmark(gate:Control,pause:bool,icon:Texture2D):
    mode="entry"
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    var b=button(self,"HiroSettings","      希罗演出设置",0,0,251,61,24,false,func():read_book.emit())
    b.add_theme_stylebox_override("normal",pane(Color("#1b111df0"),Color("#ac7856"),12,2,5))
    b.add_theme_stylebox_override("hover",pane(Color("#62223c"),GOLD,12,2,6))
    var extra=button(self,"HiroGallery","演出册",262,0,133,61,23,false,func():album.emit())
    extra.add_theme_stylebox_override("normal",pane(Color("#1b111df0"),Color("#ac7856"),12,2,5))
    extra.add_theme_stylebox_override("hover",pane(Color("#62223c"),GOLD,12,2,6))
    if icon:
        var p=TextureRect.new()
        p.texture=icon
        p.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        p.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        p.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        place(b,p,12,5,50,49)
    var reflow=func():
        var box=get_parent().size
        if box.x<720 or box.y<500:box=get_viewport_rect().size
        size=Vector2(395,61)
        position=Vector2(box.x-432,187) if pause else Vector2(39,box.y-109)
        visible=gate.visible
    reflow.call()
    gate.visibility_changed.connect(reflow)
    get_parent().resized.connect(reflow)
func mod_entry(info:Control):
    mode="mod"
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    size=Vector2(264,57)
    var slot=button(self,"OpenVisuals","希罗演出设置",0,0,264,57,24,true,func():read_book.emit())
    slot.tooltip_text="出牌特效、角色动作、卡面与音乐"
    var bounds:Control=get_parent()
    var reflow=func():
        position=Vector2(info.position.x,bounds.size.y-66)
    reflow.call()
    bounds.resized.connect(reflow)
func _input(e:InputEvent):
    if e is InputEventKey and e.pressed:
        if e.keycode==KEY_ESCAPE:
            get_viewport().set_input_as_handled()
            if not e.echo:
                if full:shrink()
                else:leave_page()
        elif e.keycode not in [KEY_TAB,KEY_ENTER,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_KP_ENTER]:
            get_viewport().set_input_as_handled()
    elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_B:
        get_viewport().set_input_as_handled()
        leave_page()
func fit():
    var dim=get_viewport_rect().size
    var s=minf(1.08,minf(dim.x/1600.,dim.y/1000.))
    if shell:
        shell.scale=Vector2.ONE*s
        shell.position=((dim-shell.size*s)*.5).round()
func prepare():
    mouse_filter=Control.MOUSE_FILTER_STOP
    var scrim=ColorRect.new()
    scrim.color=Color(.03,.013,.044,.78)
    add_child(scrim)
    scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scrim.mouse_filter=Control.MOUSE_FILTER_STOP
    set_process_input(true)
    shell=plate(self,0,0,1496,908,DARK,Color("#ae765b"),21,35)
    shell.name="Body"
    fit()
    resized.connect(fit)
func show_book(raw:String,cover:Texture2D):
    mode="book"
    flush_timer=Timer.new()
    flush_timer.wait_time=.22
    flush_timer.one_shot=true
    flush_timer.ignore_time_scale=true
    add_child(flush_timer)
    flush_timer.timeout.connect(flush_book)
    art=cover
    prepare()
    assign_draft(raw,"")
func assign_draft(raw:String,msg:String):
    pending=false
    bad_write=false
    flush_timer.stop()
    draft=JSON.parse_string(raw)
    for k in ["PresentationVersion","MusicVolume","MaxAmbientPetals","EffectTier","CutInCooldownMs"]:draft[k]=int(draft[k])
    for i in 3:draft.StrengthThresholds[i]=int(draft.StrengthThresholds[i])
    redraw_page()
    if msg!="":line_note.text=msg
func warn_user(msg:String):
    bad_write=true
    line_note.text=msg+"。再次关闭将放弃未保存项。"
    line_note.add_theme_color_override("font_color",ROSE)

func tap_tab(n:int):
    group=n
    redraw_page("Tab"+str(n))
func commit(value:int):
    flush_timer.stop()
    write_book.emit(JSON.stringify(draft),value)
func redraw_page(keep:String=""):
    confirm=false
    if is_instance_valid(contents):
        shell.remove_child(contents)
        contents.queue_free()
    contents=Control.new()
    contents.name="Spread"
    place(shell,contents,0,0,1496,908)
    var p=contents
    plate(p,16,16,316,876,CABINET,Color("#442634"),15)
    if art:
        var corner=TextureRect.new()
        var clip=AtlasTexture.new()
        clip.atlas=art
        var dims=art.get_size()
        clip.region=Rect2(dims*Vector2(.50,.08),dims*Vector2(.50,.54))
        corner.texture=clip
        corner.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        corner.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
        corner.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        place(p,corner,24,24,300,174)
        plate(p,24,156,300,42,Color("#160e19db"),Color.TRANSPARENT,0)
    else:
        plate(p,25,24,298,120,Color("#301724"),EDGE,9)
        caption(p,"如果再来一次",26,41,294,56,30,GOLD,true,1)
        caption(p,"H I R O     /     R E P R I S E",26,97,294,29,15,DUST,false,1)
    caption(p,"二阶堂希罗    /    演出设置",24,157,300,39,19,IVORY,true,1)
    for order in NAV.size():
        var i:int=NAV[order]
        var txt="0"+str(order+1)+"    "+TABS[i]
        var b=button(p,"Tab"+str(i),txt,35,209+order*66,278,57,23,i==group,tap_tab.bind(i))
        if i!=group:
            b.add_theme_stylebox_override("normal",pane(Color.TRANSPARENT))
            b.add_theme_color_override("font_color",DUST)
    plate(p,52,815,244,1,EDGE)
    caption(p,"四色地图和GPT-6.3 Astra",23,819,302,30,18,GOLD,true,1)
    caption(p,"非官方同人作品  ·  AI利用  ·  v2.0.0",19,850,310,30,16,DUST,false,1)
    caption(p,TABS[group],373,34,600,58,37,IVORY,true)
    caption(p,MOTTO[group],374,95,1040,34,20,DUST)
    var current=PROFILE_CODES.find(draft.get("PresentationMode","Custom"))
    var label="自定义模式" if current<0 else PROFILES[current]
    var status=caption(p,label,1119,37,238,49,21,GOLD,true,2)
    status.name="CurrentMode"
    button(p,"Cancel","×",1395,36,55,51,29,false,leave_page)
    if group==5:
        card_styles(p)
    else:
        plate(p,370,152,1080,87,CABINET,EDGE,10)
        caption(p,"表现预设",395,164,153,62,23,GOLD,true)
        for i in PROFILES.size():
            var pick=button(p,"Profile"+str(i),PROFILES[i],559+294*i,166,277,58,22,current==i,commit.bind(i))
            pick.tooltip_text=["完整卡图、全部特效、同行和音乐","简洁卡图、重要演出、主菜单与音乐","简洁卡图、角色立绘和基础动作"][i]
        var items=OPTIONS[group]
        if group==2:
            setting(p,items[0],370,261,false,1080)
            for i in [1,2]:
                setting(p,items[i],370+(i-1)*550,367,not option_active(items[i][0]))
        else:
            for i in items.size():setting(p,items[i],370+(i%2)*550,261+floori(i/2.)*106,not option_active(items[i][0]))
    if group==7:
        var c=plate(p,370,493,1080,214,Color("#271621"),EDGE,10)
        caption(c,"I     第一声钟响",28,18,390,49,23,GOLD,true)
        caption(c,"II    最后的审判",385,18,350,49,23,GOLD,true)
        caption(c,"III    逆行的玫瑰",730,18,336,49,23,GOLD,true)
        caption(c,"普通战   /   钢琴与竖琴",29,68,363,34,20,IVORY)
        caption(c,"首领战   /   低弦与战鼓",386,68,340,34,20,IVORY)
        caption(c,"魔女形态   /   管风琴与晶铃",731,68,330,34,20,IVORY)
        plate(c,28,125,1021,1,EDGE)
        caption(c,"每首 96 秒。变身时从同一乐句接入，离开战斗后恢复原配乐。",29,139,1021,55,21,DUST)
    plate(p,370,801,1080,1,EDGE)
    var hint="自动保存  ·  "+current_hint()
    if pending:hint="正在保存…"
    if bad_write:hint="未能保存。请检查目录写入权限。"
    line_note=caption(p,hint,370,815,683,64,18,DUST)
    line_note.name="SaveStatus"
    button(p,"Default","恢复默认",1072,820,161,58,21,false,func():
        if confirm:commit(5)
        else:
            confirm=true
            line_note.text="再按一次恢复完整模式，并重置音量、卡面和力量档位。")
    button(p,"Save","完成",1254,820,196,58,22,true,leave_page)
    if keep!="":
        var same=p.find_child(keep,true,false)
        if same and same is Control:same.grab_focus()
func pick_style(i:int):
    if draft.CardArtStyle==STYLE_IDS[i]:return
    draft.CardArtStyle=STYLE_IDS[i]
    edit("Style"+STYLE_IDS[i])

func card_styles(p:Control):
    var selected=str(draft.get("CardArtStyle","Simple"))
    for i in 3:
        var style_id:String=STYLE_IDS[i]
        var on:bool=selected==style_id
        var b=button(p,"Style"+style_id,"",370+366*i,148,348,293,22,on,pick_style.bind(i))
        b.disabled=not has_card_styles
        b.tooltip_text=STYLE_NAMES[i]+"  ·  "+STYLE_NOTES[i]
        b.set_meta("selected",on)
        b.add_theme_stylebox_override("normal",pane(Color("#391b29") if on else CABINET,GOLD if on else EDGE,12,2 if on else 1))
        b.add_theme_stylebox_override("hover",pane(Color("#46202e") if on else MID,GOLD,12,2))
        b.add_theme_stylebox_override("focus",pane(Color.TRANSPARENT,IVORY,12,2))
        b.add_theme_stylebox_override("disabled",pane(CABINET,EDGE,12))
        if on:
            plate(b,258,14,76,30,Color("#85304a"),Color("#c98278"),14)
            caption(b,"已选",258,13,76,31,16,IVORY,true,1)
        var slot=Control.new()
        slot.name="Sample"+style_id
        place(b,slot,86,6,176,209)
        if has_card_styles:style_sample.emit(slot,style_id)
        else:caption(b,"需启用 HiroCards",16,75,316,55,20,DUST,false,1)
        caption(b,STYLE_NAMES[i],12,214,324,35,24,GOLD if on else IVORY,true,1)
        caption(b,STYLE_NOTES[i],12,252,324,28,18,DUST,false,1)
    var classic:bool=selected=="Classic" and has_card_styles
    var items=OPTIONS[5]
    var intro=plate(p,370,461,530,94,Color("#271621"),EDGE,10)
    caption(intro,"典藏双人异画",20,9,473,38,23,GOLD,true)
    var info="开启后，勾选的牌会换成希罗与艾玛的插画。" if classic else "选「完整版」后可调整，原有选择会保留。"
    caption(intro,info,20,49,502,32,17,DUST)
    for i in items.size():
        var j=i+1
        var dim:bool=not classic or (i>0 and not bool(draft.EnableEmaCardArt))
        setting(p,items[i],370+(j%2)*550,461+floori(j/2.)*106,dim)

func toggle(k:String,key:String):
    if k.begins_with("@"):
        var card=k.substr(1)
        if card in draft.KeepSoloArt:draft.KeepSoloArt.erase(card)
        else:draft.KeepSoloArt.append(card)
    else:draft[k]=not bool(draft[k])
    edit(key)
func change(k:String,d:int,lo:int,hi:int,key:String):
    if k in ["s0","s1","s2"]:
        var idx=int(k.substr(1))
        var a=draft.StrengthThresholds
        if idx>0:lo=maxi(lo,a[idx-1]+1)
        if idx<2:hi=mini(hi,a[idx+1]-1)
        a[idx]=clampi(int(a[idx])+d,lo,hi)
    else:draft[k]=clampi(int(draft[k])+d,lo,hi)
    edit(key)
func option_active(k:String)->bool:
    var actions=bool(draft.EnableSignatureMoves)
    var attack=actions and bool(draft.EnableAttackEffects)
    var skill=actions and bool(draft.EnableSkillMoves) and bool(draft.EnableSkillEffects)
    var power=actions and bool(draft.EnablePowerMoves) and bool(draft.EnablePowerEffects)
    var panels=bool(draft.EnableCutIns)
    match k:
        "EnableAttackEffects","EnableSkillMoves","EnablePowerMoves":return actions
        "EnableSkillEffects":return actions and bool(draft.EnableSkillMoves)
        "EnablePowerEffects":return actions and bool(draft.EnablePowerMoves)
        "EnablePowerResponses","EnablePersistentPowers":return power
        "EnableAfterimages":return attack
        "EnableImpactAccents":return bool(draft.EnableGuardAndHurt)
        "MaxAmbientPetals","EnableWitchRegalia":return bool(draft.EnableAmbientEffects)
        "s0","s1","s2":return bool(draft.EnableAmbientEffects)
        "EnableBossEntrance":return bool(draft.EnablePrologue)
        "EnableBossFinish","EnablePerfectVictory":return bool(draft.EnableCurtainCall)
        "EnableJourney","EnableCampGestures":return bool(draft.EnableEmaScenes)
        "EnablePromiseEnding":return bool(draft.EnableHomecoming)
        "EnableScoreWitch","EnableScoreBoss","MusicVolume":return bool(draft.EnableScore)
        "EnableAttackCutIns":return panels and attack
        "EnableSkillCutIns":return panels and skill
        "EnablePowerCutIns":return panels and power
        "EnableFastCutIns","CutInCooldownMs":return panels and (attack or skill or power)
    return true
func setting(p:Control,desc:Array,x:int,y:int,locked:bool=false,width:int=530):
    var k=desc[0]
    var r=plate(p,x,y,width,94,CABINET,Color("#462f3d"),10)
    var namekey="Set"+k.replace("@","Solo_")
    var many=desc.size()>3
    caption(r,desc[1],19,10,315,37,23,IVORY,true)
    caption(r,desc[2],20,49,315 if many else width-122,33,17,DUST)
    if many:
        var val=draft.StrengthThresholds[int(k.substr(1))] if k in ["s0","s1","s2"] else draft[k]
        var value=str(int(val))+("%" if k=="MusicVolume" else "")
        caption(r,value,375,20,85,54,22,GOLD,true,1)
        for n in [-1,1]:
            var id2=namekey+("Less" if n<0 else "More")
            var b=button(r,id2,"−" if n<0 else "+",326 if n<0 else 462,23,49,48,25,false,
                change.bind(k,n*desc[5],desc[3],desc[4],id2))
            b.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
            b.disabled=locked
        if locked:r.modulate=Color(1,1,1,.59)
    else:
        var on=not (k.substr(1) in draft.KeepSoloArt) if k.begins_with("@") else bool(draft[k])
        var ctrl=button(r,namekey,"开" if on else "关",width-92,24,72,46,20,on,toggle.bind(k,namekey))
        ctrl.add_theme_stylebox_override("normal",pane(RED if on else Color("#2c2531"),Color("#df9d7f") if on else EDGE,21))
        ctrl.add_theme_stylebox_override("hover",pane(Color("#61324a"),GOLD,21))
        ctrl.add_theme_stylebox_override("focus",pane(Color.TRANSPARENT,GOLD,21,2))
        ctrl.add_theme_color_override("font_color",IVORY if on else DUST)
        ctrl.set_meta("enabled",on)
        if locked:
            ctrl.disabled=true
            ctrl.text="—"
            ctrl.tooltip_text="请先启用相应的上级选项"
            ctrl.mouse_default_cursor_shape=Control.CURSOR_ARROW
            ctrl.add_theme_stylebox_override("disabled",pane(MID,EDGE,21))
            ctrl.add_theme_color_override("font_disabled_color",DUST)
            r.modulate=Color(1,1,1,.56)


# An isolated gallery driven by the same exported Spine tracks as combat.
signal cue(key:String,stage:Control,speed:float)
const CHOICES=[
    [["recall","死亡回溯","艾玛伸手接住希罗，散落的花瓣在逆行的钟声中回到发间。"],
     ["fall","最后一朵花","力竭、撑剑、跪下。最后一片花落在手边。"],
     ["listen","听风","静下来，听一听远处的声音。"],
     ["ribbon","理花","确认发饰还在原来的地方。"],
     ["exhale","垂眸","战斗中的片刻休息。"],
     ["witch","魔女形态","新的角饰、眼神、裙摆与常驻光影。"]],
    [["gate1","首幕迎战","第一次踏到首领面前。"],
     ["gate2","第二幕迎战","比上一次更近一步。"],
     ["gate3","第三幕迎战","这一回，她有想要守护的人。"],
     ["final","首领终结","致命一击与终结收势。实战中斩光会落在首领身上。"],
     ["perfect","无伤胜利","未曾失去生命的胜利。艾玛跑了过来。"]],
    [["tea","一杯热茶","第三幕的火光前，她们分享杯子里最后一点暖意。"],
     ["petal","簪花","艾玛伸手替希罗把一朵白樱别在鬓边。"],
     ["doze","靠一会儿","直到她在身边睡着。"],
     ["relics","九枚遗物","燃烧之血、它的升级形态和战士专属遗物。"]],
    [["duo","双人选人画","关闭双人选人画面，就能切回希罗的王座。"],
     ["menu","雨夜主页","红伞下的城，远处的钟。"],
     ["home","雨停以后","普通通关时的画面。"],
     ["promise","约定之后","这场旅途里至少经历过一次复活，之后获胜。"],
     ["rain","如果再来一次","钟楼的最后一秒。她还留在水面的倒影里。"]],
    [["music","第一声钟响","普通战  /  钢琴与竖琴。切换编曲会从当前乐句接入。"],
     ["judgment","最后的审判","首领战  /  低弦与战鼓。切换编曲会从当前乐句接入。"],
     ["nocturne","逆行的玫瑰","魔女形态  /  管风琴与晶铃。切换编曲会从当前乐句接入。"]],
    [["taunt","挑衅","向对面招手，花窗在指尖绽开。"],
     ["slam","全身撞击","演示采用 40 点格挡。实战时，水晶盾的亮度随实际格挡变化。"],
     ["fiend","恶魔之焰","演示消耗四张手牌，四簇火焰依次飞出。实战跟随实际命中次数。"],
     ["bastion","壁垒","城墙随格挡升起，直到失去这份庇护。"]],
    [["energy","玫瑰钟盘","点击加减号，观察花窗从熄灭到满格，再到超出上限。"],
     ["seal","回合封蜡","试着按一下中央的印章。这里不会结束你的回合。"],
     ["map","地图笔迹","点击下一站，观察笔迹与玫瑰印章。演示路线与实际地图无关。"],
     ["health","蔷薇与水晶","试着加上护盾或模拟受击。这里的数值只用于演示。"]]
]
const GROUPS=["希罗","首领与胜利","同行与遗物","插画与结局","主题曲","卡牌动作","界面试用"]
var visit_act:int=3
var now:String="recall"
var speed:float=1.
var full:bool=false
func open_album(item:String):
    mode="gallery"
    prepare()
    if item in ["camp1","camp2","camp3"]:
        visit_act=int(item[-1])
        item="tea"
    visit(item)
func fireside_page(act:int):
    visit_act=act
    visit(now)
func visit(item:String):
    if not is_inside_tree():return
    if is_instance_valid(contents):
        shell.remove_child(contents)
        contents.queue_free()
    contents=Control.new()
    contents.name="Album"
    place(shell,contents,0,0,1496,908)
    var top=contents
    var which=CHOICES[0][0]
    for i in CHOICES.size():
        for o in CHOICES[i]:
            if o[0]==item:
                group=i
                which=o
    now=which[0]
    var headline=which[1]
    if visit_act<3:headline={"tea":"捧茶","petal":"飞花","doze":"小憩"}.get(now,headline)
    caption(top,headline,36,17,550,59,34,IVORY,true)
    var summary=which[2]
    var rest=now in ["tea","petal","doze"]
    if rest and visit_act<3:
        var moments=[
            ["热茶有点烫。隔着火光，艾玛也捧起自己的那一杯。","红花和白樱被风带到火光上方。","在火堆的两边，各自打了个盹。"],
            ["没人提起座位的事，可她们之间只隔着一小段距离了。","一片花瓣越过火光，落向另一边。","她们靠近了一些，呼吸也渐渐合拍。"]]
        summary=moments[visit_act-1][["tea","petal","doze"].find(now)]
    caption(top,summary,39,73,1080,39,19,DUST)
    caption(top,"演出册",1165,22,220,45,25,GOLD,true)
    caption(top,"非官方同人作品  ·  AI利用",763,27,368,38,18,DUST,false,2)
    caption(top,"独立预览   /   不改变对局",1166,74,287,32,18,DUST)
    button(top,"Close","×",1407,24,57,54,30,false,func():fold.emit())
    var view=plate(top,32,132,1104,621,Color("#0e0914"),EDGE,4)
    view.name="Stage"
    view.clip_contents=true
    var list=CHOICES[group]
    var tab=plate(top,1163,132,300,621,CABINET,EDGE)
    for j in list.size():
        var id=list[j][0]
        var sel=id==now
        var title=list[j][1]
        if group==2 and visit_act<3 and id in ["tea","petal","doze"]:
            title=["捧茶","飞花","小憩"][j]
        button(tab,"Scene_"+id,title,16,16+j*74,268,63,22,sel,visit.bind(id))
    plate(tab,20,473,260,1,EDGE)
    set_process(false)
    if rest:
        caption(tab,["隔火相望","近了一点","肩并肩"][visit_act-1],13,330,274,41,22,GOLD,true,1)
        for j in 3:
            button(tab,"Camp"+str(j+1),["一幕","二幕","三幕"][j],16+j*92,386,84,54,18,visit_act==j+1,fireside_page.bind(j+1))
    if group==4:
        caption(tab,"如果再来一次",14,324,272,37,24,GOLD,true,1)
        caption(tab,"6 / 8    ·    D 小调    ·    48 小节",9,369,282,31,17,DUST,false,1)
        caption(tab,"同一段旋律的三种编曲",5,410,290,31,17,DUST,false,1)
        button(tab,"Again","从头试听",16,490,268,51,19,false,func():
            if is_instance_valid(recorder):
                recorder.stream_paused=false
                recorder.play(0.)
                pause_btn.text="暂停")
        pause_btn=button(tab,"Hold","暂停",16,553,268,52,21,true,func():
            if is_instance_valid(recorder):
                recorder.stream_paused=not recorder.stream_paused
                pause_btn.text="继续" if recorder.stream_paused else "暂停")
    elif group==6:
        button(tab,"Replay","还原初始状态",16,553,268,52,20,true,visit.bind(now))
    elif group!=3:
        if now!="relics" and group!=6:
            button(tab,"Speed","半速    ×0.5" if speed<1 else "常速    ×1",16,490,268,51,19,false,func():
                speed=.5 if speed>=1. else 1.
                visit(now))
            button(tab,"Replay","重新播放",16,553,268,52,21,true,visit.bind(now))
    else:
        button(tab,"Expand","全屏欣赏",16,540,268,59,21,true,grow)
    for j in GROUPS.size():
        button(top,"Group"+str(j),GROUPS[j],32+206*j,782,195,66,22,j==group,visit.bind(CHOICES[j][0][0]))
    var instruction="从控制台输入  hiro "+now+"  可直接打开这一幕。按 Esc 返回游戏。"
    if rest:instruction="按右边的幕次切换场景，输入  hiro camp"+str(visit_act)+"  可直接跳到这一幕的营火。按 Esc 返回游戏。"
    caption(top,instruction,34,852,1346,47,18,DUST)
    cue.emit(now,view,1. if group==3 else speed)
func grow():
    full=true
    shell.hide()
    var v=Panel.new()
    v.name="BigArt"
    add_child(v)
    v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    v.add_theme_stylebox_override("panel",pane(DARK))
    cue.emit(now,v,1.)
    button(v,"Shrink","返回演出册",30,30,159,53,21,false,shrink)
func shrink():
    if has_node("BigArt"):
        var art_page=get_node("BigArt")
        remove_child(art_page)
        art_page.queue_free()
    shell.show()
    full=false
func show_tokens(tokens:Array):
    var p=contents.get_node("Stage")
    for i in tokens.size():
        var item=tokens[i]
        var cell=plate(p,27+353*(i%3),20+197*floori(i/3.),341,186,Color("#241621c7"),Color("#4b3038"))
        var t=TextureRect.new()
        t.texture=item[0]
        t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        t.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        place(cell,t,102,3,137,137)
        caption(cell,item[1],10,138,321,41,22,IVORY,true,1)


var recorder:AudioStreamPlayer
var timer_label:Label
var pause_btn:Button
var scrub:HSlider
var sliding=false
func player(deck:AudioStreamPlayer,volume:int):
    recorder=deck
    var canvas=contents.get_node("Stage")
    var bar=plate(canvas,0,507,1104,114,Color("#150e19ec"),Color.TRANSPARENT,1)
    caption(bar,"希罗   /   如果再来一次",34,9,644,44,21,GOLD,true)
    var hint="试听音量   "+str(volume)+"%"
    if volume==0:hint="请先在演出设置中调高主题曲音量"
    caption(bar,hint,631,11,434,39,18,DUST,false,2)
    scrub=HSlider.new()
    place(bar,scrub,32,62,877,30)
    scrub.mouse_filter=Control.MOUSE_FILTER_STOP
    scrub.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    scrub.min_value=0.
    scrub.max_value=95.98
    scrub.step=.01
    scrub.add_theme_stylebox_override("slider",pane(Color("#514050"),Color.TRANSPARENT,3))
    scrub.add_theme_stylebox_override("grabber_area",pane(GOLD,Color.TRANSPARENT,3))
    scrub.add_theme_stylebox_override("grabber_area_highlight",pane(ROSE,Color.TRANSPARENT,3))
    scrub.add_theme_constant_override("center_grabber",1)
    scrub.add_theme_constant_override("grabber_offset",0)
    scrub.drag_started.connect(func():sliding=true)
    scrub.drag_ended.connect(func(_changed):
        sliding=false
        seek_music())
    scrub.value_changed.connect(func(_value):
        if not sliding:seek_music())
    timer_label=caption(bar,"00:00  /  01:36",911,56,163,42,20,IVORY,true,2)
    sliding=false
    set_process(true)
func seek_music():
    if is_instance_valid(recorder):
        recorder.stream_paused=false
        recorder.seek(scrub.value)
        pause_btn.text="暂停"
func _process(_dt:float):
    if not is_instance_valid(recorder) or not is_instance_valid(scrub):return
    if not sliding:scrub.set_value_no_signal(recorder.get_playback_position())
    var sec=int(scrub.value)
    timer_label.text="%02d:%02d  /  01:36"%[floori(sec/60.),sec%60]


# Display the actual HUD brushes on a local stand, with deliberately fictional
# numbers controlled by the visitor. No native combat actions or input events.
func display_case(stage:Control,key:String,image:Texture2D)->Control:
    var box=Control.new()
    box.name="Exhibit"
    box.set_meta("image",image)
    match key:
        "energy":
            place(stage,box,408,122,288,288)
            box.set_meta("units",3)
            box.set_meta("capacity",3)
        "seal":
            place(stage,box,285,160,254,92)
            box.scale=Vector2(2.08,2.08)
            box.set_meta("units",1)
        "health":
            place(stage,box,280,220,302,36)
            box.scale=Vector2(1.88,1.88)
            box.set_meta("units",16)
            box.set_meta("points",64)
            plate(box,0,0,302,36,Color("#360d1c"),Color("#9e585a"),12)
            var fill=plate(box,2,2,238,32,Color("#b52644"),Color("#e87177"),10)
            fill.name="Bar"
        "map":
            var m=plate(stage,115,74,874,337,Color("#e6c598"),Color("#bf9469"),18,8)
            plate(m,10,10,854,317,Color("#f5dcb2"),Color("#ae774d"),13)
            place(stage,box,135,94,834,297)
            var dots=PackedVector2Array([Vector2(60,207),Vector2(199,144),Vector2(341,184),Vector2(487,82),Vector2(631,167),Vector2(771,84)])
            box.set_meta("points",dots)
            box.set_meta("units",3)
            for j in dots.size():
                var mark=plate(box,dots[j].x-22,dots[j].y-22,44,44,Color("#f3d6a3"),Color("#824334"),22)
                caption(mark,str(j+1),0,0,44,44,21,RED,true,1)
            var here=Control.new()
            here.name="Here"
            place(box,here,0,0,48,48)
            here.pivot_offset=Vector2(24,24)
            here.scale=Vector2(1.64,1.64)
    return box

func readout(parent:Control,txt:String,x:float,y:float,w:float,h:float,sz:int)->Label:
    var l=caption(parent,txt,x,y,w,h,sz,IVORY,true,1)
    l.add_theme_constant_override("outline_size",maxi(3,sz/10))
    l.add_theme_color_override("font_outline_color",Color("#260e1a"))
    return l

func try_case(box:Control,key:String,fx:Node2D):
    var stage=box.get_parent()
    var label=caption(stage,"",54,432,996,56,24,GOLD,true,1)
    var num:Label
    match key:
        "energy":
            num=readout(box,"",60,75,168,134,68)
            for d in [-1,1]:
                button(stage,"Less" if d<0 else "More","−1  能量" if d<0 else "+1  能量",331 if d<0 else 561,507,212,67,22,d>0,func():
                    box.set_meta("units",clampi(box.get_meta("units")+d,0,12))
                    drive_case(box,key,fx,label,num))
        "seal":
            num=readout(box,"结束回合",34,15,172,62,24)
            var stamp=button(box,"Seal","",0,0,261,92,15,false,func():
                box.set_meta("units",int(box.get_meta("units"))+1)
                fx.call("press","OnPress")
                drive_case(box,key,fx,label,num))
            for state in ["normal","hover","pressed"]:
                stamp.add_theme_stylebox_override(state,StyleBoxEmpty.new())
            stamp.mouse_entered.connect(func():fx.call("press","OnFocus"))
            stamp.mouse_exited.connect(func():fx.call("press","OnUnfocus"))
            stamp.focus_entered.connect(func():fx.call("press","OnFocus"))
            stamp.focus_exited.connect(func():fx.call("press","OnUnfocus"))
        "map":
            for d in [-1,1]:
                button(stage,"Back" if d<0 else "Next","上一站" if d<0 else "下一站",331 if d<0 else 561,507,212,67,22,d>0,func():
                    box.set_meta("units",clampi(box.get_meta("units")+d,1,6))
                    drive_case(box,key,fx,label,num))
        "health":
            num=readout(box,"",43,-6,232,48,21)
            var gem=TextureRect.new()
            gem.name="Shield"
            gem.texture=box.get_meta("image")
            gem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
            gem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            gem.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
            place(box,gem,-29,-16,68,68)
            readout(gem,"",2,7,64,51,20).name="Points"
            for d in [-1,1]:
                button(stage,"Hit" if d<0 else "Ward","受到 12 点伤害" if d<0 else "获得 12 点格挡",269 if d<0 else 562,507,274,67,22,d>0,func():
                    var units=int(box.get_meta("units"))
                    var hp=int(box.get_meta("points"))
                    if d<0:box.set_meta("points",maxi(0,hp-mini(12,maxi(0,12-units))))
                    box.set_meta("units",clampi(units+d*12,0,999))
                    drive_case(box,key,fx,label,num))
    drive_case(box,key,fx,label,num)

func drive_case(box:Control,key:String,fx:Node2D,label:Label,num:Label):
    var n=int(box.get_meta("units"))
    match key:
        "energy":
            fx.call("energy",n,3)
            num.text=str(n)
            label.text="能量已耗尽" if n==0 else "超出上限   +"+str(n-3) if n>3 else "当前能量    "+str(n)+" / 3"
        "seal":
            label.text="点击封蜡，试一试落印的手感。" if n==1 else "第 "+str(n-1)+" 次落印   ·   你的回合仍在继续"
        "map":
            var dots:PackedVector2Array=box.get_meta("points")
            fx.call("ink_path",dots.slice(0,n))
            var here=box.get_node("Here")
            here.position=dots[n-1]-Vector2(24,24)
            label.text="第 "+str(n)+" 站    /    共 6 站"
        "health":
            var hp=int(box.get_meta("points"))
            box.get_node("Bar").size.x=maxf(1.,hp/80.*298.)
            box.get_node("Bar").visible=hp>0
            box.get_node("Shield").visible=n>0
            box.get_node("Shield/Points").text=str(n)
            num.text=str(hp)+" / 80"
            fx.call("thorn",hp/80.,n)
            label.text="格挡    "+str(n)+"      ·      生命    "+str(hp)+" / 80"

