# Unity 世界会话与存档接入

## 本次实现边界

本分支增加 `WorldSessionService`，作为 Unity 应用层与唯一权威世界内核之间的会话边界：

- 新游戏通过 `WorldSessionService.StartNew` 创建会话。
- 继续游戏通过 `WorldSessionService.LoadLatestAsync` 读取最新有效检查点。
- Unity 页面只读取 `Kernel.ReadSnapshot()` / `Kernel.State` 的领域数据，不把人物、人口、经济或地区状态复制成第二份权威状态。
- 每次游戏日推进必须调用统一内核；只有 `RunWorldTick` 原子提交成功后，才尝试存档。
- 第 7、14、21……个游戏日生成检查点，不按现实时间计时。
- 存档失败与世界日结算结果分开报告；UI 不得把已提交的世界日伪报为回滚。失败后可调用 `RetryCheckpointAsync` 重试，不重复推进世界。
- 载入后内存内核的 Revision 从零开始，因此会话层保留检查点 Revision 偏移，保证后续检查点链严格递增。
- 只暴露最新检查点恢复入口，不提供历史回档接口。

## Unity 客户端接线约定

Unity 的启动流程应当是：

1. 使用平台持久化目录构造存储适配器。
2. 若已有存档，等待 `LoadLatestAsync` 成功后再开放世界操作；若没有存档，创建初始世界并启动新会话。
3. 页面通过应用服务发出命令，禁止 UI、Prefab、MonoBehaviour 或 Scene 自行修改领域数据。
4. 世界日推进完成后刷新视图；第七日检查点成功后再显示“已保存”。
5. 退出或切换场景时不销毁权威世界状态；场景只负责展示和输入。

Unity 适配层的文件系统根目录应由 Unity 提供的 `Application.persistentDataPath` 注入，不得在领域层硬编码平台路径。Unity API 只能在 Unity 主线程调用；存档文件 I/O 可由基础设施异步执行。

## 必须先解决的运行时兼容门槛

当前 `Wandao.Domain.csproj` 和 `Wandao.Infrastructure.csproj` 目标为 `.NET 8`。Unity 项目不能被假定可直接加载任意 `.NET 8` 程序集；目标 Unity 版本及其 API Compatibility Level 必须先确定，并验证目标框架兼容性。

因此本次提交建立并测试了 Unity 可调用的会话边界，但没有伪称已生成可直接放入 Unity 的 DLL 或完成 Unity Editor/Android 构建。下一步先做兼容性迁移：

1. 明确项目使用的 Unity LTS/Unity 6 具体版本与 API Compatibility Level。
2. 将领域层依赖收敛到 Unity 可支持的目标框架；处理语言特性与 BCL API 差异。
3. 将文件存储接口与平台实现分离：Unity 端注入 `Application.persistentDataPath`，并采用目标 Unity 版本可用的 JSON/二进制序列化实现。
4. 在普通 .NET 测试与 Unity Editor 测试中对同一组存档夹具做往返一致性验证。
5. 最后接入场景导航与旅行页面；场景加载不能创建新人物或重置世界。

## 验收不变量

- 存档恢复后人物、家庭、人口、地区、经济账本、事件、任务和旅行状态保持原 ID 与状态。
- 同一检查点重复保存是幂等操作，不产生第二个分叉。
- 非第七日不产生自动检查点。
- 存档损坏、校验失败或迁移失败时，不覆盖最后一个有效检查点。
- 存档恢复不会触发转生、散功、重修或任何人物成长结算。
- 旅行与跨页面切换只改变视图/导航状态；人物位置变化只能由领域命令提交。
- 七日检查点保存的是整个世界状态，而非只保存主角资料。

## 技术依据

采用显式、最小化、版本化的数据结构，并避免将权威状态重复存入场景对象。参照 Unity 官方序列化建议：
https://docs.unity.cn/Manual/script-serialization-best-practices.html
