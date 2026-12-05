using System;
using System.Linq;
using Wandao.Domain;
using Wandao.UnityRuntime.Persistence;
using UnityEngine;

namespace Wandao.UnityRuntime
{
    /// <summary>
    /// Touch-friendly first-run dashboard. This is intentionally a thin view over the
    /// authoritative kernel; all state changes go through WorldKernelHost.
    /// </summary>
    public sealed class WorldDashboard : MonoBehaviour
    {
        private Vector2 _scroll;
        private string _notice = "世界会话正在初始化……";
        private GUIStyle _title;
        private GUIStyle _heading;
        private GUIStyle _body;
        private GUIStyle _button;

        private void OnGUI()
        {
            EnsureStyles();
            var margin = Mathf.Max(12f, Screen.width * 0.035f);
            GUILayout.BeginArea(new Rect(margin, margin, Screen.width - margin * 2,
                Screen.height - margin * 2), GUI.skin.box);

            GUILayout.Label("万道长生", _title);
            GUILayout.Label("真实人物 · 家庭 · 地区 · 经济 · 修行 · 旅行", _body);
            GUILayout.Space(8);

            var host = WorldKernelHost.Instance;
            if (host == null || !host.IsReady)
            {
                GUILayout.Label(WorldSessionBootstrap.LastError ?? "世界尚未就绪", _heading);
                GUILayout.EndArea();
                return;
            }

            var state = host.ReadWorldState();
            GUILayout.Label("世界纪年 · 第 " + state.Society.Day + " 日", _heading);
            GUILayout.Label("人物 " + state.Society.People.Count +
                " 人    家庭 " + state.Society.Households.Count +
                " 户    地区 " + state.Society.Regions.Count + " 州", _body);

            GUILayout.Space(8);
            GUILayout.BeginHorizontal();
            if (GUILayout.Button("推进一日", _button, GUILayout.Height(48)))
            {
                var result = host.AdvanceOneDay();
                _notice = result.Committed
                    ? "世界已推进至第 " + result.State.Society.Day + " 日"
                    : "结算未提交：" + result.RejectionReason;
            }
            if (GUILayout.Button("重试存档", _button, GUILayout.Height(48)))
            {
                try
                {
                    var checkpoint = host.RetryCheckpoint();
                    _notice = checkpoint == null
                        ? "当前不是七日存档日"
                        : "检查点已保存：" + checkpoint.Id;
                }
                catch (Exception exception)
                {
                    _notice = "存档重试失败：" + exception.Message;
                }
            }
            GUILayout.EndHorizontal();

            if (!string.IsNullOrEmpty(host.LastCheckpointError))
                GUILayout.Label("存档异常：" + host.LastCheckpointError, _body);
            GUILayout.Label(_notice, _body);
            GUILayout.Space(8);

            _scroll = GUILayout.BeginScrollView(_scroll);
            GUILayout.Label("人物档案", _heading);
            foreach (var person in state.Society.People)
            {
                GUILayout.BeginVertical(GUI.skin.box);
                GUILayout.Label(person.Name + "  ·  " + person.Id, _body);
                GUILayout.Label("所在地区：" + person.RegionId +
                    "    精力：" + person.Energy +
                    "    等级：" + person.Level, _body);
                var cultivation = state.CultivationProfileItems
                    .FirstOrDefault(item => item.PersonId == person.Id);
                if (cultivation != null)
                    GUILayout.Label("修行：" + cultivation.Realm +
                        "    境界进度：" + cultivation.RealmProgress +
                        "    灵石：" + cultivation.SpiritStones, _body);
                GUILayout.EndVertical();
            }

            var founder = state.Society.People.FirstOrDefault(person => person.Id == "person-founder-001");
            var activeJourney = state.WorldTravelItems.FirstOrDefault(item =>
                item.Status == WorldTravelStatus.Traveling || item.Status == WorldTravelStatus.Interrupted);
            if (founder != null && activeJourney == null && founder.RegionId == "river")
            {
                if (GUILayout.Button("启程前往青岭州", _button, GUILayout.Height(44)))
                {
                    var id = Guid.NewGuid().ToString("N");
                    var result = host.StartTravel("unity-travel-start-" + id,
                        "journey-" + id, new[] { founder.Id }, founder.RegionId, "ridge");
                    _notice = result.Committed ? "已经启程，旅途进度将随世界日推进" :
                        "出发失败：" + result.RejectionReason;
                }
            }
            else if (activeJourney != null)
            {
                if (activeJourney.Status == WorldTravelStatus.Traveling &&
                    GUILayout.Button("中断当前旅行", _button, GUILayout.Height(44)))
                {
                    var result = host.InterruptTravel("unity-travel-interrupt-" + Guid.NewGuid().ToString("N"),
                        activeJourney.Id, "玩家主动中断");
                    _notice = result.Committed ? "旅行已中断，位置与剩余路程已保留" :
                        "中断失败：" + result.RejectionReason;
                }
                else if (activeJourney.Status == WorldTravelStatus.Interrupted &&
                    GUILayout.Button("恢复当前旅行", _button, GUILayout.Height(44)))
                {
                    var result = host.ResumeTravel("unity-travel-resume-" + Guid.NewGuid().ToString("N"),
                        activeJourney.Id);
                    _notice = result.Committed ? "旅行已从中断位置恢复" :
                        "恢复失败：" + result.RejectionReason;
                }
            }

            GUILayout.Label("地区", _heading);
            foreach (var region in state.Society.Regions)
                GUILayout.Label(region.Name + "  ·  粮仓 " + region.Warehouse +
                    "  ·  市价 " + region.Price, _body);

            GUILayout.Label("旅行记录", _heading);
            if (state.WorldTravelItems.Count == 0)
                GUILayout.Label("暂无旅行记录", _body);
            foreach (var travel in state.WorldTravelItems)
                GUILayout.Label(travel.Id + "  ·  " + travel.OriginRegionId +
                    " → " + travel.DestinationRegionId + "  ·  " + travel.Status, _body);

            GUILayout.Label("存档位置：应用私有持久目录 / Wandao / WorldSaves", _body);
            GUILayout.EndScrollView();
            GUILayout.EndArea();
        }

        private void EnsureStyles()
        {
            if (_title != null) return;
            _title = new GUIStyle(GUI.skin.label)
            {
                fontSize = Mathf.Clamp(Screen.width / 18, 24, 38),
                fontStyle = FontStyle.Bold,
                alignment = TextAnchor.MiddleCenter
            };
            _heading = new GUIStyle(GUI.skin.label)
            {
                fontSize = Mathf.Clamp(Screen.width / 30, 17, 23),
                fontStyle = FontStyle.Bold,
                wordWrap = true
            };
            _body = new GUIStyle(GUI.skin.label)
            {
                fontSize = Mathf.Clamp(Screen.width / 40, 14, 19),
                wordWrap = true
            };
            _button = new GUIStyle(GUI.skin.button)
            {
                fontSize = Mathf.Clamp(Screen.width / 40, 15, 20),
                wordWrap = true
            };
        }
    }
}
