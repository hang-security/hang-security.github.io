# 刘行个人学术网站维护指南

在 GitHub 的 **Code** 页面打开对应文件，点击铅笔图标，编辑后选择 **Commit changes**。改动多个文件时，在提交窗口创建一个分支，将相关改动放在同一个 Pull Request 中，核对后合并到 `main`。上传文件用 **Add file → Upload files**。每次提交到 `main` 后，在 **Actions → Deploy academic website** 查看结果。构建通过后，GitHub Pages 会更新。

下面的中文引导文字、日期和数字仅用于说明格式。复制后先换成已经核验并获准公开的实际信息。编辑原文件中的键，保留缩进，避免新增同名键。空列表写成 `[]`，加入第一条时用下面的 `- public` 列表替换 `[]`。

## 个人资料

**简介、职称、学校、邮箱、学术平台**均在 `_data/profile.yml`。按需替换对应字段。

```yaml
biography:
  en: "Approved introduction in English."
  zh: "已确认的中文个人简介。"
title: {en: "英文职称", zh: "中文职称"}
institution: {en: "英文学校名", zh: "中文学校名"}
affiliation: {en: "英文学（院）名", zh: "中文学院名"}
email: "替换为已获准公开的邮箱"
links:
  scholar:
  dblp:
  orcid:
  github:
  researchgate:
  institution:
```

首次公开当前职称和学校时，把中英文填全，再在 `_data/release.yml` 将 `identity_confirmed` 改为 `true`，将 `basic_profile_approved` 改为 `false`。公布或更换邮箱时，在同一文件的 `approved_email` 同步填入公开邮箱。学术平台填真实的 `https://` 主页，未知项留空。

**照片**上传至 `assets/img/portrait.jpg`。在 `_data/profile.yml` 更新以下字段，宽高填写原图像素。**CV** 上传公开版至 `assets/pdf/cv.pdf`，填写 `cv_pdf`。在线版教育与工作经历分别维护在同一文件的 `education` 和 `experience`。

```yaml
photo:
  path: /assets/img/portrait.jpg
  width: 600
  height: 800
cv_pdf: /assets/pdf/cv.pdf
```

在 `_data/release.yml` 的现有 `approved_assets` 下，为每个获准文件加入如下条目，保留原有 favicon 条目。替换图片或 PDF 后，重新计算 SHA-256 并更新对应条目。macOS 使用 `shasum -a 256 文件路径`，Linux 使用 `sha256sum 文件路径`，Windows PowerShell 使用 `Get-FileHash -Algorithm SHA256 文件路径`。网页只保留同一路径的当前资源。旧版本仍可从 Git 历史读取，因此上传前请检查资料内容和元数据。

```yaml
  /assets/img/portrait.jpg: "替换为照片的64位小写SHA-256"
  /assets/pdf/cv.pdf: "替换为公开CV的64位小写SHA-256"
```

## 论文及专利

在 `_bibliography/papers.bib` 文件末尾追加获准公开的 BibTeX。示例中的键、作者、刊名、日期和角色位置请按官方记录更换，作者按正式顺序用 `and` 分隔。会议论文使用 `@inproceedings` 和 `booktitle`。可选 `doi`、`pdf`、`code`、`url`、`abstract` 等字段没有实际值就省略。明确填写 `published`、`accepted`、`early_access` 或 `preprint`，仅在文件可公开时填 `public = {true}`。作者角色字段从 1 开始编号，以已核验的标注为准，无标注时删去对应行。

```bibtex
@article{PaperKey,
  title = {正式论文题目},
  author = {第一位真实作者 and 第二位真实作者},
  journal = {正式期刊名},
  year = {2026},
  status = {published},
  public = {true},
  first_author = {1},
  cofirst_author = {1, 2},
  corresponding_author = {2},
  research = {applied-cryptography}
}

@patent{PatentKey,
  title = {官方记录中的专利名称},
  author = {第一位真实发明人 and 第二位真实发明人},
  number = {官方公开或授权编号},
  year = {2026},
  status = {published},
  patent_status = {granted},
  public = {true}
}
```

已公开的申请专利用 `patent_status = {application}`。公开代表作在 `_data/publication_settings.yml` 按顺序填写 BibTeX 键，如下。移出代表作时也要移除该论文旧的 `selected = {true}`（如有）。首页最多显示 6 篇。非标准姓名拼写在 `owner_aliases` 添加。关联研究方向使用 `_data/research.yml` 中的 `id`。

```yaml
selected_order:
  - PaperKey
```

本地论文 PDF 放入 `assets/pdf/`，加入 `approved_assets` 并在 BibTeX 填根路径。获准使用的外部 PDF 或专利文件链接在 `_data/release.yml` 的 `approved_document_urls` 加入完整网址。先用官方页面核对 DOI、年份、作者和卷期。

## 新闻、项目、教学与学术活动

**新闻 · `_data/news.yml`**。首页自动选日期最新的 3 条。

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

## 构建与排查

在 **Settings → Pages → Build and deployment**，发布源使用 **GitHub Actions**。本站 `_config.yml` 使用 `url: "https://hangchd.github.io"` 和 `baseurl: ""`。在 Actions 打开失败的运行，展开第一个报错步骤，按提示核对 YAML 缩进、BibTeX 状态、路径和文件授权。修正并提交到 `main` 后会自动重试。也可在工作流页面使用 **Run workflow**。

本地需使用 `.ruby-version` 指定的 Ruby。在仓库根目录执行以下命令。

```sh
bundle install
bundle exec jekyll serve
```

浏览器打开 `http://127.0.0.1:4000/`。
