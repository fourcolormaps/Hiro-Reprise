using MegaCrit.Sts2.Core.Entities.Cards;
using System.Text.Json;
using System.Text.Json.Nodes;
using Godot;
namespace HiroIronclad;

// Client-only. No save model, gameplay hooks, RNG calls or network messages.
// Keep the legacy master as an export mirror so reverting to 1.0.11 is safe.
internal sealed partial class PowerVisualSettings
{
    public int PresentationVersion {get;set;}=2;
    public string PresentationMode {get;set;}="Full";
    public bool EnableAttackEffects {get;set;}=true;
    public bool EnableSkillEffects {get;set;}=true;
    public bool EnablePowerEffects {get;set;}=true;
    public bool EnablePersistentPowers {get;set;}=true;
    public bool EnableImpactAccents {get;set;}=true;
    public bool EnableAmbientEffects {get;set;}=true;
    public bool EnableFlashes {get;set;}=true;
    internal bool AttackLight=>EnableSignatureMoves&&EnableAttackEffects;
    internal bool SkillLight=>EnableSignatureMoves&&EnableSkillMoves&&EnableSkillEffects;
    internal bool PowerLight=>EnableSignatureMoves&&EnablePowerMoves&&EnablePowerEffects;
    internal bool Wards=>PowerLight&&EnablePersistentPowers;
    internal bool HasCards=>AttackLight||SkillLight||PowerLight;
    internal bool PartnerArt=>EnableEmaScenes||EnableEmaEffects&&(EnableRecall||EnableCurtainCall);
    internal bool Allows(CardType type)=>type switch{
        CardType.Attack=>AttackLight,CardType.Skill=>SkillLight,CardType.Power=>PowerLight,_=>false};
    internal bool AllowsInk(string role)=>role switch{
        "edge" or "hit" or "spent" or "gather"=>AttackLight,
        "power" or "back" or "aura"=>PowerLight,"keep"=>Wards,"spell"=>SkillLight,_=>false};
    internal bool AllowsCut(string family)=>EnableCutIns&&family switch{
        "skill"=>SkillLight&&EnableSkillCutIns,"power"=>PowerLight&&EnablePowerCutIns,
        "attack"=>AttackLight&&EnableAttackCutIns,_=>false};
    internal bool AllowsMoment(string name)=>name switch{
        "ward" or "shatter" or "parry" or "hurt"=>EnableGuardAndHurt&&EnableImpactAccents,
        "restore" or "restore_glow"=>EnableHealingBloom,
        "rewind"=>SkillLight&&EnableEmaEffects&&EnableHealingBloom,
        "shelter" or "embrace"=>PowerLight&&EnableEmaEffects&&EnablePowerResponses,
        "rp_fuel"=>AttackLight,
        "rp_bastion"=>Wards,
        "rp_aura" or "rp_gaze"=>EnableAmbientEffects&&EnableWitchRegalia,
        "rp_gesture"=>EnableAmbientEffects&&EnableIdleGestures,
        "rp_fall" or "rp_fall_shadow"=>EnableLastFlower,
        "rp_rewind" or "rp_reach" or "rp_catch"=>EnableRecall,
        "arrival" or "arrival_light"=>EnablePrologue,
        "rp_gate" or "rp_bell"=>EnablePrologue&&EnableBossEntrance,
        "rp_final"=>EnableCurtainCall&&EnableBossFinish,
        "rp_win" or "rp_garden" or "win" or "win_light"=>EnableCurtainCall,
        _=>true};
    internal bool AnyCut=>AllowsCut("attack")||AllowsCut("skill")||AllowsCut("power");

