# 豆包宿主专有

这些 skill 由豆包客户端内置或云端同步，**不能拷到别的宿主**。在这里只登记名字和作用，避免以后重复找、重复装。

- **安装方式**：客户端 → 头像 → 设置 → 技能 → 我的技能
- **同步机制**：这批是云端记录（`SYNCED_SKILL`），只删磁盘文件无效，必须在界面删，否则客户端启动会补回来
- **不可移植原因**：工具名、鉴权、卡片协议都是豆包私有的

| skill | 作用 | 备注 |
| --- | --- | --- |
| `lark-doc` / `lark-base` / `lark-drive` / `lark-im` / `lark-mail` | 飞书文档、多维表格、云空间、消息、邮件 | 依赖豆包侧的飞书 OAuth |
| `word` / `ppt` / `sheet` / `pdf` / `html` | Office 与 PDF 生成、在线 HTML 交付 | 交付链路绑死豆包 |
| `doubao-creative-design` / `doubao-creative-video` | 文生图、海报、详情页、视频生成 | 覆盖了绝大多数第三方 design skill |
| `browser-use-automation` / `computer-use-automation` | 网页与桌面自动化 | plane 参数是豆包私有协议 |
| `doubao-cron-scheduler` | 定时任务 | 只调度豆包侧任务 |
| `qixin-company-intelligence` / `notion-operations` / 地图 / 出行 | 企业查询、Notion、地理与出行 | 均为 MCP connector |

清理清单见 `D:\AI\doubao_1\技能清理清单.md`：62 条里保留 1 条 `career-ops`，其余与上表重叠的都可以删。