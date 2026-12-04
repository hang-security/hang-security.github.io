# frozen_string_literal: true

require "jekyll"
require "bibtex"
require "digest"
require "uri"

module ReleaseCheck
  module_function

  FIXTURE = /PRIVATE-FIXTURE|VISUAL TEST|SYNTHETIC DATA|Test Owner|[\/]content-test[\/]|测试姓名|占位示例/i
  EMAIL = /[\w.+-]+@[a-z0-9-]+(?:\.[a-z0-9-]+)+/i
  PRIVATE_CONTACT = /(?<![\w.\/\-])(?:\+?86[ -]?)?1[3-9]\d{9}(?![\w.\/\-])|(?:手机号码|私人电话|身份证号|出生年月|家庭住址|private phone|date of birth)\s*[:：]/i
  UNCHECKED_METRIC = /\b(?:h[ -]?index|i10[ -]?index|citation count)\s*[:：=]?\s*\d|(?:引用次数|总被引|引用量|学术影响力指数)\s*[:：=]?\s*\d/i
  DOCUMENT = /\.(?:pdf|docx?|xlsx?|pptx?|zip)(?:\?|#|\z)/i

  def validate(site, destination)
    source = site.source
    data = site.data
    profile = data.fetch("profile")
    release = data.fetch("release")
    errors = []
    if %w[en zh].any? { |lang| profile.dig("name", lang).to_s.strip.empty? }
      errors << "Confirm both names in _data/profile.yml before release."
    end
    missing_identity_fields = %w[title institution].product(%w[en zh]).reject do |field, lang|
      translations = profile[field]
      translations.is_a?(Hash) && !translations[lang].to_s.strip.empty?
    end
    blank_current_identity = %w[title institution affiliation].all? do |field|
      %w[en zh].all? { |lang| AcademicSite::Content.localized(profile[field], lang).to_s.strip.empty? }
    end
    identity_confirmed = release["identity_confirmed"] == true
    full_approval = identity_confirmed && missing_identity_fields.empty?
    basic_approval = release["basic_profile_approved"] == true && blank_current_identity
    unless full_approval || basic_approval
      if identity_confirmed
        fields = missing_identity_fields.map { |field, lang| "#{field}.#{lang}" }.join(", ")
        errors << "Complete these fields in _data/profile.yml: #{fields}. Use institution for the university and affiliation for the optional department."
      else
        errors << "Confirm current title and institution, or approve a basic profile with those fields and affiliation left blank."
      end
    end
    approved_email = release["approved_email"].to_s.strip.downcase
    profile_email = profile["email"].to_s.strip.downcase
    if profile_email != "" && (profile_email != approved_email || !AcademicSite::Content.email(profile_email))
      errors << "The exact public profile email needs approval."
    end
    { "projects" => "research projects", "news" => "news items",
      "awards" => "awards", "services" => "academic services",
      "research" => "research interests", "teaching" => "courses" }.each do |key, label|
      if Array(data[key]).any? { |item| item["public"] != true }
        errors << "Keep unapproved #{label} in private intake."
      end
    end

    %w[directions keywords].each do |key|
      if Array(data.dig("research_interests", key)).any? { |item| item["public"] != true }
        errors << "Keep unapproved homepage research #{key} in private intake."
      end
    end

    path = File.join(source, AcademicSite::Bibliography::PATH)
    bibliography = AcademicSite::Bibliography.new(site)
    begin
      records = bibliography.load
      bibliography.read(bibliography: records, require_approval: true)
    rescue Jekyll::Errors::FatalException => error
      errors.concat(error.message.lines.map(&:strip))
    end

    assets = Dir.glob("assets/**/*", base: source).reject { |entry| File.directory?(File.join(source, entry)) }
    assets.each do |entry|
      next if entry.match?(%r{\Aassets/(?:css|js)/[^/]+\.(?:css|js)\z})

      file = File.join(source, entry)
      hash = release.fetch("approved_assets", {})["/#{entry}"]
      if File.symlink?(file) || hash != Digest::SHA256.file(file).hexdigest
        errors << "Resource approval or checksum missing: #{entry}"
      end
    end

    check_resource(site, profile.dig("photo", "path"), "profile photo", release, errors)
    check_resource(site, profile["cv_pdf"], "public CV", release, errors, document: true)
    Array(data["research"]).each do |entry|
      check_resource(site, entry.dig("figure", "path"), "research figure", release, errors)
    end
    Array(data["teaching"]).each do |entry|
      Array(entry["resources"]).each do |resource|
        errors << "Keep unapproved teaching resources in private intake." unless resource["public"] == true
        check_resource(site, resource["url"], "teaching resource", release, errors)
      end
    end
    students = data.fetch("students")
    (Array(students["current"]) + Array(students["alumni"])).each do |entry|
      unless entry["public"] == true && entry["consent"] == true
        errors << "Keep student records private until approved and consented."
      end
      check_resource(site, entry.dig("photo", "path"), "student photo", release, errors)
    end
    if Array(students["outcomes"]).any? { |entry| entry["public"] != true }
      errors << "Keep unapproved student outcomes in private intake."
    end
    %w[recruitment collaboration].each do |key|
      entry = students.fetch(key, {})
      description = AcademicSite::Content.localized(entry["description"], "en")
      has_content = description || Array(entry["topics"]).any? || Array(entry["requirements"]).any?
      if has_content && entry["public"] != true
        errors << "Keep unapproved #{key} information in private intake."
      end
    end
    records&.entries&.each do |key, paper|
      %i[pdf code project url].each do |field|
        check_resource(site, paper[field].to_s, "BibTeX #{key} #{field}", release, errors, document: field == :pdf)
      end
    end

    paths = Dir.glob("_data/**/*.yml", base: source).reject { |file| file.start_with?("_data/i18n/") }
    scan = paths.map { |file| [file, File.join(source, file)] }
    scan << ["_bibliography/papers.bib", path]
    if destination
      scan += Dir.glob("**/*.html", base: destination).map { |file| ["built #{file}", File.join(destination, file)] }
    end
    scan.each do |label, file|
      text = File.read(file, encoding: "UTF-8")
      errors << "Test content found in #{label}." if FIXTURE.match?(text)
      errors << "Review private contact or identity fields in #{label}." if PRIVATE_CONTACT.match?(text)
      if text.scan(EMAIL).any? { |email| email.downcase != approved_email }
        errors << "Review unapproved email in #{label}."
      end
      errors << "Review an unverified academic metric in #{label}." if UNCHECKED_METRIC.match?(text)
    end
    if destination
      Dir.glob("**/*.html", base: destination).each do |page|
        text = File.read(File.join(destination, page), encoding: "UTF-8")
        text.scan(/href=["'](https:\/\/[^"']+)["']/i).flatten.each do |url|
          normalized = CGI.unescapeHTML(url)
          next unless DOCUMENT.match?(normalized)

          unless Array(release["approved_document_urls"]).include?(normalized)
            errors << "Unapproved external document link in built #{page}."
          end
        end
      end
    end
    errors.uniq
  end

  def check_resource(site, value, label, release, errors, document: false)
    raw = value.to_s.strip
    return if raw.empty?

    url = AcademicSite::Content.url(site, raw)
    unless url
      errors << "Invalid or missing resource path for #{label}."
      return
    end
    if raw.start_with?("https://") && (document || DOCUMENT.match?(raw)) &&
       !Array(release["approved_document_urls"]).include?(raw)
      errors << "External document approval missing for #{label}."
    end
    if raw.start_with?("/") && document && !raw.start_with?("/assets/")
      errors << "Local document for #{label} must be an approved asset."
    end
    if label.match?(/(?:photo|figure)\z/) && !AcademicSite::Content.url(site, raw, asset: true)
      errors << "Use a local approved asset for #{label}."
    end
  end
end

if $PROGRAM_NAME == __FILE__
  source = Dir.pwd
  site = Jekyll::Site.new(Jekyll.configuration("source" => source, "quiet" => true))
  site.read
  errors = ReleaseCheck.validate(site, ARGV[0] && File.expand_path(ARGV[0]))
  if errors.empty?
    puts "Release content audit passed."
  else
    errors.each { |error| warn "Release blocked: #{error}" }
    exit 1
  end
end
