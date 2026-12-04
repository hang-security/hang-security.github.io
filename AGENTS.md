# 学术网站维护规范

- 首选修改 `_data/`、`_bibliography/papers.bib` 和公开资源目录。保持一个成果一条 BibTeX 记录，中英文共用路由、文件和研究关联。
- 语言键使用 `en` 和 `zh`。新界面文案同时更新两个 `_data/i18n/` 文件。中英文页面均须支持关闭 JavaScript 阅读。
- 只有明确确认可公开的内容才写入源文件。绝不猜测个人信息、论文、DOI、项目、教学、荣誉或学术服务。只把授权发布的资源放入 `assets/`。
- 新闻、荣誉、学术服务、科研项目、课程、课程资源、研究方向和学生记录使用显式公开标记 `public: true`。学生记录还需授权标记。维护时保留这些条件。
- 内部路由使用 Jekyll `relative_url`，SEO 使用 `absolute_url`，数据链接通过公共 URL 过滤器。新依赖需锁定且不得成为访客端核心内容的网络依赖。
- 修改后实际执行 `bundle exec jekyll build`。路由、交互或样式改动验证项目子路径、中英文及移动端。使用 `python3 tests/check_site.py` 检查生成的页面及链接。
- 未经所有者确认，不执行远程推送、公开仓库操作、远程设置变更或发布。

- 私有资料导入遵循 `intake/README.md`。源文件、提取内容、核验记录以及未授权资源保持在仓库之外或 `.private/`。只从已提交的公开树生成审查源码归档。
- 首页研究方向和主题在 `_data/research_interests.yml` 维护，条目使用 `public: true`。论文研究筛选使用 `_data/research.yml` 中的稳定 ID，首页方向调整时保留已关联的 ID。
- 论文标签用 BibTeX 字段 `ccf`、`jcr`、`cas`、`esi`、`award` 和 `note`，相应 `*_source` 记录版本、年份或依据。只录入经核验且可公开的标签。
- 在 `_data/publication_settings.yml` 通过 `classification_labels` 控制显示类别，以期刊或会议全称维护 `venue_classifications`。条目字段优先，`venue_classification = {false}` 停用当条的刊会默认值。三个页面共用标签组件，复制 BibTeX 的标准字段白名单应保留 `note`。
- 论文记录保存为 UTF-8，引用键保持唯一。公开书目必须同时有 `public = {true}` 与核验过的 `status`（`published`、`accepted`、`early_access` 或 `preprint`）。`language = {zh}` 或 `{en}` 可覆盖标题判断。CCF 国际目录 `A/B/C` 与高质量科技期刊目录 `T1/T2/T3` 按各自来源记录。
- `corresponding_author`、`student_author` 使用完整作者列表中的一基位置，可填多个，分别显示 `*` 和 `#`。`cofirst_author` 使用相同的作者位置，并保留站点既有的 `†` 标记。保留旧 `first_author` 的输入兼容性和位置检查。角色、语言、分级和选中标记保持在复制引用的字段白名单之外。
- 首页代表作顺序使用 `_data/publication_settings.yml` 的 `selected_order`。在改动解析逻辑后运行 `bundle exec ruby tests/test_bibliography.rb` 和构建检查。
- 论文页的「第一/通信作者」筛选复用 BibTeX 作者列表与 `owner_aliases`。作者排在首位、列在 `cofirst_author` 中或列在 `corresponding_author` 中，任一条件成立即可。三者均须匹配站点所有者。无需填写 `first_author`。
- `_data/publication_settings.yml` 的 `legacy_supervisor_first_keys` 记录曾将 `cofirst_author` 用于“导师第一作者”标记的论文引用键。筛选这些条目时，只检查实际作者顺序和 `corresponding_author`。例如 TCC 条目 `Liu2024TCC` 继续保留原作者信息与显示标记。
