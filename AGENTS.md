# 学术网站维护规范

- 首选修改 `_data/`、`_bibliography/papers.bib` 和公开资源目录。保持一个成果一条 BibTeX 记录，中英文共用路由、文件和研究关联。
- 语言键使用 `en` 和 `zh`。新界面文案同时更新两个 `_data/i18n/` 文件。中英文页面均须支持关闭 JavaScript 阅读。
- 只有明确确认可公开的内容才写入源文件。绝不猜测个人信息、论文、DOI、项目、教学、荣誉或学术服务。只把授权发布的资源放入 `assets/`。
- 新闻、荣誉、学术服务、科研项目、课程、课程资源、研究方向和学生记录使用显式公开标记 `public: true`。学生记录还需授权标记。维护时保留这些条件。
- 内部路由使用 Jekyll `relative_url`，SEO 使用 `absolute_url`，数据链接通过公共 URL 过滤器。新依赖需锁定且不得成为访客端核心内容的网络依赖。
- 修改后实际执行 `bundle exec jekyll build`。路由、交互或样式改动按 README 验证项目子路径、中英文及移动端。
- 未经所有者确认，不执行远程推送、公开仓库操作、远程设置变更或发布。

- 私有资料导入遵循 `intake/README.md`。源文件、提取内容、核验记录以及未授权资源保持在仓库之外或 `.private/`。只从已提交的公开树生成审查源码归档。
- 研究方向用 `summary` 写首页短文，用 `description` 写研究页正文。可用 `keywords` 和稳定的研究 ID 关联已公开成果。
- 论文标签用 BibTeX 字段 `ccf`、`jcr`、`cas`、`esi`、`award` 和 `note`，相应 `*_source` 记录版本、年份或依据。只录入经核验且可公开的标签。
- 在 `_data/publication_settings.yml` 通过 `classification_labels` 控制显示类别，以期刊或会议全称维护 `venue_classifications`。条目字段优先，`venue_classification = {false}` 停用当条的刊会默认值。README 提供可复制的完整示例。三个页面共用标签组件，复制 BibTeX 的标准字段白名单应保留 `note`。
