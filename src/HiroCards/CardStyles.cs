using System.Runtime.CompilerServices;
using Godot;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards;

namespace HiroCards;

internal static partial class Catalog
{
    // This assembly also works without the role, the folio or a skin selector.
    private static string? choice;
    private static string Normalize(string? value) => value is "Classic" or "Vanilla" ? value : "Simple";
    internal static string Style => choice??Normalize(Settings.CardArtStyle);
    private static Dictionary<string,string> Duos = new(StringComparer.OrdinalIgnoreCase);
    private sealed class Present { internal bool Inspect; }
    private static readonly ConditionalWeakTable<NCard,Present> Tracked = new();
    private static readonly ConditionalWeakTable<NCard,string> Samples = new();

    internal static void Forget(NCard card)
    {
        Tracked.Remove(card);
        Release(card);
    }
    internal static void Recycle(NCard card)
    {
        Forget(card);
        Samples.Remove(card);
    }

    // Optional entry point invoked by the role at initialization and after a
    // verified settings write. No file polling, no state changes on Cancel.
    internal static void ConfigureStyles(string value,Dictionary<string,string> alternates)
    {
        if(stopped)return;
        var next=Normalize(value);
        var changed=Style!=next;
        var different=Duos.Count!=alternates.Count||
            alternates.Any(pair=>!Duos.TryGetValue(pair.Key,out var old)||old!=pair.Value);
        choice=next;
        if(!changed&&!different)return;
        var active=Tracked.Where(p=>GodotObject.IsInstanceValid(p.Key)&&!p.Key.IsQueuedForDeletion()
            &&p.Key.IsNodeReady()&&p.Key.Model!=null).ToArray();
        foreach(var pair in active)Release(pair.Key);
        Duos=new(alternates,StringComparer.OrdinalIgnoreCase);
        // Unreference old GPU resources after releasing our own views. Never
        // dispose a texture borrowed from the base game or another provider.
        Resolved.Clear();RecentArt.Clear();
        foreach(var item in Details)item.Texture.Dispose();
        Details.Clear();
        foreach(var key in Textures.Keys.ToArray()){
            if(key.StartsWith("frames"+Path.DirectorySeparatorChar,StringComparison.Ordinal))continue;
            Textures.Remove(key,out var tex);
            tex?.Dispose();
        }
        if(changed)SkinFollow.StyleChanged();
        int updated=0;
        foreach(var pair in active){
            var card=pair.Key;
            if(!GodotObject.IsInstanceValid(card)||card.IsQueuedForDeletion()||card.Model is not {} model||
                !card.IsInsideTree()||card.Visibility!=ModelVisibility.Visible)continue;
            try{
                // A selector may have held a provider portrait as the old
                // baseline. Ask for the newly selected texture, without
                // recomputing energy, card effects, targets or descriptions.
                if(changed&&SkinFollow.Linked&&SkinFollow.HiroSelected){
                    var target=card.GetNode<TextureRect>(PortraitLayout.IsAncient(model.Id.Entry)
                        ?"%AncientPortrait":"%Portrait");
                    target.Texture=pair.Value.Inspect ? InspectPortrait(model) : model.Portrait;
                }
                Refresh(card,pair.Value.Inspect);
                updated++;
            }catch(Exception e){GD.PushWarning("[HiroCards] Visible card refresh: "+e.Message);}
        }
        GD.Print($"[HiroCards] CardArtStyle={Style}, alternates={Duos.Count}, refreshed={updated}");
    }

    private static readonly Func<CardModel,Texture2D>? large =
        typeof(CardModel).GetProperty("BigPortrait")?.GetMethod?.CreateDelegate<Func<CardModel,Texture2D>>();
    private static Texture2D InspectPortrait(CardModel card)=>large?.Invoke(card)??card.Portrait;

    // Skin Changer can put its 250px base atlas back on the inspector after
    // the game shows BigPortrait. Restore only this exact fallback, never an
    // override, another skin, or an image supplied by an artwork editor.
    internal static void FinishInspect(NCard? card)
    {
        try{
            if(stopped||card==null||card.Model is not {} model||card.Visibility!=ModelVisibility.Visible||
               !Tracked.TryGetValue(card,out _)||!CanFollow||
               Excluded.Contains(model.Id.Entry)||!All.ContainsKey(model.Id.Entry))return;
            var target=card.GetNodeOrNull<TextureRect>(PortraitLayout.IsAncient(model.Id.Entry)
                ?"%AncientPortrait":"%Portrait");
            if(target?.Texture is not AtlasTexture atlas)return;
            if(Style=="Simple"){
                // A transient selector fallback can replace an already drawn
                // card with the original atlas. Reuse the card's own live
                // texture only. Do not request a new asset during cooldown.
                if(atlas.ResourcePath.StartsWith("res://images/atlases/card_atlas.sprites/ironclad/",StringComparison.Ordinal)
                    &&SkinFollow.UseFrame(model))
                    WindowPortrait.RestoreVisible(card,target);
                return;
            }
            if(Style!="Vanilla"||!SkinFollow.OriginalSelected(model)||
               !atlas.ResourcePath.StartsWith("res://sts2_skin_runtime/",StringComparison.Ordinal)||
               !atlas.ResourcePath.Contains("_card_base/images/atlases/card_atlas.sprites/ironclad/",StringComparison.Ordinal))return;
            var big=InspectPortrait(model);
            if(big!=null&&big.GetWidth()>atlas.GetWidth()&&
               big.ResourcePath.StartsWith("res://images/packed/card_portraits/ironclad/",StringComparison.Ordinal))
                target.Texture=big;
        }catch(Exception ex){GD.PushWarning("[HiroCards] Native detail unavailable: "+ex.Message);}
    }

    // Samples are private, unowned copies of the same starter. Do not switch
    // a category or mutate an actual card just to render a settings thumbnail.
    internal static void ShowStyleSample(Control holder,string style)
    {
        if(stopped||!GodotObject.IsInstanceValid(holder)||!holder.IsInsideTree())return;
        var demo=ModelDb.Card<Bash>().ToMutable();
        var card=NCard.Create(demo);
        if(card==null)return;
        Samples.Add(card,Normalize(style));
        holder.AddChild(card);
        card.Show();
        card.UpdateVisuals(PileType.None,CardPreviewMode.Normal);
        card.MouseFilter=Control.MouseFilterEnum.Ignore;
        card.FocusMode=Control.FocusModeEnum.None;
        foreach(var item in card.FindChildren("*","Control",true,false).OfType<Control>()){
            item.MouseFilter=Control.MouseFilterEnum.Ignore;
            item.FocusMode=Control.FocusModeEnum.None;
        }
        if(style=="Vanilla"){
            var builtIn=ResourceLoader.Load<Texture2D>("res://images/packed/card_portraits/ironclad/bash.png");
            if(builtIn!=null)card.GetNode<TextureRect>("%Portrait").Texture=builtIn;
        }
        var border=card.GetNode<TextureRect>("%Frame");
        float scale=Math.Min((holder.Size.X-22)/border.Size.X,(holder.Size.Y-14)/border.Size.Y);
        card.Scale=Vector2.One*scale;
        card.Position=holder.Size*.5f-border.GetRect().GetCenter()*scale;
        holder.TreeExiting+=()=>{
            if(!GodotObject.IsInstanceValid(card))return;
            Recycle(card);
            if(Views.TryGetValue(card,out var face)){face.Unload();Views.Remove(card);}
        };
    }
}
