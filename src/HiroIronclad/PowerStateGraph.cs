using MegaCrit.Sts2.Core.Animation;

namespace HiroIronclad;

internal enum HiroVisualState { Normal, Strengthened, WitchTransformation, WitchForm }

internal sealed partial class PowerVisualSettings
{
    public bool EnableEmaScenes { get; set; } = true;
    public bool EnableEmaCardArt { get; set; } = true;
    public string[] KeepSoloArt { get; set; } = [];
    public bool EnableBloomRelic { get; set; } = true;
    public bool EnablePrologue { get; set; } = true;
    public bool EnableCurtainCall { get; set; } = true;
    public bool EnableHomecoming { get; set; } = true;
    public bool EnableGuardAndHurt { get; set; } = true;
    public bool EnableHealingBloom { get; set; } = true;
    public bool EnableEmaEffects { get; set; } = true;
    public int[] StrengthThresholds { get; set; } = [1, 6, 12];
    public bool EnableSignatureMoves { get; set; } = true;
    public bool EnableCardEffects { get; set; } = true;
    public bool EnableCutIns { get; set; } = true;
    public bool EnableSkillMoves { get; set; } = true;
    public bool EnablePowerMoves { get; set; } = true;
    public bool EnablePowerResponses { get; set; } = true;
    public bool EnableAttackCutIns { get; set; } = true;
    public bool EnableSkillCutIns { get; set; } = true;
    public bool EnablePowerCutIns { get; set; } = true;
    public bool EnableFastCutIns { get; set; } = true;
    public int CutInCooldownMs { get; set; } = 2400;
    public bool EnableAfterimages { get; set; } = true;
    public int MaxAmbientPetals { get; set; } = 7;
    internal void Validate()
    {
        ValidateEdition();
        if (StrengthThresholds is not { Length: 3 } || StrengthThresholds[0] < 1 ||
            StrengthThresholds[1] <= StrengthThresholds[0] || StrengthThresholds[2] <= StrengthThresholds[1])
            throw new InvalidDataException("StrengthThresholds must contain three increasing positive integers.");
        CutInCooldownMs = Math.Clamp(CutInCooldownMs, 0, 60000);
        MaxAmbientPetals = Math.Clamp(MaxAmbientPetals, 1, 8);
    }
    internal int Level(int amount) => StrengthThresholds.Count(x => amount >= x);
}

// Uses actual native AnimState branches. Strength remains a separate parameter;
// witch activation depends exclusively on the successful DemonForm power.
internal sealed class PowerStateGraph
{
    private readonly Func<double> _hp;
    private readonly Func<HiroVisualState> _mode;
    internal readonly List<(AnimState State, Func<bool> Condition)> Idles = [];
    internal readonly List<(AnimState State, string Trigger, Func<bool>? Condition)> Actions = [];
    internal readonly AnimState Gain = new("strength_gain");
    internal readonly AnimState Transform = new("witch_transform");
    internal readonly AnimState Dead = new("die");
    internal readonly AnimState Relaxed = new("relaxed_loop", true);

    internal static HiroVisualState Resolve(int strength, bool demonActive, bool transforming, bool dead = false)
        => dead ? HiroVisualState.Normal : demonActive ? (transforming ? HiroVisualState.WitchTransformation : HiroVisualState.WitchForm)
            : strength > 0 ? HiroVisualState.Strengthened : HiroVisualState.Normal;
    internal static string IdleName(HiroVisualState mode, double hp)
    {
        string prefix = mode is HiroVisualState.WitchForm or HiroVisualState.WitchTransformation ? "witch_"
            : mode == HiroVisualState.Strengthened ? "strength_" : "";
        if (prefix.Length == 0) return HealthStateGraph.SelectIdle(hp);
        return prefix + (hp <= .10 ? "critical_health_idle_loop" : hp <= .25 ? "low_health_idle_loop" : "idle_loop");
    }
    internal static bool IsIdle(string? name) => HealthStateGraph.IsIdle(name) || name is
        "strength_idle_loop" or "strength_low_health_idle_loop" or "strength_critical_health_idle_loop" or
        "witch_idle_loop" or "witch_low_health_idle_loop" or "witch_critical_health_idle_loop";
    internal string DesiredIdle => IdleName(_mode(), _hp());
    internal AnimState Initial => Idles.First(x => x.Condition()).State;

    internal PowerStateGraph(Func<double> hp, Func<HiroVisualState> mode, List<(AnimState, string)> original)
    {
        _hp = hp; _mode = mode;
        foreach (var form in new[] { HiroVisualState.Normal, HiroVisualState.Strengthened, HiroVisualState.WitchForm })
        foreach (double fraction in new[] { 1.0, .20, .05 })
        {
            string id = IdleName(form, fraction);
            var state = new AnimState(id, true);
            Idles.Add((state, () => DesiredIdle == id));
        }
        foreach (var (state, trigger) in original)
        {
            if (state.Id is "attack" or "attack_heavy")
            {
                foreach (var form in new[] { HiroVisualState.Normal, HiroVisualState.Strengthened, HiroVisualState.WitchForm })
                {
                    string prefix = form == HiroVisualState.Normal ? "" : form == HiroVisualState.Strengthened ? "strength_" : "witch_";
                    var action = new AnimState(prefix + state.Id, state.IsLooping) { BoundsContainer = state.BoundsContainer };
                    Actions.Add((action, trigger, () => (_mode() is HiroVisualState.WitchTransformation ? HiroVisualState.WitchForm : _mode()) == form));
                }
            }
            else if (state.Id is "cast" or "hurt")
            {
                foreach(var form in AsterNames.Forms){
                    var name=(form==HiroVisualState.Normal?"n1_":AsterNames.Prefix(form))+state.Id;
                    var action=new AnimState(name,state.IsLooping){BoundsContainer=state.BoundsContainer};
                    Actions.Add((action,trigger,()=>AsterNames.Playable(_mode())==form));
                }
            }
            else Actions.Add((state, trigger, null));
        }
        // Keep the animation names available if the player turns effects on
        // between plays. Invocation stays gated by the live settings.
        foreach (string id in SignatureMoves.Clips)
        {
            string source = id.EndsWith("_break") || id.EndsWith("_unrelenting") ? "attack_heavy" : "attack";
            Actions.Add((new AnimState(id) { BoundsContainer = original.FirstOrDefault(x=>x.Item1.Id==source).Item1?.BoundsContainer }, id, null));
        }
        foreach (string id in SkillMoves.Clips)
        {
            var source=original.FirstOrDefault(x=>x.Item1.Id=="cast").Item1;
            Actions.Add((new AnimState(id){BoundsContainer=source?.BoundsContainer},id,null));
        }
        foreach (string id in PowerMoves.Clips)
        {
            var source=original.FirstOrDefault(x=>x.Item2=="PowerUp").Item1;
            Actions.Add((new AnimState(id){BoundsContainer=source?.BoundsContainer},id,null));
        }
        foreach (var action in Actions.Select(x => x.State).Append(Gain).Append(Transform))
        foreach (var (idle, condition) in Idles) action.AddNextState(idle, condition);
    }
    internal bool ShouldRefresh(string? current, string? completed)
        => current != DesiredIdle && (IsIdle(current) || (current == completed &&
            (Actions.Any(x => x.State.Id == completed) || current is "strength_gain" or "witch_transform" || AsterNames.IsBridge(current))));
}
