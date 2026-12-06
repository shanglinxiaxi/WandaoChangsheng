using System;
using System.Linq;
using Godot;
using Wandao.Domain;

namespace Wandao.GodotClient;

public partial class Main : Control
{
    private WorldSession _session = null!;
    private Label _dayLabel = null!;
    private Label _personLabel = null!;
    private Label _regionLabel = null!;
    private Label _cultivationLabel = null!;
    private Label _statusLabel = null!;
    private Button _cultivationButton = null!;
    private bool _busy;
    private const string DemoTravelId = "travel-founder-river-ridge";

    public override async void _Ready()
    {
        try
        {
            _session = await WorldSession.OpenAsync();
        }
        catch (Exception exception)
        {
            GD.PushError(exception.ToString());
            AddChild(new Label { Text = "世界会话启动失败：" + exception.Message });
            return;
        }

        var root = new VBoxContainer
        {
            AnchorRight = 1,
            AnchorBottom = 1,
            OffsetLeft = 24,
            OffsetTop = 24,
            OffsetRight = -24,
            OffsetBottom = -24,
            SizeFlagsHorizontal = Control.SizeFlags.ExpandFill
        };
        AddChild(root);

        var title = new Label
        {
            Text = "万道长生",
            HorizontalAlignment = HorizontalAlignment.Center
        };
        title.AddThemeFontSizeOverride("font_size", 32);
        root.AddChild(title);
        root.AddChild(new Label
        {
            Text = "Godot 4.7.2 · 统一 C# 世界内核",
            HorizontalAlignment = HorizontalAlignment.Center
        });

        _dayLabel = new Label();
        _personLabel = new Label();
        _regionLabel = new Label();
        _cultivationLabel = new Label { AutowrapMode = TextServer.AutowrapMode.WordSmart };
        _statusLabel = new Label { AutowrapMode = TextServer.AutowrapMode.WordSmart };
        root.AddChild(_dayLabel);
        root.AddChild(_personLabel);
        root.AddChild(_regionLabel);
        root.AddChild(_cultivationLabel);
        root.AddChild(_statusLabel);

        AddButton(root, "推进一日 · 统一世界结算", AdvanceOneDay);
        _cultivationButton = AddButton(root, "暂停自动修炼", ToggleAutoCultivation);
        AddButton(root, "前往青岭州", StartTravel);
        AddButton(root, "中断旅行", InterruptTravel);
        AddButton(root, "恢复旅行", ResumeTravel);
        AddButton(root, "重试七日存档", RetryCheckpoint);

        root.AddChild(new Label
        {
            Text = "存档目录：" + _session.SaveLocation,
            AutowrapMode = TextServer.AutowrapMode.WordSmart
        });

        RefreshWorldView("已从本地存档恢复，或创建了首次世界。");
    }

    private static Button AddButton(VBoxContainer root, string text, Action action)
    {
        var button = new Button
        {
            Text = text,
            CustomMinimumSize = new Vector2(0, 58),
            SizeFlagsHorizontal = Control.SizeFlags.ExpandFill
        };
        button.Pressed += action;
        root.AddChild(button);
        return button;
    }

    private async void AdvanceOneDay()
    {
        if (_busy) return;
        _busy = true;
        try
        {
            var sessionResult = await _session.AdvanceOneDayAsync();
            var tick = sessionResult.Tick;
            var message = tick.Committed
                ? "世界日结算成功。"
                : "世界日结算被拒绝：" + tick.RejectionReason;
            if (sessionResult.CheckpointError is not null)
                message += "\n七日存档失败，可单独重试：" + sessionResult.CheckpointError;
            RefreshWorldView(message);
        }
        catch (Exception exception)
        {
            RefreshWorldView("推进世界日失败：" + exception.Message);
        }
        finally
        {
            _busy = false;
        }
    }

    private async void StartTravel()
    {
        if (_busy) return;
        _busy = true;
        try
        {
            var person = _session.ReadSnapshot().State.Society.People[0];
            var result = await _session.StartTravelAsync(
                DemoTravelId, [person.Id], person.RegionId, "ridge");
            RefreshWorldView(result.Committed
                ? "旅行已提交，后续路段由世界日结算推进。"
                : "旅行未能开始：" + result.RejectionReason);
        }
        catch (Exception exception)
        {
            RefreshWorldView("旅行启动失败：" + exception.Message);
        }
        finally
        {
            _busy = false;
        }
    }

    private async void InterruptTravel()
    {
        if (_busy) return;
        _busy = true;
        try
        {
            var result = await _session.InterruptTravelAsync(DemoTravelId, "玩家手动中断");
            RefreshWorldView(result.Committed
                ? "旅行已中断，人员位置与旅行记录已由领域内核更新。"
                : "中断失败：" + result.RejectionReason);
        }
        catch (Exception exception)
        {
            RefreshWorldView("中断旅行失败：" + exception.Message);
        }
        finally
        {
            _busy = false;
        }
    }

