# Hang Liu · 刘行

Personal academic homepage of Hang Liu, covering applied cryptography, secure and trusted data circulation, and vehicular data security and privacy.

[English homepage](https://hang-security.github.io/) · [中文主页](https://hang-security.github.io/zh/)

## Google Analytics 4

### 配置

在 `_config.yml` 修改 `analytics.measurement_id`，填入 GA4 网页数据流的衡量 ID。将 `analytics.enabled` 设为 `true` 启用，设为 `false` 或清空 ID 即可停用。提交到 `main` 后由 GitHub Actions 重建网站。

统计仅在与 `analytics.production_origin` 匹配的正式网站根路径和生产构建上启用。访客从页脚「隐私与访问统计」管理同意状态。每次加载实际页面时记录一次浏览，首页锚点滚动无需发送浏览事件。统计只使用公开的论文信息和筛选类别，页面地址使用对应的公开路径，来源使用域名。

### 在 GA4 中检查数据

1. 在 [Google Analytics](https://analytics.google.com/) 选择对应的媒体资源。进入「管理 → 数据流」，核对网页流的衡量 ID。
2. 在正式网站同意访问统计，打开英文或中文论文页并点击一篇论文的 DOI。进入「报告 → 实时」，查看最近 30 分钟的活跃用户、`page_view` 和 `paper_doi_click`。点击事件名称可查看收到的参数。验证时请选择未被内部流量规则排除的设备。
3. 在「报告 → 互动 → 网页和屏幕」查看页面浏览量、活跃用户与互动时长。在「报告 → 互动 → 事件」查看 `paper_doi_click`、`paper_pdf_click`、`paper_code_click` 和 `bibtex_copy` 等事件。常规报告通常需要 24–48 小时处理，实时报告可以先用来确认接入。

[实时报告说明](https://support.google.com/analytics/answer/9271392)

### 注册论文事件维度

进入「管理 → 数据展示 → 自定义定义 → 创建自定义维度」，为每个下面的事件参数创建一项维度，将范围设为「事件」。维度名称可自行选择，事件参数需与表中一致。

| 事件参数 | 含义 |
| --- | --- |
| `paper_id` | BibTeX 引用键 |
| `venue` | 已配置的期刊或会议简称，缺失时使用刊会名称 |
| `publication_year` | 出版年份，缺失时为 `unknown` |
| `ccf_rank` | CCF 类别，未分级时为 `unclassified` |

[Google 官方自定义维度说明](https://support.google.com/analytics/answer/14239696)

### 增强型衡量与广告设置

Google tag 在单独的空文档中记录页面浏览，学术互动由站点发送自定义事件。建议在「管理 → 数据流 → 网页流」关闭「增强型衡量」，尤其是历史记录变化、出站点击、文件下载、站内搜索和表单互动。若属性中曾按原始自动事件创建同名事件，请检查「管理 → 事件」中的规则，避免重复计数。

在「管理 → 数据收集」确认 Google Signals 和用户提供的数据收集处于关闭状态。站点的 Google tag 已关闭 Signals 和广告个性化，并拒绝广告存储及广告用户数据授权。

[增强型衡量说明](https://support.google.com/analytics/answer/9216061) · [Google Signals 设置](https://support.google.com/analytics/answer/9445345)

### 排除本人维护流量

在日常维护的浏览器中，从页脚拒绝或撤回访问统计同意，或使用本地预览。若要在 GA4 按固定 IP 排除流量，进入网页流的「配置代码设置 → 显示更多 → 定义内部流量」，添加 IP 规则。再进入「管理 → 数据过滤器」配置内部流量过滤器，先用「测试」状态核对匹配结果，再按需设为「启用」。启用后被排除的数据无法补回。

[内部流量过滤说明](https://support.google.com/analytics/answer/10104470)
