using System;
using System.Linq;
using Godot;
using Wandao.Domain;

namespace Wandao.GodotClient;

public partial class Main : Control
{
    private WorldSession _session = null!;
    private Label _day = null!, _region = null!, _person = null!, _cultivation = null!, _notice = null!;
    private Button _advance = null!, _travel = null!, _interrupt = null!, _resume = null!, _retry = null!, _cultivationToggle = null!, _breakthrough = null!;
    private bool _busy;

    public override async void _Ready()
    {
        SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
        try { _session = await WorldSession.OpenAsync(); }
        catch (Exception ex) { ShowError(ex.Message); return; }
        BuildUi();
        Refresh("世界已载入。闭关推进世界时间，修炼、人口、经济、任务和旅行同步结算。");
    }

    private void BuildUi()
    {
        var bg = new ColorRect { Color = new Color("#0c1720"), MouseFilter = MouseFilterEnum.Ignore };
        bg.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect); AddChild(bg);
        var scroll = new ScrollContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ExpandFill };
        scroll.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect); AddChild(scroll);
        var margin = new MarginContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
        foreach (var pair in new[] { ("margin_left",16),("margin_right",16),("margin_top",16),("margin_bottom",28) })
            margin.AddThemeConstantOverride(pair.Item1,pair.Item2);
        scroll.AddChild(margin);
        var page = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
        page.AddThemeConstantOverride("separation",14); margin.AddChild(page);

        var hero = new PanelContainer { CustomMinimumSize = new Vector2(0,205), SizeFlagsHorizontal = SizeFlags.ExpandFill };
        var hs = new VBoxContainer(); hero.AddChild(hs);
        hs.AddChild(new TextureRect {
            Texture = GD.Load<Texture2D>("res://Assets/Illustrations/wanxian-river-valley.svg"),
            CustomMinimumSize = new Vector2(0,160), ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
            StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered, SizeFlagsHorizontal = SizeFlags.ExpandFill
        });
        var title = Heading("万道长生 · 山河为卷，众生为棋",20);
        title.HorizontalAlignment = HorizontalAlignment.Center; hs.AddChild(title); page.AddChild(hero);

        _day = Card(page,"世界纪年"); _region = Card(page,"河谷州 · 地区"); _person = Card(page,"人物档案"); _cultivation = Card(page,"修行与传承");
        page.AddChild(Heading("行止与修炼",18));
        var actions = new HFlowContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
        actions.AddThemeConstantOverride("h_separation",10); actions.AddThemeConstantOverride("v_separation",10); page.AddChild(actions);
        _advance = Action(actions,"闭关一日",AdvanceDay);
        _cultivationToggle = Action(actions,"暂停自动修炼",ToggleCultivation);
        _breakthrough = Action(actions,"尝试突破",AttemptBreakthrough);
        _travel = Action(actions,"前往青岭州",StartTravel);
        _interrupt = Action(actions,"中断远行",InterruptTravel);
        _resume = Action(actions,"继续远行",ResumeTravel);
        page.AddChild(Heading("存档与历程",18));
        _retry = Action(page,"重试七日存档",RetrySave);
        _notice = new Label { AutowrapMode = TextServer.AutowrapMode.WordSmart };
        _notice.AddThemeColorOverride("font_color",new Color("#e5c995")); page.AddChild(_notice);
        var note = new Label {
            Text = "修行受根骨、功法、环境、精力和每日上限约束，不是无限点击增长。旅行会推进路程并保留中断进度；世界按七日检查点保存。",
            AutowrapMode = TextServer.AutowrapMode.WordSmart
        };
        note.AddThemeFontSizeOverride("font_size",12); note.AddThemeColorOverride("font_color",new Color("#8b9aa0")); page.AddChild(note);
    }

    private static Label Heading(string text,int size)
    {
        var l=new Label { Text=text }; l.AddThemeFontSizeOverride("font_size",size);
        l.AddThemeColorOverride("font_color",new Color("#dfc28d")); return l;
    }

    private static Label Card(VBoxContainer parent,string title)
    {
        var panel=new PanelContainer();
        var style=new StyleBoxFlat { BgColor=new Color("#172630"), BorderColor=new Color("#3a5052") };
        style.SetBorderWidthAll(1); style.SetCornerRadiusAll(14);
        style.ContentMarginLeft=16; style.ContentMarginRight=16; style.ContentMarginTop=12; style.ContentMarginBottom=12;
        panel.AddThemeStyleboxOverride("panel",style);
        var stack=new VBoxContainer(); stack.AddChild(Heading(title,17));
        var body=new Label { AutowrapMode=TextServer.AutowrapMode.WordSmart };
        body.AddThemeFontSizeOverride("font_size",15); body.AddThemeColorOverride("font_color",new Color("#e3e6de"));
        stack.AddChild(body); panel.AddChild(stack); parent.AddChild(panel); return body;
    }

    private static Button Action(Control parent,string text,Action action)
    {
        var b=new Button { Text=text, CustomMinimumSize=new Vector2(148,58), SizeFlagsHorizontal=SizeFlags.ExpandFill };
        b.AddThemeFontSizeOverride("font_size",15);
        var normal=new StyleBoxFlat { BgColor=new Color("#294b4c"), BorderColor=new Color("#71836d") };
        normal.SetBorderWidthAll(1); normal.SetCornerRadiusAll(12);
        normal.ContentMarginLeft=12; normal.ContentMarginRight=12;
        b.AddThemeStyleboxOverride("normal",normal);
        var pressed=new StyleBoxFlat { BgColor=new Color("#1a3438") }; pressed.SetCornerRadiusAll(12);
        b.AddThemeStyleboxOverride("pressed",pressed); b.Pressed+=action; parent.AddChild(b); return b;
    }

    private async void AdvanceDay()
    {
        if(_busy)return; Busy(true);
        try {
            var r=await _session.AdvanceOneDayAsync();
            var msg=r.Tick.Committed?"闭关结束：世界完成一日原子结算。":"结算拒绝："+r.Tick.RejectionReason;
            if(r.CheckpointError is not null)msg+="\n检查点失败，需先重试："+r.CheckpointError;
            Refresh(msg);
        } catch(Exception ex){Refresh("闭关失败："+ex.Message);} finally{Busy(false);}
    }

    private async void StartTravel()
    {
        if(_busy)return; Busy(true);
        try {
            var snapshot=_session.ReadSnapshot(); var s=snapshot.State; var p=s.Society.People.First(x=>x.Active);
            var destination=p.RegionId=="river"?"ridge":"river";
            var travelId=$"travel:{p.Id}:{s.Society.Day}:{snapshot.Revision}";
            var r=await _session.StartTravelAsync(travelId,[p.Id],p.RegionId,destination);
            Refresh(r.Committed?$"已启程：{p.RegionId} → {destination}。抵达后可再次选择返程。":"远行未能开始："+r.RejectionReason);
        } catch(Exception ex){Refresh("远行失败："+ex.Message);} finally{Busy(false);}
    }
    private async void InterruptTravel()
    {
        if(_busy)return; Busy(true);
        try {
            var s=_session.ReadSnapshot().State; var p=s.Society.People.First(x=>x.Active);
            var trip=s.WorldTravelItems.LastOrDefault(x=>x.ActorIds.Contains(p.Id)&&x.Status==WorldTravelStatus.Traveling);
            if(trip is null){Refresh("当前没有进行中的旅程。");return;}
            var r=await _session.InterruptTravelAsync(trip.Id,"玩家选择暂时停留");
            Refresh(r.Committed?"已暂停远行，路程与人物位置保留。":"无法中断："+r.RejectionReason);
        } catch(Exception ex){Refresh("中断失败："+ex.Message);} finally{Busy(false);}
    }
    private async void ResumeTravel()
    {
        if(_busy)return; Busy(true);
        try {
            var s=_session.ReadSnapshot().State; var p=s.Society.People.First(x=>x.Active);
            var trip=s.WorldTravelItems.LastOrDefault(x=>x.ActorIds.Contains(p.Id)&&x.Status==WorldTravelStatus.Interrupted);
            if(trip is null){Refresh("当前没有中断的旅程。");return;}
            var r=await _session.ResumeTravelAsync(trip.Id);
            Refresh(r.Committed?"继续远行。":"无法继续："+r.RejectionReason);
        } catch(Exception ex){Refresh("恢复失败："+ex.Message);} finally{Busy(false);}
    }
    private async void ToggleCultivation()
    {
        if(_busy)return; Busy(true);
        try {
            var s=_session.ReadSnapshot().State; var p=s.Society.People.First(x=>x.Active);
            var profile=s.CultivationProfileItems.First(x=>x.PersonId==p.Id);
            var result=await _session.SetAutoCultivationAsync(p.Id,!profile.AutoCultivation);
            Refresh(result.Committed?(profile.AutoCultivation?"已暂停自动修炼。":"已开启自动修炼。"):"设置未提交："+result.RejectionReason);
        } catch(Exception ex){Refresh("修炼设置失败："+ex.Message);} finally{Busy(false);}
    }

    private async void AttemptBreakthrough()
    {
        if(_busy)return; Busy(true);
        try {
            var state=_session.ReadSnapshot().State;
            var person=state.Society.People.First(x=>x.Active);
            var result=await _session.AttemptBreakthroughAsync(person.Id,Random.Shared.Next(100));
            Refresh(result.Committed
                ? result.State.CultivationProfileItems.First(x=>x.PersonId==person.Id).Realm!=state.CultivationProfileItems.First(x=>x.PersonId==person.Id).Realm ||
                  result.State.CultivationProfileItems.First(x=>x.PersonId==person.Id).RealmStage!=state.CultivationProfileItems.First(x=>x.PersonId==person.Id).RealmStage
                    ? "突破成功，境界已提升。" : "突破未成，已按规则扣除精力与灵石并损失部分修为。"
                : "暂不能突破："+result.RejectionReason);
        } catch(Exception ex){Refresh("突破失败："+ex.Message);} finally{Busy(false);}
    }

    private async void RetrySave()
    {
        if(_busy)return; Busy(true);
        try { Refresh(await _session.RetryCheckpointAsync()?"七日检查点已恢复。":_session.LastSaveError??"当前无需重试存档。"); }
        finally{Busy(false);}
    }

    private void Busy(bool value)
    {
        _busy=value;
        if(_advance is null)return;
        _advance.Disabled=value; _travel.Disabled=value; _interrupt.Disabled=value; _resume.Disabled=value; _retry.Disabled=value; _cultivationToggle.Disabled=value; _breakthrough.Disabled=value;
        if(!value)Refresh(_notice.Text);
    }

    private void Refresh(string message)
    {
        if(_session is null || _day is null)return;
        var snap=_session.ReadSnapshot(); var s=snap.State;
        var p=s.Society.People.First(x=>x.Active);
        var home=s.Society.Households.FirstOrDefault(x=>x.Id==p.HouseholdId);
        var region=s.Society.Regions.FirstOrDefault(x=>x.Id==p.RegionId);
        var c=s.CultivationProfileItems.FirstOrDefault(x=>x.PersonId==p.Id);
        var trip=s.WorldTravelItems.LastOrDefault(x=>x.ActorIds.Contains(p.Id)&&x.Status is WorldTravelStatus.Traveling or WorldTravelStatus.Interrupted);
        _day.Text=$"第 {s.Society.Day} 日  ·  世界修订 {snap.Revision}\n七日检查点自动保存";
        var tripStatus = trip is null ? "无" : trip.Status == WorldTravelStatus.Traveling ? "途中" : "已暂停";
        var tripRoute = trip is null ? "" : $"{trip.OriginRegionId} → {trip.DestinationRegionId} · 剩余 {trip.RemainingLegDays} 日";
        _region.Text=region is null?"地区资料缺失":$"{region.Name}  ·  粮仓 {region.Warehouse}/{region.Capacity}  ·  市价 {region.Price}\n财政 {region.Treasury}  ·  治安 {region.Order}  ·  家庭人口 {home?.Population??0}\n旅程状态：{tripStatus} {tripRoute}";
        _person.Text=$"{p.Name}  ·  等级 {p.Level}  ·  经验 {p.Experience}  ·  精力 {p.Energy}/100\n家庭 {home?.Id??"无"}  ·  身份 {p.Role}";
        _cultivation.Text=c is null?"尚未建立修行档案":$"境界 {c.Realm} · 阶段 {c.RealmStage} · 修为 {c.RealmProgress}\n根骨 {c.Constitution} · 悟性 {c.Comprehension} · 灵石 {c.SpiritStones}\n功法 {c.Technique?.Name??"尚未习得"} · 自动修行 {(c.AutoCultivation?"开启":"关闭")}";
        var cultivation=s.CultivationProfileItems.FirstOrDefault(x=>x.PersonId==p.Id);
        _cultivationToggle.Text=cultivation?.AutoCultivation==true?"暂停自动修炼":"开启自动修炼";
        _cultivationToggle.Disabled=_busy || cultivation is null;
        var required=cultivation is null?int.MaxValue:100+(int)cultivation.Realm*150+cultivation.RealmStage*100;
        _breakthrough.Disabled=_busy || cultivation is null || cultivation.RealmProgress<required || cultivation.Energy<40 || cultivation.SpiritStones<3 || s.EventItems.Any(e=>e.Id==$"cultivation:breakthrough:{p.Id}:{s.Society.Day}");
        _travel.Text=p.RegionId=="river"?"前往青岭州":"返回河谷州";
        _travel.Disabled=_busy || trip is not null || p.RegionId is not ("river" or "ridge");
        _interrupt.Disabled=_busy || trip?.Status!=WorldTravelStatus.Traveling;
        _resume.Disabled=_busy || trip?.Status!=WorldTravelStatus.Interrupted;
        _retry.Disabled=_busy || s.Society.Day%7!=0;
        _notice.Text=_session.LastSaveError is null?message:message+"\n存档异常："+_session.LastSaveError;
    }

    private void ShowError(string message)
    {
        var l=new Label { Text="万道长生\n世界载入失败："+message, AutowrapMode=TextServer.AutowrapMode.WordSmart };
        l.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect); AddChild(l);
    }
}