    private async void ResumeTravel()
    {
        if (_busy) return;
        _busy = true;
        try
        {
            var result = await _session.ResumeTravelAsync(DemoTravelId);
            RefreshWorldView(result.Committed
                ? "旅行已从保存的进度恢复。"
                : "恢复失败：" + result.RejectionReason);
        }
        catch (Exception exception)
        {
            RefreshWorldView("恢复旅行失败：" + exception.Message);
        }
        finally
        {
            _busy = false;
        }
    }

    private async void RetryCheckpoint()
    {
        if (_busy) return;
        _busy = true;
        try
        {
            var saved = await _session.RetryCheckpointAsync();
            RefreshWorldView(saved
                ? "七日检查点重试成功。"
                : _session.LastSaveError ?? "当前不是检查点日，无需重试。");
        }
        finally
        {
            _busy = false;
        }
    }

    private async void ToggleAutoCultivation()
    {
        if (_busy) return;
        _busy = true;
        try
        {
            var state = _session.ReadSnapshot().State;
            var person = state.Society.People.First(item => item.Active);
            var profile = state.CultivationProfileItems.First(item => item.PersonId == person.Id);
            var result = await _session.SetAutoCultivationAsync(person.Id, !profile.AutoCultivation);
            RefreshWorldView(result.Committed
                ? (profile.AutoCultivation ? "已暂停自动修炼。" : "已开启自动修炼。")
                : "自动修炼设置未提交：" + result.RejectionReason);
        }
        catch (Exception exception)
        {
            RefreshWorldView("自动修炼设置失败：" + exception.Message);
        }
        finally
        {
            _busy = false;
        }
    }

    private static string RealmName(CultivationRealm realm) => realm switch
    {
        CultivationRealm.Mortal => "凡人",
        CultivationRealm.QiRefining => "炼气",
        CultivationRealm.Foundation => "筑基",
        CultivationRealm.GoldenCore => "金丹",
        CultivationRealm.NascentSoul => "元婴",
        CultivationRealm.SpiritTransformation => "化神",
        CultivationRealm.VoidRefinement => "炼虚",
        CultivationRealm.Integration => "合体",
        CultivationRealm.Mahayana => "大乘",
        CultivationRealm.Immortal => "仙人",
        _ => "未知境界"
    };

    private async void ToggleAutoCultivation()
    {
        if (_busy) return;
        _busy = true;
        try
        {
            var state = _session.ReadSnapshot().State;
            var person = state.Society.People.First(item => item.Active);
            var profile = state.CultivationProfileItems.First(item => item.PersonId == person.Id);
            var result = await _session.SetAutoCultivationAsync(person.Id, !profile.AutoCultivation);
            RefreshWorldView(result.Committed
                ? (profile.AutoCultivation ? "已暂停自动修炼。" : "已开启自动修炼。")
                : "自动修炼设置未提交：" + result.RejectionReason);
        }
        catch (Exception exception)
        {
            RefreshWorldView("自动修炼设置失败：" + exception.Message);
        }
        finally
        {
            _busy = false;
        }
    }

    private void RefreshWorldView(string message)
    {
        var snapshot = _session.ReadSnapshot();
        var state = snapshot.State;
        var person = state.Society.People[0];
        var household = state.Society.Households[0];
        var region = state.Society.Regions.FirstOrDefault(x => x.Id == person.RegionId);
        _dayLabel.Text = $"世界纪年 · 第 {state.Society.Day} 日 · 内核修订 {snapshot.Revision}";
        _personLabel.Text = $"人物：{person.Name} · 家庭：{household.Id} · 所在地区：{person.RegionId}";
        _regionLabel.Text = region is null
            ? "地区：未找到人物所在地区"
            : $"地区：{region.Name} · 家庭人口：{household.Population} · 家庭粮食：{household.Grain}";
        var cultivation = state.CultivationProfileItems.FirstOrDefault(item => item.PersonId == person.Id);
        _cultivationLabel.Text = cultivation is null
            ? "修行：暂无修行档案"
            : $"修行：{RealmName(cultivation.Realm)} · 阶段 {cultivation.RealmStage + 1} · 修为 {cultivation.RealmProgress}" +
              $"\n根骨 {cultivation.Constitution} · 悟性 {cultivation.Comprehension} · 精力 {cultivation.Energy}/100" +
              $" · 灵石 {cultivation.SpiritStones}\n功法：{cultivation.Technique?.Name ?? "未装备"}" +
              $" · 自动修炼：{(cultivation.AutoCultivation ? "开启" : "暂停")}";
        if (cultivation is not null)
            _cultivationButton.Text = cultivation.AutoCultivation ? "暂停自动修炼" : "开启自动修炼";
        _statusLabel.Text = _session.LastSaveError is null
            ? message
            : message + "\n存档错误：" + _session.LastSaveError;
    }
}
