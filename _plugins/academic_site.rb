# frozen_string_literal: true

require "cgi"
require "uri"
require "open3"

module AcademicSite
  module Content
    module_function

    def localized(value, lang)
      choices = value.is_a?(Hash) ? [value[lang], value["en"], value["zh"]] : [value]
      choices.find { |text| !text.to_s.strip.empty? }
    end

    def public_entries(entries)
      Array(entries).select { |entry| entry["public"] == true }
    end

    def url(site, value, asset: false)
      text = value.to_s.strip
      uri = URI.parse(text)
      if !asset && uri.is_a?(URI::HTTPS) && uri.host && !uri.userinfo
        return text
      end

      return unless !uri.scheme && !uri.host && uri.path.start_with?("/") && !uri.path.start_with?("//")

      path = URI::DEFAULT_PARSER.unescape(uri.path)
      return if path.match?(/[[:cntrl:]\\]/) || (path.split("/") & %w[. ..]).any?
      return if asset && !path.start_with?("/assets/")

      if path.start_with?("/assets/")
        file = File.join(site.source, path.delete_prefix("/"))
        return unless File.file?(file) && File.realpath(file).start_with?(File.realpath(site.source) + "/assets/")
      end

      site.config.fetch("baseurl", "").to_s.chomp("/") + text
    rescue URI::InvalidURIError, Errno::ENOENT, Errno::EACCES
      nil
    end

    def email(value)
      text = value.to_s.strip
      text if text.match?(/\A[A-Za-z0-9.!\#+_%-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\z/)
    end

    def absolute(site, path)
      site.config["url"].to_s.chomp("/") + site.config["baseurl"].to_s.chomp("/") + path
    end
  end

  module Filters
    def localized(value, lang)
      Content.localized(value, lang)
    end

    def public_link(value)
      Content.url(@context.registers[:site], value)
    end

    def public_asset(value)
      Content.url(@context.registers[:site], value, asset: true)
    end

    def email_address(value)
      Content.email(value)
    end

    def news_inline(value)
      CGI.escapeHTML(value.to_s).gsub(/\*\*([^*]+)\*\*/, '<strong>\1</strong>')
    end

    def public_markdown(value)
      return "" if value.to_s.empty?

      site = @context.registers[:site]
      html = site.find_converter_instance(Jekyll::Converters::Markdown).convert(value.to_s)
      baseurl = site.config["baseurl"].to_s.chomp("/")
      return html if baseurl.empty?

      html.gsub(%r{(\s(?:href|src)=["'])/(?!/)}i) { "#{Regexp.last_match(1)}#{CGI.escapeHTML(baseurl)}/" }
    end
  end

  class Pages < Jekyll::Generator
    LANGUAGES = %w[en zh].freeze
    safe true
    priority :normal

    def generate(site)
      @site = site
      @data = site.data
      site.static_files.select! do |file|
        file.relative_path.start_with?("/assets/") || %w[/CNAME /.nojekyll].include?(file.relative_path)
      end
      @data["content"] = visible_content
      @data["content_updated"] = content_date
      patents, papers = Bibliography.new(site).read.partition { |paper| paper["type"] == "patent" }
      @data["patents"] = patents
      @data["publications"] = papers
      order = Array(@data.dig("publication_settings", "selected_order")).map(&:to_s)
      @data["selected_publications"] = @data["publications"].select { |paper| paper["selected"] }
        .sort_by.with_index { |paper, index| order.index(paper["key"]) || order.size + index }

      @data["home_navigation"] = home_navigation
      @data["visible_navigation"] = navigation
      @data["visible_navigation"].each do |item|
        add_pages(item["id"], item["path"])
      end
      add_pages("news", "/news/") unless @data["content"]["news"].empty?
      add_pages("not_found", "/404.html", indexable: false)
      add_pages("home", "/cv/", indexable: false, redirect_to: "/")
      research_target = @data["content"]["research_interests"].empty? ? "/" : "/#research-interests"
      add_pages("home", "/research/", indexable: false, redirect_to: research_target)

      @data["content"]["courses"].each do |course|
        next unless course["page"] == true

        slug = course["slug"].to_s
        unless slug.match?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/)
          raise Jekyll::Errors::FatalException, "Use a lowercase, hyphen-separated slug for each public course page."
        end

        add_pages("course", "/teaching/#{slug}/", course: course)
      end
    end

    private

    def home_navigation
      content = @data.fetch("content")
      student_count = %w[current alumni outcomes].sum { |key| content.fetch(key).size }
      [
        ["about", "biography", true],
        ["research", "research-interests", !content["research_interests"].empty?],
        ["news", "recent-news", !content["news"].empty?],
        ["publications", "selected-publications", !@data["selected_publications"].empty?],
        ["projects", "research-projects", !content["projects"].empty?],
        ["teaching", "teaching", !content["courses"].empty?],
        ["honors", "honors-and-awards", content["awards"].size >= 3],
        ["services", "academic-services", !content["services"].empty?],
        ["students", "research-opportunities", content["show_on_home"] && student_count >= 3]
      ].filter_map do |id, anchor, visible|
        { "id" => id, "anchor" => anchor } if visible
      end
    end

    def navigation
      content = @data.fetch("content")
      visible = {
        "teaching" => !content["courses"].empty?,
        "awards" => !content["awards"].empty? || !content["services"].empty?,
        "students" => content["students_visible"]
      }
      @data.fetch("navigation").select { |item| visible.fetch(item["id"], true) }
    end

    def content_date
      paths = %w[_bibliography/papers.bib _data/profile.yml _data/research.yml _data/research_interests.yml _data/publication_settings.yml
                 _data/news.yml _data/projects.yml _data/awards.yml _data/services.yml _data/students.yml
                 _data/teaching.yml assets/pdf/ assets/img/]
      date, status = Open3.capture2("git", "log", "-1", "--format=%cs", "HEAD", "--",
        *paths, ":(exclude)assets/img/favicon.*", ":(exclude)assets/img/profile-icons.svg",
        chdir: @site.source, err: File::NULL)
      date.strip if status.success? && !date.strip.empty?
    rescue Errno::ENOENT
      nil
    end

    def visible_content
      news = @data["news"]
      unless news.nil? || (news.is_a?(Array) && news.all? { |entry| entry.is_a?(Hash) })
        raise Jekyll::Errors::FatalException,
              "_data/news.yml: use [] if there is no news, or list mappings with public, date and text."
      end
      projects = Content.public_entries(@data["projects"])
      projects = projects.sort_by { |project| project["end"].to_s.empty? ? project["start"].to_s : project["end"].to_s }.reverse
      projects = projects.map.with_index(1) { |project, index| project.merge("anchor" => "public-project-#{index}") }
      students = @data.fetch("students")
      current = permitted_students(students["current"])
      alumni = permitted_students(students["alumni"])
      outcomes = Content.public_entries(students["outcomes"]).sort_by { |item| item["date"].to_s }.reverse
      recruitment = students["recruitment"] || {}
      collaboration = students["collaboration"] || {}
      recruitment = nil unless recruitment["public"] == true &&
                               (Content.localized(recruitment["description"], "en") ||
                                Array(recruitment["topics"]).any? || Array(recruitment["requirements"]).any?)
      collaboration = nil unless collaboration["public"] == true && Content.localized(collaboration["description"], "en")
      students_visible = students["enabled"] == true &&
                         (recruitment || collaboration || !current.empty? || !alumni.empty? || !outcomes.empty?)
      courses = Content.public_entries(@data["teaching"]).map do |course|
        course.merge("resources" => Content.public_entries(course["resources"]).select { |resource| Content.url(@site, resource["url"]) })
      end
      interests = @data["research_interests"] || {}
      {
        "research" => Content.public_entries(@data["research"]),
        "research_interests" => Content.public_entries(interests["directions"]),
        "research_keywords" => Content.public_entries(interests["keywords"]),
        "projects" => projects,
        "courses" => courses,
        "news" => Content.public_entries(news).sort_by { |item| item["date"].to_s }.reverse,
        "awards" => Content.public_entries(@data["awards"]).sort_by { |item| item["date"].to_s }.reverse,
        "services" => Content.public_entries(@data["services"]).sort_by { |item| item["date"].to_s }.reverse,
        "students_visible" => !!students_visible, "show_on_home" => !!students_visible && students["show_on_home"] == true,
        "recruitment" => recruitment, "collaboration" => collaboration, "current" => current,
        "alumni" => alumni, "outcomes" => outcomes
      }
    end

    def permitted_students(entries)
      Content.public_entries(entries).select { |student| student["consent"] == true }
        .sort_by { |student| student["year"].to_s }.reverse
    end

    def add_pages(kind, path, indexable: true, course: nil, redirect_to: nil)
      alternates = { "en" => path, "zh" => "/zh#{path}" }
      LANGUAGES.each do |lang|
        translation = @data.fetch("i18n").fetch(lang)
        route = alternates.fetch(lang)
        filename = route.end_with?("/") ? "#{route}index.html" : route
        dir, basename = File.split(filename.delete_prefix("/"))
        page = Jekyll::PageWithoutAFile.new(@site, @site.source, dir == "." ? "" : dir, basename)
        page.data.merge!(
          "layout" => redirect_to ? "redirect" : "default", "lang" => lang, "page_kind" => kind, "permalink" => route,
          "title" => course ? Content.localized(course["title"], lang) : translation["titles"].fetch(kind),
          "description" => course ? Content.localized(course["description"], lang) : translation["descriptions"].fetch(kind),
          "alternates" => alternates, "indexable" => indexable, "course" => course,
          "redirect_to" => redirect_to && (lang == "zh" ? "/zh#{redirect_to}" : redirect_to),
          "schema" => redirect_to ? nil : schema(kind, lang, route)
        )
        if @site.pages.any? { |existing| existing.url == route }
          raise Jekyll::Errors::FatalException, "Duplicate page path: #{route}"
        end

        @site.pages << page
      end
    end

    def schema(kind, lang, route)
      return if @site.config["url"].to_s.empty?

      graph = case kind
              when "home" then [person(lang, route)].compact
              when "publications" then (@data["publications"] + @data["patents"]).map { |paper| article(paper, route) }
              else []
              end
      { "@context" => "https://schema.org", "@graph" => graph } unless graph.empty?
    end

    def person(lang, route)
      profile = @data.fetch("profile")
      name = Content.localized(profile["name"], lang)
      return if name.to_s.strip.empty?

      photo = Content.url(@site, profile.dig("photo", "path"), asset: true)
      links = (profile["links"] || {}).values.filter_map { |link| Content.url(@site, link) }
      public_email = Content.email(profile["email"])
      {
        "@type" => "Person", "@id" => Content.absolute(@site, route) + "#person",
        "url" => Content.absolute(@site, route), "name" => name,
        "jobTitle" => Content.localized(profile["title"], lang),
        "affiliation" => Content.localized(profile["affiliation"], lang),
        "email" => public_email && "mailto:#{public_email}",
        "image" => photo && @site.config["url"].to_s.chomp("/") + photo,
        "sameAs" => links.empty? ? nil : links
      }.compact
    end

    def article(paper, route)
      url = Content.absolute(@site, route) + "##{paper['id']}"
      {
        "@type" => paper["type"] == "patent" ? "CreativeWork" : "ScholarlyArticle",
        "@id" => url, "url" => url, "headline" => paper["title"],
        "author" => paper["authors"].map { |author| { "@type" => "Person", "name" => author["name"] } },
        "datePublished" => paper["status"] == "published" ? paper["year"] : nil,
        "description" => paper["abstract"], "identifier" => paper["doi_url"]
      }.compact
    end
  end
end

Liquid::Template.register_filter(AcademicSite::Filters)
