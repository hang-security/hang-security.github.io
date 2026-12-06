# frozen_string_literal: true

require "bibtex"
require "latex/decode"
require "cgi"
require "digest"

module AcademicSite
  class Bibliography
    PATH = "_bibliography/papers.bib"
    ENTRY_HEADER = /^[ \t]*@([a-z]+)\s*[({]\s*([^,{}()\s]+)\s*,/i
    TYPES = %w[journal conference preprint patent].freeze
    STATUSES = %w[published accepted early_access preprint].freeze
    PATENT_STATUSES = %w[application granted].freeze
    CLASSIFICATION_KINDS = %w[ccf jcr cas esi award note].freeze
    CLASSIFICATION_VALUES = {
      "ccf" => /\A(?:[ABC]|T[1-3])\z/, "jcr" => /\AQ[1-4]\z/, "cas" => /\A[1-4]\z/,
      "esi" => /\Ahighly_cited\z/
    }.freeze
    ROLES = { corresponding_author: "corresponding", cofirst_author: "cofirst", student_author: "student" }.freeze
    CITATION_FIELDS = %i[title author editor journal journaltitle booktitle year month date volume
                         number issue pages doi publisher organization address edition series
                         institution school howpublished type isbn issn eprint eprinttype
                         archiveprefix primaryclass note].freeze

    def self.approved?(entry)
      entry[:public].to_s.strip.casecmp?("true")
    end

    def initialize(site)
      @site = site
      settings = site.data.fetch("publication_settings")
      name = site.data.fetch("profile")["name"]
      names = name.is_a?(Hash) ? name.values : [name]
      @aliases = (Array(settings["owner_aliases"]) + names).map { |name| normalize(name) }.reject(&:empty?)
      @selected_keys = Array(settings["selected_order"]).map(&:to_s)
      @legacy_supervisor_first_keys = Array(settings["legacy_supervisor_first_keys"]).map(&:to_s)
      @research_ids = Array(site.data.dig("content", "research")).map { |area| area["id"] }
      @venue_classifications = (settings["venue_classifications"] || {}).transform_keys { |name| normalize(name) }
      @visible_classifications = CLASSIFICATION_KINDS & Array(settings.fetch("classification_labels", CLASSIFICATION_KINDS))
      @venue_labels = settings.fetch("venue_labels", {}).transform_keys { |name| normalize(name) }
      @venue_citations = settings.fetch("venue_citations", {}).transform_keys { |name| normalize(name) }
    end

    def load
      text = File.read(File.join(@site.source, PATH), encoding: "UTF-8")
      unless text.valid_encoding?
        line = text.lines.find_index { |value| !value.valid_encoding? }
        location = line ? "#{PATH}:#{line + 1}" : PATH
        raise Jekyll::Errors::FatalException, "#{location}: encoding: save the file as UTF-8."
      end

      @entry_sources = {}
      current = nil
      text.delete_prefix("\uFEFF").each_line.with_index(1) do |line, number|
        header = line.match(ENTRY_HEADER)
        if header && !%w[string preamble comment].include?(header[1].downcase)
          key = header[2]
          if @entry_sources.key?(key)
            first = @entry_sources.fetch(key).fetch(:line)
            raise Jekyll::Errors::FatalException,
                  "#{PATH}:#{number}: #{key}: citation key: already defined on line #{first}; use a unique key."
          end
          current = @entry_sources[key] = { line: number, fields: {} }
        elsif current && (field = line[/\A\s*(\w+)\s*=/, 1])
          current[:fields][field.downcase.to_sym] ||= number
        end
      end

      begin
        bibliography = BibTeX.parse(text.delete_prefix("\uFEFF"), parse_names: false)
      rescue BibTeX::ParseError => error
        key = @entry_sources.keys.last if error.message.include?("$end")
        raise Jekyll::Errors::FatalException,
              diagnostic(key, :syntax, "check matching braces or quotes and the commas between fields.")
      end
      unless bibliography.errors.empty?
        messages = bibliography.errors.map do |error|
          fragment = error.content.to_s.sub(/\A\s*@[a-z]+\s*[{(]\s*/i, "")
          key = @entry_sources.keys.select { |candidate| fragment.start_with?(candidate) }.max_by(&:length)
          diagnostic(key, :syntax, "check matching braces or quotes and the commas between fields.")
        end
        raise Jekyll::Errors::FatalException, messages.uniq.join("\n")
      end
      bibliography.replace.join
      bibliography
    end

    def read(bibliography: load, require_approval: false)
      errors = []
      papers = bibliography.entries.values.filter_map do |entry|
        unless self.class.approved?(entry)
          next unless require_approval

          errors << diagnostic(entry.key, :public, "set public = {true} once authorized; keep drafts outside the repository.")
          unless STATUSES.include?(value(entry, :status)&.downcase)
            errors << diagnostic(entry.key, :status, status_hint)
          end
          next
        end

        begin
          publication(entry)
        rescue Jekyll::Errors::FatalException => error
          errors << error.message
          nil
        end
      end
      papers.select { |paper| paper["doi"] }.group_by { |paper| paper["doi"].downcase }.each_value do |group|
        next if group.size == 1

        keys = group.map { |paper| paper["key"] }
        keys.each { |key| errors << diagnostic(key, :doi, "duplicate DOI in #{keys.join(', ')}; merge duplicate records.") }
      end
      raise Jekyll::Errors::FatalException, errors.join("\n") unless errors.empty?

      missing_keys = @selected_keys - papers.map { |paper| paper["key"] }
      unless missing_keys.empty?
        Jekyll.logger.warn "Publications:", "_data/publication_settings.yml: selected_order contains unknown or non-public keys: #{missing_keys.join(', ')}"
      end
      papers.sort_by { |paper| [-paper["year"].to_i, publication_priority(paper), paper["title"].downcase, paper["key"]] }
    end

    private

    def publication_priority(paper)
      authors = paper.fetch("authors")
      first = authors.first
      top_venue = %w[A T1].include?(paper["ccf_grade"])
      return top_venue ? 0 : 1 if first["owner"]

      return 2 if owner_has_role?(authors, "corresponding") || first["roles"].include?("student")

      top_venue ? 3 : 4
    end

    def owner_has_role?(authors, role)
      authors.any? { |author| author["owner"] && author["roles"].include?(role) }
    end

    def owner_first_or_corresponding?(key, authors)
      return true if authors.first["owner"] || owner_has_role?(authors, "corresponding")

      !@legacy_supervisor_first_keys.include?(key) && owner_has_role?(authors, "cofirst")
    end

    def diagnostic(key, field, message)
      source = @entry_sources[key]
      line = source && (source[:fields][field] || source[:line])
      location = line ? "#{PATH}:#{line}" : PATH
      [location, key, field, message].compact.join(": ")
    end

    def invalid(entry, field, message)
      raise Jekyll::Errors::FatalException, diagnostic(entry.key, field, message)
    end

    def status_hint
      "set an independently verified status: #{STATUSES.join(', ')}."
    end

    def value(entry, field)
      text = entry[field].to_s.strip
      text unless text.empty?
    end

    def display(text)
      return unless text

      LaTeX.decode(text).delete("{}").gsub(/\s+/, " ").strip
    end

    def normalize(text)
      text.to_s.unicode_normalize(:nfkc).downcase.gsub(/[^\p{L}\p{N}]/u, "")
    end

    def author_positions(entry, field, count)
      raw = value(entry, field)
      return [] unless raw

      parts = raw.split(/[,\s]+/)
      if raw.match?(/(?:\A|,)\s*(?:,|\z)/) ||
         parts.any? { |part| !part.match?(/\A[1-9]\d*\z/) || part.to_i > count }
        invalid(entry, field, "use one-based author positions from 1 to #{count}, separated by commas (for example {1,2} when there are two or more authors).")
      end
      parts.map(&:to_i).uniq
    end

    def authors(entry)
      source = value(entry, :author)
      invalid(entry, :author, "add the author list; separate people with 'and'.") unless source

      names = BibTeX::Names.parse(source)&.to_a || []
      if names.empty?
        invalid(entry, :author, "check name syntax and braces; separate people with 'and'.")
      end

      author_positions(entry, :first_author, names.size) # Legacy field is validated without rendering a symbol.
      roles = ROLES.to_h { |field, role| [role, author_positions(entry, field, names.size)] }
      names.each_with_index.map do |name, index|
        full_name = display(name.display_order)
        {
          "name" => full_name,
          "owner" => [full_name, display(name.to_s)].any? { |form| @aliases.include?(normalize(form)) },
          "roles" => roles.keys.select { |role| roles[role].include?(index + 1) }
        }
      end
    end

    def type(entry, status)
      explicit = value(entry, :site_type)
      if explicit && !TYPES.include?(explicit)
        invalid(entry, :site_type, "use #{TYPES.join(', ')}.")
      end

      implied = case entry.type.to_s
                when "article" then "journal"
                when "inproceedings", "conference", "proceedings" then "conference"
                when "patent" then "patent"
                when "preprint", "unpublished" then "preprint"
                end
      kind = explicit || (status == "preprint" && implied != "patent" ? "preprint" : implied)
      invalid = kind.nil? || (kind == "preprint") != (status == "preprint") ||
                (kind == "patent" && status != "published") ||
                (implied == "patent" && kind != "patent") ||
                (implied == "preprint" && kind != "preprint")
      if invalid
        invalid(entry, :site_type, "check entry type and status; use @article for journals, @inproceedings for conferences, or an appropriate explicit site_type.")
      end

      kind
    end

    def citation(entry)
      fields = CITATION_FIELDS.to_h { |field| [field, entry[field]] }.compact
      BibTeX::Entry.new(fields.merge(bibtex_key: entry.key, bibtex_type: entry.type)).to_s.strip
    end

    def venue_defaults(entry, venue, venue_label, kind)
      return {} unless %w[journal conference].include?(kind)
      return {} if value(entry, :venue_classification).to_s.casecmp?("false")

      @venue_classifications[normalize(venue)] || @venue_classifications[normalize(venue_label)] || {}
    end

    def classifications(entry, defaults)
      CLASSIFICATION_KINDS.filter_map do |key|
        explicit = value(entry, key.to_sym)
        # Awards, notes and ESI recognition apply to individual papers.
        inherited = %w[ccf jcr cas].include?(key) ? defaults[key] : nil
        label = display(explicit || inherited&.to_s)
        next if label.to_s.empty?

        label = label.upcase if %w[ccf jcr].include?(key)
        label = label.downcase if key == "esi"
        allowed = CLASSIFICATION_VALUES[key]
        next if allowed && !allowed.match?(label)

        basis = value(entry, :"#{key}_source")
        basis ||= defaults["#{key}_source"] if !explicit && inherited
        tag = { "kind" => key, "value" => label, "source" => display(basis&.to_s),
                "inline_rank" => %w[ccf cas].include?(key) }
        if key == "cas"
          top = value(entry, :cas_top)
          if top && !%w[true false].include?(top.downcase)
            invalid(entry, :cas_top, "use true or false for a CAS zone, or leave the field empty.")
          end
          tag["top"] = top ? top.casecmp?("true") : !explicit && defaults["cas_top"] == true
        end
        tag
      end
    end

    def publication(entry)
      title = display(value(entry, :title))
      if title.to_s.empty?
        invalid(entry, :title, "add the original publication title.")
      end

      status = value(entry, :status)&.downcase
      unless STATUSES.include?(status)
        invalid(entry, :status, status_hint)
      end
      kind = type(entry, status)
      patent_status = value(entry, :patent_status)&.downcase
      if kind == "patent" && !PATENT_STATUSES.include?(patent_status)
        invalid(entry, :patent_status, "use #{PATENT_STATUSES.join(', ')}.")
      end
      venue = display(value(entry, :journal) || value(entry, :journaltitle) || value(entry, :booktitle) ||
                      value(entry, :publisher) || value(entry, :eprinttype) || value(entry, :archiveprefix))
      if kind == "journal" && !(value(entry, :journal) || value(entry, :journaltitle))
        invalid(entry, :journal, "add the journal name (journal or journaltitle).")
      elsif kind == "conference" && !value(entry, :booktitle)
        invalid(entry, :booktitle, "add the conference proceedings title.")
      end
      year_field = value(entry, :year) ? :year : :date
      date = value(entry, year_field)
      year = date.to_s[/\A\d{4}\b/]
      if (date && !year) || (!year && status == "published" && %w[journal conference].include?(kind))
        invalid(entry, date ? year_field : :year, "use a verified four-digit year or an ISO publication date.")
      end
      ccf = value(entry, :ccf)
      if ccf && !CLASSIFICATION_VALUES.fetch("ccf").match?(ccf.upcase)
        invalid(entry, :ccf, "use A, B, C, T1, T2 or T3, or leave the field empty.")
      end
      language = value(entry, :language)&.downcase
      if language && !%w[en zh].include?(language)
        invalid(entry, :language, "use en or zh, or omit this field to infer it from the title.")
      end
      language ||= title.match?(/\p{Han}/) ? "zh" : "en"
      doi = value(entry, :doi)&.sub(%r{\A(?:https?://(?:dx\.)?doi\.org/|doi:\s*)}i, "")
      if doi && !doi.match?(%r{\A10\.\d{4,9}/[^\s[:cntrl:]<>]+\z})
        invalid(entry, :doi, "use a valid DOI such as 10.1234/example, or omit it if none exists.")
      end

      author_list = authors(entry)
      venue_label = display(value(entry, :venue_short)) || @venue_labels[normalize(venue)]
      chinese_venue = venue.to_s.match?(/\p{Han}/)
      venue_citation = chinese_venue ? venue : @venue_citations[normalize(venue_label)] || venue
      defaults = venue_defaults(entry, venue, venue_label, kind)
      tags = classifications(entry, defaults)
      visible_kinds = defaults["show_ccf"] == false ? @visible_classifications - ["ccf"] : @visible_classifications
      {
        "key" => entry.key, "id" => "pub-#{Digest::SHA256.hexdigest(entry.key)[0, 16]}",
        "title" => title, "authors" => author_list, "venue" => venue, "year" => year,
        "author_roles" => author_list.flat_map { |author| author["roles"] }.uniq,
        "owner_first_or_corresponding" => owner_first_or_corresponding?(entry.key, author_list),
        "type" => kind, "status" => status, "language" => language,
        "selected" => @selected_keys.include?(entry.key) || value(entry, :selected)&.downcase == "true",
        "research" => value(entry, :research).to_s.split(/\s*,\s*/).map(&:strip).uniq & @research_ids,
        "venue_key" => normalize(venue_label || venue), "venue_label" => chinese_venue ? nil : venue_label,
        "venue_citation" => venue_citation, "venue_abbreviation" => venue_label,
        "volume" => display(value(entry, :volume)),
        "issue" => display(value(entry, kind == "patent" ? :issue : :number) || value(entry, :issue)),
        "patent_number" => kind == "patent" ? value(entry, :number) : nil,
        "patent_status" => patent_status,
        "pages" => display(value(entry, :pages))&.gsub("--", "–"),
        "doi" => doi, "doi_url" => doi && "https://doi.org/#{CGI.escape(doi).gsub('%2F', '/')}",
        "ccf_grade" => tags.find { |tag| tag["kind"] == "ccf" }&.fetch("value"),
        "classifications" => tags.select { |tag| visible_kinds.include?(tag["kind"]) },
        "abstract" => display(value(entry, :abstract)), "keywords" => display(value(entry, :keywords)),
        "pdf" => value(entry, :pdf), "code" => value(entry, :code),
        "project" => value(entry, :project) || value(entry, :url), "bibtex" => citation(entry)
      }
    end
  end
end
