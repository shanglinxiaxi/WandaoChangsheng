using Godot;

namespace Wandao.GodotClient;

public partial class Main : Control
{
    private Label _dayLabel = null!;
    private Label _statusLabel = null!;
    private int _displayDay = 1;

    public override void _Ready()
    {
        var root = new VBoxContainer
        {
            AnchorRight = 1,
            AnchorBottom = 1,
            OffsetLeft = 28,
            OffsetTop = 28,
            OffsetRight = -28,
            OffsetBottom = -28,
            SizeFlagsHorizontal = Control.SizeFlags.ExpandFill
        };
        AddChild(root);

        var title = new Label
        {
            Text = "万道长生",
            HorizontalAlignment = HorizontalAlignment.Center,
            AddThemeFontSizeOverride = { ["font_size"] = 32 }
        };
        root.AddChild(title);

        var subtitle = new Label
        {
            Text = "Godot 4.7.2 · 世界模拟客户端",
            HorizontalAlignment = HorizontalAlignment.Center
        };
        root.AddChild(subtitle);

        _dayLabel = new Label
        {
            Text = "纪年 · 第 1 日",
            HorizontalAlignment = HorizontalAlignment.Center
        };
        root.AddChild(_dayLabel);

        _statusLabel = new Label
        {
            Text = "客户端框架已启动，正在接入统一 C# 世界内核。",
            AutowrapMode = TextServer.AutowrapMode.WordSmart
        };
        root.AddChild(_statusLabel);

        AddSection(root, "世界", "河谷州  ·  青岭州");
        AddSection(root, "人物", "沈长生  ·  家庭与人物档案");
        AddSection(root, "社会", "人口  ·  就业  ·  土地  ·  势力");
        AddSection(root, "经济", "市场  ·  订单  ·  债务  ·  财政");
        AddSection(root, "修行", "境界  ·  功法  ·  师徒  ·  历练");

        var advance = new Button
        {
            Text = "推进一日（界面冒烟测试）",
            CustomMinimumSize = new Vector2(0, 64),
            SizeFlagsHorizontal = Control.SizeFlags.ExpandFill
        };
        advance.Pressed += AdvanceDisplayDay;
        root.AddChild(advance);

        var note = new Label
        {
            Text = "注意：当前按钮只验证客户端交互，不推进真实世界状态。正式接入后由领域内核统一结算。",
            AutowrapMode = TextServer.AutowrapMode.WordSmart
        };
        root.AddChild(note);
    }

    private static void AddSection(VBoxContainer root, string heading, string detail)
    {
        var panel = new PanelContainer();
        var column = new VBoxContainer();
        column.AddChild(new Label { Text = heading });
        column.AddChild(new Label
        {
            Text = detail,
            AutowrapMode = TextServer.AutowrapMode.WordSmart
        });
        panel.AddChild(column);
        root.AddChild(panel);
    }

    private void AdvanceDisplayDay()
    {
        _displayDay++;
        _dayLabel.Text = $"纪年 · 第 {_displayDay} 日（仅界面测试）";
        _statusLabel.Text = "触屏按钮响应正常；世界结算尚未接入。";
    }
}