    // Profiles replace presentation choices only. Keep personal volume,
    // duo-art exclusions and numeric strength thresholds when changing mode.
    internal static PowerVisualSettings Profile(int level,PowerVisualSettings? prior=null)
    {
        if(level is not (0 or 1 or 2))throw new ArgumentOutOfRangeException(nameof(level));
        var s=new PowerVisualSettings();
        if(prior!=null){
            s.MusicVolume=prior.MusicVolume;
            s.StrengthThresholds=(int[])prior.StrengthThresholds.Clone();
            s.KeepSoloArt=(string[])prior.KeepSoloArt.Clone();
            s.EnableEmaCardArt=prior.EnableEmaCardArt;
        }
        if(level!=0){
            s.CardArtStyle="Simple";
            s.PresentationMode=level==1?"Reduced":"Minimal";
            s.EffectTier=level==1?1:0;
            s.EnableCardEffects=s.EnableAttackEffects=s.EnableSkillEffects=s.EnablePowerEffects=false;
            s.EnablePersistentPowers=s.EnablePowerResponses=s.EnableCutIns=false;
            s.EnableAmbientEffects=s.EnableAfterimages=s.EnableWitchRegalia=false;
            s.EnableFlashes=s.EnableImpactAccents=false;
            // Keep story beats (entering, warding, revival, and the ending)
            // in Reduced. The basic body and all three forms are independent.
            if(level==2){
                s.EnablePrologue=s.EnableCurtainCall=s.EnableIdleGestures=false;
                s.EnableLastFlower=s.EnableRecall=s.EnableHomecoming=s.EnableRainEnding=s.EnablePromiseEnding=false;
                s.EnableEmaScenes=s.EnableEmaEffects=s.EnableDuoSelect=false;
                s.EnableHealingBloom=false;
                s.EnableRainMenu=s.EnableEnergyClock=s.EnableSealButton=false;
                s.EnableRoseRoute=s.EnableCrystalHealth=false;
                s.EnableBloomRelic=s.EnableWarriorRelics=s.EnableScore=false;
            }
        }
        s.Validate();
        return s;
    }

    internal static PowerVisualSettings Read(string raw, bool strict=false)
    {
        JsonObject input=JsonNode.Parse(raw)?.AsObject()??throw new InvalidDataException("Empty visual settings");
        // Retain good keys if an earlier version wrote an incompatible value.
        var known=JsonSerializer.SerializeToNode(new PowerVisualSettings())!.AsObject();
        bool legacy=!input.ContainsKey(nameof(PresentationVersion));
        int dropped=0;
        foreach(var (key,value) in input.ToArray()){
            if(!known.TryGetPropertyValue(key,out var shape))continue;
            var k=shape!.GetValueKind();
            var valid=value!=null&&k switch{
                JsonValueKind.True or JsonValueKind.False=>value.GetValueKind() is JsonValueKind.True or JsonValueKind.False,
                JsonValueKind.Number=>value is JsonValue n&&n.TryGetValue<int>(out _),
                JsonValueKind.Array=>value is JsonArray list && (key==nameof(KeepSoloArt)
                    ?list.All(x=>x?.GetValueKind()==JsonValueKind.String)
                    :list.Count==3&&list.All(x=>x is JsonValue v&&v.TryGetValue<int>(out _))),
                _=>value.GetValueKind()==k
            };
            if(valid)continue;
            if(strict)throw new InvalidDataException("Invalid field "+key);
            input.Remove(key);dropped++;
        }
        var s=input.Deserialize<PowerVisualSettings>()??throw new InvalidDataException("Invalid preference data");
        if(legacy){
            // No previous card selection meant Simple in a pre-1.0.12 file.
            // A fresh installation with no user choices starts in Full.
            if(input.Count>0&&!input.ContainsKey(nameof(CardArtStyle)))s.CardArtStyle="Simple";
            if(!input.ContainsKey(nameof(EnableAttackEffects)))s.EnableAttackEffects=s.EnableCardEffects;
            if(!input.ContainsKey(nameof(EnableSkillEffects)))s.EnableSkillEffects=s.EnableCardEffects;
            if(!input.ContainsKey(nameof(EnablePowerEffects)))s.EnablePowerEffects=s.EnableCardEffects;
        }
        if(!strict&&(s.StrengthThresholds is not [>0,>0,>0]||s.StrengthThresholds[1]<=s.StrengthThresholds[0]||
            s.StrengthThresholds[2]<=s.StrengthThresholds[1]||s.StrengthThresholds[2]>999)){
            s.StrengthThresholds=[1,6,12];dropped++;
        }
        if(dropped>0)GD.PushWarning("[HiroIronclad] Restored "+dropped+" invalid visual preferences to defaults.");
        s.Validate();
        if(s.PresentationMode!="Custom"){
            int preset=s.PresentationMode switch{"Full"=>0,"Reduced"=>1,"Minimal"=>2,_=>-1};
            if(preset<0||JsonSerializer.Serialize(Profile(preset,s))!=JsonSerializer.Serialize(s))s.PresentationMode="Custom";
        }
        return s;
    }
}
