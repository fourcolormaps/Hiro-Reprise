#nullable enable
// Generated from the 60 Hz motion score. Only display times and clip names.
namespace HiroIronclad;
internal sealed record AsterWindup(string Key, float Frames, string Draw, string Wait, string Ease);
internal readonly record struct AsterStroke(float Hit,float Handoff,bool Chain,bool Return,string Key);
internal static class AsterCuts
{
    internal static readonly AsterWindup Plain = new("swift",10,"n1_raise","n1_guard","n1_lower");
    internal static readonly Dictionary<string,AsterWindup> Cards=new(StringComparer.Ordinal){
        ["ash"]=new("ash",14,"a3_draw_ash","a3_wait_ash","a3_ease_ash"),
        ["howl"]=new("howl",18,"a3_draw_howl","a3_wait_howl","a3_ease_howl"),
        ["skill_havoc"]=new("skill_havoc",8,"a3_draw_skill_havoc","a3_wait_skill_havoc","a3_ease_skill_havoc"),
        ["skill_cascade"]=new("skill_cascade",13,"a3_draw_skill_cascade","a3_wait_skill_cascade","a3_ease_skill_cascade"),
        ["weighty"]=new("weighty",18,"a3_draw_weighty","a3_wait_weighty","a3_ease_weighty"),
        ["skill_plain"]=new("skill_plain",11,"a3_draw_skill_plain","a3_wait_skill_plain","a3_ease_skill_plain"),
        ["power_plain"]=new("power_plain",14,"a3_draw_power_plain","a3_wait_power_plain","a3_ease_power_plain"),
        ["late_skill_guard"]=new("late_skill_guard",11,"a3_draw_late_skill_guard","a3_wait_late_skill_guard","a3_ease_late_skill_guard"),
        ["step_skill_guard"]=new("step_skill_guard",11,"a3_draw_step_skill_guard","a3_wait_step_skill_guard","a3_ease_step_skill_guard"),
        ["pommel"]=new("pommel",15,"a3_draw_pommel","a3_wait_pommel","a3_ease_pommel"),
        ["anger"]=new("anger",8,"a3_draw_anger","a3_wait_anger","a3_ease_anger"),
        ["headbutt"]=new("headbutt",12,"a3_draw_headbutt","a3_wait_headbutt","a3_ease_headbutt"),
        ["slam"]=new("slam",19,"a3_draw_slam","a3_wait_slam","a3_ease_slam"),
        ["thunder"]=new("thunder",23,"a3_draw_thunder","a3_wait_thunder","a3_ease_thunder"),
        ["bash"]=new("bash",20,"a3_draw_bash","a3_wait_bash","a3_ease_bash"),
        ["strike"]=new("strike",10,"a3_draw_strike","a3_wait_strike","a3_ease_strike"),
        ["break"]=new("break",17,"a3_draw_break","a3_wait_break","a3_ease_break"),
        ["unrelenting"]=new("unrelenting",13,"a3_draw_unrelenting","a3_wait_unrelenting","a3_ease_unrelenting"),
        ["pair"]=new("pair",13,"a3_draw_pair","a3_wait_pair","a3_ease_pair"),
        ["challenge"]=new("challenge",21,"a3_draw_challenge","a3_wait_challenge","a3_ease_challenge"),
        ["thrash"]=new("thrash",12,"a3_draw_thrash","a3_wait_thrash","a3_ease_thrash"),
        ["tear"]=new("tear",15,"a3_draw_tear","a3_wait_tear","a3_ease_tear"),
        ["conflagration"]=new("conflagration",19,"a3_draw_conflagration","a3_wait_conflagration","a3_ease_conflagration"),
        ["fiend"]=new("fiend",22,"a3_draw_fiend","a3_wait_fiend","a3_ease_fiend"),
        ["skill_guard"]=new("skill_guard",10,"a3_draw_skill_guard","a3_wait_skill_guard","a3_ease_skill_guard"),
        ["skill_shrug"]=new("skill_shrug",9,"a3_draw_skill_shrug","a3_wait_skill_shrug","a3_ease_skill_shrug"),
        ["skill_grit"]=new("skill_grit",13,"a3_draw_skill_grit","a3_wait_skill_grit","a3_ease_skill_grit"),
        ["skill_colossus"]=new("skill_colossus",17,"a3_draw_skill_colossus","a3_wait_skill_colossus","a3_ease_skill_colossus"),
        ["skill_taunt"]=new("skill_taunt",13,"a3_draw_skill_taunt","a3_wait_skill_taunt","a3_ease_skill_taunt"),
        ["skill_tremble"]=new("skill_tremble",12,"a3_draw_skill_tremble","a3_wait_skill_tremble","a3_ease_skill_tremble"),
        ["skill_rule"]=new("skill_rule",16,"a3_draw_skill_rule","a3_wait_skill_rule","a3_ease_skill_rule"),
        ["skill_focus"]=new("skill_focus",15,"a3_draw_skill_focus","a3_wait_skill_focus","a3_ease_skill_focus"),
        ["skill_arms"]=new("skill_arms",14,"a3_draw_skill_arms","a3_wait_skill_arms","a3_ease_skill_arms"),
        ["skill_blood"]=new("skill_blood",12,"a3_draw_skill_blood","a3_wait_skill_blood","a3_ease_skill_blood"),
        ["skill_offer"]=new("skill_offer",16,"a3_draw_skill_offer","a3_wait_skill_offer","a3_ease_skill_offer"),
        ["skill_pact"]=new("skill_pact",15,"a3_draw_skill_pact","a3_wait_skill_pact","a3_ease_skill_pact"),
        ["skill_stoke"]=new("skill_stoke",16,"a3_draw_skill_stoke","a3_wait_skill_stoke","a3_ease_skill_stoke"),
        ["skill_wind"]=new("skill_wind",18,"a3_draw_skill_wind","a3_wait_skill_wind","a3_ease_skill_wind"),
        ["power_bastion"]=new("power_bastion",19,"a3_draw_power_bastion","a3_wait_power_bastion","a3_ease_power_bastion"),
        ["power_stone"]=new("power_stone",12,"a3_draw_power_stone","a3_wait_power_stone","a3_ease_power_stone"),
        ["power_anchor"]=new("power_anchor",17,"a3_draw_power_anchor","a3_wait_power_anchor","a3_ease_power_anchor"),
        ["power_glass"]=new("power_glass",13,"a3_draw_power_glass","a3_wait_power_glass","a3_ease_power_glass"),
        ["power_vicious"]=new("power_vicious",16,"a3_draw_power_vicious","a3_wait_power_vicious","a3_ease_power_vicious"),
        ["power_cruelty"]=new("power_cruelty",15,"a3_draw_power_cruelty","a3_wait_power_cruelty","a3_ease_power_cruelty"),
        ["power_stampede"]=new("power_stampede",12,"a3_draw_power_stampede","a3_wait_power_stampede","a3_ease_power_stampede"),
        ["power_juggle"]=new("power_juggle",14,"a3_draw_power_juggle","a3_wait_power_juggle","a3_ease_power_juggle"),
        ["power_rupture"]=new("power_rupture",13,"a3_draw_power_rupture","a3_wait_power_rupture","a3_ease_power_rupture"),
        ["power_inferno"]=new("power_inferno",15,"a3_draw_power_inferno","a3_wait_power_inferno","a3_ease_power_inferno"),
        ["power_inflame"]=new("power_inflame",12,"a3_draw_power_inflame","a3_wait_power_inflame","a3_ease_power_inflame"),
        ["power_pyre"]=new("power_pyre",18,"a3_draw_power_pyre","a3_wait_power_pyre","a3_ease_power_pyre"),
        ["power_mantle"]=new("power_mantle",16,"a3_draw_power_mantle","a3_wait_power_mantle","a3_ease_power_mantle"),
        ["power_embrace"]=new("power_embrace",17,"a3_draw_power_embrace","a3_wait_power_embrace","a3_ease_power_embrace"),
        ["power_crown"]=new("power_crown",17,"a3_draw_power_crown","a3_wait_power_crown","a3_ease_power_crown"),
    };
    internal static readonly Dictionary<string,AsterStroke> Blows=new(StringComparer.Ordinal){
        ["hiro_ash"]=new(26,35,false,false,"ash"),
        ["hiro_howl"]=new(31,47,false,false,"howl"),
        ["hiro_pommel"]=new(25,33,false,false,"pommel"),
        ["hiro_anger"]=new(18,26,false,false,"anger"),
        ["hiro_headbutt"]=new(22,30,false,false,"headbutt"),
        ["hiro_slam"]=new(29,37,false,false,"slam"),
        ["hiro_thunder"]=new(33,41,false,false,"thunder"),
        ["hiro_bash"]=new(30,38,false,false,"bash"),
        ["hiro_strike"]=new(20,26,false,false,"strike"),
        ["hiro_break"]=new(27,33,false,false,"break"),
        ["hiro_unrelenting"]=new(23,29,false,false,"unrelenting"),
        ["hiro_pair"]=new(23,29,true,false,"pair"),
        ["hiro_pair_return"]=new(17,25,false,true,"pair"),
        ["hiro_challenge"]=new(31,38,true,false,"challenge"),
        ["hiro_challenge_rise"]=new(18,26,false,true,"challenge"),
        ["hiro_thrash"]=new(22,28,true,false,"thrash"),
        ["hiro_thrash_fall"]=new(15,21,true,true,"thrash"),
        ["hiro_thrash_rise"]=new(16,22,true,true,"thrash"),
        ["hiro_tear"]=new(25,32,true,false,"tear"),
        ["hiro_tear_up"]=new(16,23,true,true,"tear"),
        ["hiro_tear_down"]=new(15,22,true,true,"tear"),
        ["hiro_conflagration"]=new(29,36,true,false,"conflagration"),
        ["hiro_conflagration_press"]=new(16,23,true,true,"conflagration"),
        ["hiro_conflagration_lift"]=new(17,24,true,true,"conflagration"),
        ["hiro_fiend"]=new(32,39,true,false,"fiend"),
        ["hiro_fiend_return"]=new(18,25,true,true,"fiend"),
        ["hiro_fiend_ignite"]=new(17,24,true,true,"fiend"),
    };
    internal static readonly Dictionary<string,AsterStroke> Casts=new(StringComparer.Ordinal){
        ["hiro_late_skill_guard"]=new(20,32,false,false,"late_skill_guard"),
        ["hiro_step_skill_guard"]=new(20,32,false,false,"step_skill_guard"),
        ["hiro_skill_havoc"]=new(17,23,false,false,"skill_havoc"),
        ["hiro_skill_cascade"]=new(24,32,false,false,"skill_cascade"),
        ["hiro_skill_plain"]=new(21,32,false,false,"skill_plain"),
        ["hiro_power_plain"]=new(27,42,false,false,"power_plain"),
        ["hiro_skill_guard"]=new(20,29,false,false,"skill_guard"),
        ["hiro_skill_shrug"]=new(18,26,false,false,"skill_shrug"),
        ["hiro_skill_grit"]=new(24,31,false,false,"skill_grit"),
        ["hiro_skill_colossus"]=new(32,43,false,false,"skill_colossus"),
        ["hiro_skill_taunt"]=new(27,43,false,false,"skill_taunt"),
        ["hiro_skill_tremble"]=new(26,37,false,false,"skill_tremble"),
        ["hiro_skill_rule"]=new(31,44,false,false,"skill_rule"),
        ["hiro_skill_focus"]=new(29,46,false,false,"skill_focus"),
        ["hiro_skill_arms"]=new(28,43,false,false,"skill_arms"),
        ["hiro_skill_blood"]=new(27,36,false,false,"skill_blood"),
        ["hiro_skill_offer"]=new(29,45,false,false,"skill_offer"),
        ["hiro_skill_pact"]=new(30,42,false,false,"skill_pact"),
        ["hiro_skill_stoke"]=new(31,45,false,false,"skill_stoke"),
        ["hiro_skill_wind"]=new(33,46,false,false,"skill_wind"),
        ["hiro_power_bastion"]=new(34,52,false,false,"power_bastion"),
        ["hiro_power_stone"]=new(23,39,false,false,"power_stone"),
        ["hiro_power_anchor"]=new(32,51,false,false,"power_anchor"),
        ["hiro_power_glass"]=new(24,43,false,false,"power_glass"),
        ["hiro_power_vicious"]=new(31,46,false,false,"power_vicious"),
        ["hiro_power_cruelty"]=new(30,51,false,false,"power_cruelty"),
        ["hiro_power_stampede"]=new(23,42,false,false,"power_stampede"),
        ["hiro_power_juggle"]=new(29,57,false,false,"power_juggle"),
        ["hiro_power_rupture"]=new(26,41,false,false,"power_rupture"),
        ["hiro_power_inferno"]=new(28,45,false,false,"power_inferno"),
        ["hiro_power_inflame"]=new(23,36,false,false,"power_inflame"),
        ["hiro_power_pyre"]=new(32,55,false,false,"power_pyre"),
        ["hiro_power_mantle"]=new(28,43,false,false,"power_mantle"),
        ["hiro_power_embrace"]=new(32,55,false,false,"power_embrace"),
        ["hiro_power_crown"]=new(32,54,false,false,"power_crown"),
    };
    internal static readonly AsterWindup[] All;
    internal static readonly string[] Required;
    private static readonly Dictionary<(HiroVisualState,string),AsterWindup> Stances=new();
    static AsterCuts()
    {
        // The common card key identifies the aimed pose. A second strike has
        // its own state name even when it belongs to that same card.
        var blows=Blows.ToArray();
        var casts=Casts.ToArray();
        foreach(var form in AsterNames.Forms){
            if(form!=HiroVisualState.Normal){
                foreach(var hit in blows)Blows.Add(SignatureMoves.Clip(hit.Key[5..],form),hit.Value);
                foreach(var cast in casts)Casts.Add(SignatureMoves.Clip(cast.Key[5..],form),cast.Value);
            }
            Blows.Add(AsterNames.Prefix(form)+"attack",new(20,28,false,false,"swift"));
            Blows.Add(AsterNames.Prefix(form)+"attack_heavy",new(31,41,false,false,"weighty"));
            foreach(var p in Cards.Values.Prepend(Plain)){
                string key=AsterNames.Prefix(form)+(p==Plain?"plain":p.Key);
                Stances.Add((form,p.Key),form==HiroVisualState.Normal?p:
                    new AsterWindup(p.Key,p.Frames,"a3_draw_"+key,"a3_wait_"+key,"a3_ease_"+key));
            }
        }
        All=Stances.Values.ToArray();
        Required=[.. Blows.Keys, .. Casts.Keys, .. All.SelectMany(p=>new[]{p.Draw,p.Wait,p.Ease}), .. AsterNames.Bridges];
    }
    internal static AsterWindup Pick(string? query,HiroVisualState form)
        =>Stances[(form,query!=null&&Cards.ContainsKey(query)?query:Plain.Key)];
    internal static bool Posing(string? id)=>id!=null&&(id.StartsWith("a3_draw_")||id.StartsWith("a3_wait_")||id.StartsWith("a3_ease_")||id is "n1_raise" or "n1_guard" or "n1_lower");
}
