# 个人学术网站维护指南

在 GitHub 的 **Code** 页面打开对应文件，点击铅笔图标，编辑后选择 **Commit changes**。改动多个文件时，在提交窗口创建一个分支，将相关改动放在同一个 Pull Request 中，核对后合并到 `main`。上传文件用 **Add file → Upload files**。每次提交到 `main` 后，在 **Actions → Deploy academic website** 查看结果。构建通过后，GitHub Pages 会更新。

下面的中文引导文字、日期和数字仅用于说明格式。复制后先换成已经核验并获准公开的实际信息。编辑原文件中的键，保留缩进，避免新增同名键。空列表写成 `[]`，加入第一条时用下面的 `- public` 列表替换 `[]`。

## GitHub 网页编辑入口

使用仓库所有者账号打开链接，编辑后点 **Commit changes**。需要同时更新内容和资源授权时，可先提交到同一个编辑分支，再合并到 `main`。内容检查通过后，正式网站会自动更新。

| 内容 | 编辑入口 |
| --- | --- |
| 姓名、简介、任职、联系方式、照片与 CV 路径 | [编辑个人资料](https://github.com/hang-security/hangliu.github.io/edit/main/_data/profile.yml) |
| 研究方向 | [编辑 Research](https://github.com/hang-security/hangliu.github.io/edit/main/_data/research.yml) |
| 论文及专利、代表作顺序 | [编辑 BibTeX](https://github.com/hang-security/hangliu.github.io/edit/main/_bibliography/papers.bib) · [编辑代表作顺序](https://github.com/hang-security/hangliu.github.io/edit/main/_data/publication_settings.yml) |
| 新闻、科研项目、课程 | [编辑新闻](https://github.com/hang-security/hangliu.github.io/edit/main/_data/news.yml) · [编辑项目](https://github.com/hang-security/hangliu.github.io/edit/main/_data/projects.yml) · [编辑教学](https://github.com/hang-security/hangliu.github.io/edit/main/_data/teaching.yml) |
| 荣誉和学术服务 | [编辑荣誉](https://github.com/hang-security/hangliu.github.io/edit/main/_data/awards.yml) · [编辑学术服务](https://github.com/hang-security/hangliu.github.io/edit/main/_data/services.yml) |
| 学生、招生及合作 | [编辑学生及机会](https://github.com/hang-security/hangliu.github.io/edit/main/_data/students.yml) |
| 公开照片及 PDF、邮件与资源授权 | [上传图片](https://github.com/hang-security/hangliu.github.io/upload/main/assets/img) · [上传 PDF](https://github.com/hang-security/hangliu.github.io/upload/main/assets/pdf) · [编辑发布授权](https://github.com/hang-security/hangliu.github.io/edit/main/_data/release.yml) |

## 个人资料

**简介、职称、学校、邮箱、学术平台**均在 `_data/profile.yml`。按需替换对应字段。

```yaml
biography:
  en: "Approved introduction in English."
  zh: "已确认的中文个人简介。"
title: {en: "英文职称", zh: "中文职称"}
institution: {en: "英文学校名", zh: "中文学校名"}
affiliation: {en: "英文学院名", zh: "中文学院名"}
email: "替换为已获准公开的邮箱"
links:
  scholar:
  dblp:
  orcid:
  github:
  researchgate:
  institution:
```

`title` 填职称，`institution` 填学校，`affiliation` 填学院或系。职称和学校均需填写 `en` 和 `zh`，学院或系可以留空。网站已启用已确认任职的发布模式，日常更新任职资料时保留 `_data/release.yml` 中的 `identity_confirmed: true` 和 `basic_profile_approved: false`。公布或更换邮箱时，在同一文件的 `approved_email` 同步填入公开邮箱。学术平台填真实的 `https://` 主页，未知项留空。

**照片**上传至 `assets/img/portrait.jpg`。在 `_data/profile.yml` 更新以下字段，宽高填写原图像素。**CV** 上传公开版至 `assets/pdf/cv.pdf`，填写 `cv_pdf`。公开版 PDF 链接显示在个人信息栏。首页简介的博士背景直接写在 `biography` 中，原有 `education` 和 `experience` 继续保存在数据中。旧版中英文 CV 地址会跳转至对应首页。

```yaml
photo:
  path: /assets/img/portrait.jpg
  width: 600
  height: 800
cv_pdf: /assets/pdf/cv.pdf
```

在 `_data/release.yml` 的现有 `approved_assets` 下，为每个获准文件加入如下条目，保留原有 favicon 及站点图标条目。替换图片或 PDF 后，重新计算 SHA-256 并更新对应条目。macOS 使用 `shasum -a 256 文件路径`，Linux 使用 `sha256sum 文件路径`，Windows PowerShell 使用 `Get-FileHash -Algorithm SHA256 文件路径`。网页只保留同一路径的当前资源。旧版本仍可从 Git 历史读取，因此上传前请检查资料内容和元数据。

```yaml
  /assets/img/portrait.jpg: "替换为照片的64位小写SHA-256"
  /assets/pdf/cv.pdf: "替换为公开CV的64位小写SHA-256"
```

## 论文及专利

在同一份 `_bibliography/papers.bib` 中维护所有论文。保存为 UTF-8，给每篇论文使用唯一引用键，作者按照正式顺序使用 `and` 分隔。期刊使用 `@article`，会议使用 `@inproceedings`。已经核验并获准公开的记录填写 `public = {true}` 及具体 `status`。未公开稿件留在仓库之外。

- 已正式发表填 `published`，并填写可核验的出版年份及已有卷期页码。
- 已录用填 `accepted`，未知年份和卷期留空。确认网络首发后改为 `early_access`，可填写核验过的在线日期 `date = {YYYY-MM-DD}`。预印本使用 `preprint`。
- `language = {zh}` 或 `{en}` 可覆盖标题判断。中文标题、作者和刊名保留原文。
- `corresponding_author`（`*`）、`cofirst_author`（`†`）、`student_author`（`#`）填已确认的作者序号，从 1 开始，多位用逗号分隔。同一人可拥有多个标记。旧 `first_author` 仍可保留，页面省略普通第一作者符号。
- 构建日志会指出文件、行号（可定位时）、引用键和错误字段。遇到 DOI 重复时，在已有记录上更新。

以下模板应替换为真实信息后再提交。

```bibtex
% 英文期刊，学生第一作者，本人第二作者和通信作者，两位共同第一作者
@article{EnglishJournalKey,
  title = {Approved English Title},
  author = {Student Name and Liu, Hang and Other Author},
  journal = {Verified Journal},
  year = {2026},
  status = {published},
  public = {true},
  language = {en},
  ccf = {A},
  ccf_source = {填写CCF推荐国际学术刊物目录版本},
  student_author = {1},
  corresponding_author = {2},
  cofirst_author = {1,2}
}

% 中文期刊，本人为通信作者
@article{ChineseJournalKey,
  title = {已核验的中文论文题目},
  author = {其他作者 and 刘行},
  journal = {中文期刊全称},
  year = {2026},
  volume = {1},
  number = {1},
  pages = {1--12},
  public = {true},
  status = {published},
  language = {zh},
  corresponding_author = {2},
  ccf = {T1},
  ccf_source = {填写计算领域高质量科技期刊分级目录版本}
}

% 国际会议论文
@inproceedings{ConferenceKey,
  title = {Approved Conference Paper},
  author = {Hang Liu and Other Author},
  booktitle = {Official Conference Proceedings},
  year = {2026},
  public = {true},
  status = {published}
}

% 已录用，且获准公开书目信息
@article{AcceptedKey,
  title = {Approved Accepted Paper Title},
  author = {Hang Liu and Other Author},
  journal = {Verified Journal},
  public = {true},
  status = {accepted}
}

% 网络首发，卷期及页码待分配
@article{OnlineFirstKey,
  title = {Approved Online-First Paper},
  author = {Hang Liu and Other Author},
  journal = {Verified Journal},
  date = {2026-01-20},
  public = {true},
  status = {early_access}
}
```

专利继续使用 `@patent`。公开专利填 `status = {published}`，并按官方状态选择 `patent_status = {granted}` 或 `{application}`。专利展示在 Research。

在 `_data/publication_settings.yml` 用 BibTeX 引用键维护代表作和首页顺序，列表靠前的先显示。首页展示篇数可通过 `_config.yml` 的 `home_publications_limit` 调整。由旧条目的 `selected = {true}` 设置过的代表作，在移除时要同步清理该字段。用 `owner_aliases` 扩展姓名拼法。用 `research` 关联 `_data/research.yml` 中的方向 ID。

```yaml
selected_order:
  - EnglishJournalKey
  - ConferenceKey
  - ChineseJournalKey
```

完整论文页先按年份倒序，再按以下顺序排列同年论文：本人第一作者且刊会为 CCF A 或 T1、本人第一作者的其他论文、本人通信作者或学生第一作者、本人其他署名论文。最后一组也优先显示 CCF A 或 T1。第一作者由 `author` 的顺序识别，学生第一作者须显式填写 `student_author = {1}`。CCF 标签的显示开关只控制页面标签，首页代表作顺序仍由 `selected_order` 管理。

本地论文 PDF 放入 `assets/pdf/`，加入 `approved_assets` 并在 BibTeX 填根路径。获准使用的外部 PDF 或专利文件链接在 `_data/release.yml` 的 `approved_document_urls` 加入完整网址。先用官方页面核对 DOI、年份、作者和卷期。

## 论文等级与成果标签

在 `_bibliography/papers.bib` 的相应条目中按需增加字段。示例刊名与档次仅说明格式。上线前以适用的正式目录、年份和实际获奖记录为准。CCF 国际推荐目录使用 `A`、`B`、`C`，高质量科技期刊分级目录使用 `T1`、`T2`、`T3`。JCR 分区使用 `Q1–Q4`，中科院分区使用 `1–4`。ESI 高被引填写 `highly_cited`，`award` 和 `note` 填公开文字。可用 `ccf_source`、`jcr_source`、`cas_source`、`esi_source`、`award_source`、`note_source` 记录对应依据。带依据的标签可悬停查看，读屏也能读到依据。

```bibtex
@article{ExampleKey,
  title = {填写真实论文题目},
  author = {填写正式作者列表},
  journal = {Example Journal},
  year = {2026},
  status = {published},
  public = {true},
  ccf = {A},
  ccf_source = {填写目录名称和版本},
  jcr = {Q1},
  jcr_source = {填写JCR年度和学科分类},
  cas = {1},
  cas_source = {填写分区表年度和学科范围},
  esi = {highly_cited},
  esi_source = {填写核验年月},
  award = {Best Paper Award},
  award_source = {填写颁奖机构、年份或依据},
  note = {填写可公开的标准引用备注}
}
```

在 `_data/publication_settings.yml` 的 `venue_labels` 维护刊会名称与简称徽标的映射，在 `venue_citations` 用徽标简称设置旁边的斜体刊会缩写，例如 `TIFS: "IEEE Trans. Inf. Forensics Secur."`。中文刊名按原名显示。复制 BibTeX 时保留原有 `journal` 或 `booktitle`。`venue_classifications` 可用刊会名称或已映射的简称设置默认标签。用 `cas_top: true` 在分区后显示 Top，单篇可用 `cas_top = {true}` 或 `{false}` 指定。用 `show_ccf: false` 仅隐藏该刊会的 CCF 标签，原有等级数据仍参与排序。只有启用的类别显示，可将 `classification_labels` 改成 `[ccf]` 或 `[]`。逐篇填写的分类优先。条目里加 `venue_classification = {false}` 可禁用该条的刊会默认配置。获奖、ESI 和备注按论文维护。复制 BibTeX 时保留标准 `note`，分类标签和依据仅用于页面。

```yaml
classification_labels: [ccf, jcr, cas, esi, award, note]
venue_classifications:
  "Example Journal":
    jcr: Q1
    jcr_source: "填写JCR年度及学科分类"
    cas: 1
    cas_top: true
    cas_source: "填写分区表年度及学科范围"
  "Example Conference":
    ccf: A
    ccf_source: "填写CCF目录版本"
```

## 新闻、项目、教学与学术活动

**新闻 · `_data/news.yml`**。首页自动选日期最新的 3 条。没有新闻时保留 `[]`。添加第一条新闻时，把 `[]` 替换为下面的列表条目。

```yaml
- public: true
  date: "2026-01-01"
  text: {en: "Approved announcement.", zh: "经过确认的新闻正文。"}
```

**科研项目 · `_data/projects.yml`**。在研用 `ongoing`，结题用 `completed`。起止时间按真实情况填写。

```yaml
- public: true
  title: {en: "Approved project title", zh: "获准公开的项目名称"}
  category: {en: "Project category", zh: "项目类别"}
  source: {en: "Funder", zh: "项目来源"}
  start: "2026-01"
  end:
  role: {en: "Confirmed role", zh: "已确认的承担角色"}
  status: ongoing
  research: [applied-cryptography]
```

**教学 · `_data/teaching.yml`**。课程与资料分别授权。仅需列表时使用 `page: false`，独立课程页改为 `true`。

```yaml
- public: true
  slug: course-slug
  page: false
  title: {en: "Official course title", zh: "官方课程名称"}
  code: "实际课程编号"
  credits: 3
  term: {en: "Confirmed term", zh: "已确认学期"}
  audience: {en: "Confirmed audience", zh: "已确认授课对象"}
  description: {en: "Approved course description.", zh: "获准公开的课程简介。"}
  resources: []
```

**学术服务 · `_data/services.yml`**。期刊审稿用 `journals`，会议审稿用 `conferences`，其他学术服务用 `academic`，学会会员用 `memberships`。

```yaml
- public: true
  category: journals
  title: {en: "Journal reviewing", zh: "期刊审稿"}
  organization: {en: "Verified journal title", zh: "已确认的期刊名称"}
  date: "2026"
```

**荣誉 · `_data/awards.yml`**。

```yaml
- public: true
  title: {en: "Official award name", zh: "正式荣誉名称"}
  organization: {en: "Awarding institution", zh: "颁发单位"}
  date: "2026"
```

未公开的论文、原始简历、内部资料及未获授权的资源请保留在仓库之外。任何人都可以读取公开仓库的源码及提交历史，`public` 字段只影响网站展示和发布检查。

## 首页布局与导航

`_config.yml` 的 `home_layout` 可设为 `a`（桌面双栏）或 `b`（桌面顶部个人资料）。两种布局共用数据、锚点和详情页，手机端都采用单栏。导航根据已公开内容更新。首页展示已公开的荣誉，三条起加入导航。学生需在 `_data/students.yml` 启用 `enabled` 和 `show_on_home`。达到三条已授权学生记录或已公开成果（合计）后加入导航。

`/publications/` 保留完整检索，`/research/` 保留研究详情与公开专利。现有新闻、教学及荣誉服务路由继续按公开内容生成，中英文旧 CV 链接仍返回各自首页。维护首页研究短文用 `summary`，详情用 `description`。

## 构建与排查

在 **Settings → Pages → Build and deployment**，发布源使用 **GitHub Actions**。本站保留 `_config.yml` 的 `url` 和 `baseurl` 为空，由工作流读取 Pages 的正式域名和仓库子路径。改名后可在 Actions 中重新运行发布流程，使链接和资源路径随新地址重新生成。当前入口为 [GitHub Pages 网站](https://hang-security.github.io/)。在 Actions 打开失败的运行，展开第一个报错步骤，按提示核对 YAML 缩进、BibTeX 状态、路径和文件授权。修正并提交到 `main` 后会自动重试。也可在工作流页面使用 **Run workflow**。

本地需使用 `.ruby-version` 指定的 Ruby。在仓库根目录执行以下命令。

```sh
bundle install
bundle exec jekyll serve
```

浏览器打开 `http://127.0.0.1:4000/`。
