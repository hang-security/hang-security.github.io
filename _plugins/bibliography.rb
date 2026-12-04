# frozen_string_literal: true

require "bibtex"
require "latex/decode"
require "cgi"
require "digest"

module AcademicSite
  class Bibliography
    TYPES = %w[journal conference preprint patent].freeze
    STATUSES = %w[published accepted early_access preprint].freeze
    PATENT_STATUSES = %w[application granted].freeze
    CLASSIFICATION_KINDS = %w[ccf jcr cas esi award note].freeze
    CLASSIFICATION_VALUES = {
      "ccf" => /\A[ABC]\z/, "jcr" => /\AQ[1-4]\z/, "cas" => /\A[1-4]\z/,
      "esi" => /\Ahighly_cited\z/
    }.freeze
    ROLES = { first_author: "first", cofirst_author: "cofirst", corresponding_author: "corresponding" }.freeze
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
      @research_ids = Array(site.data.dig("content", "research")).map { |area| area["id"] }
      @venue_classifications = (settings["venue_classifications"] || {}).transform_keys { |name| normalize(name) }
      @visible_classifications = CLASSIFICATION_KINDS & Array(settings.fetch("classification_labels", CLASSIFICATION_KINDS))
      @venue_labels = settings.fetch("venue_labels", {}).transform_keys { |name| normalize(name) }
    end

    def read
      path = File.join(@site.source, "_bibliography", "papers.bib")
      bibliography = BibTeX.open(path, parse_names: false)
      unless bibliography.errors.empty?
        raise Jekyll::Errors::FatalException, "Check the BibTeX syntax in _bibliography/papers.bib."
      end

      bibliography.replace.join
      papers = bibliography.entries.values.filter_map do |entry|
        next unless self.class.approved?(entry)

        publication(entry)
      end
      duplicate = papers.select { |paper| paper["doi"] }.group_by { |paper| paper["doi"].downcase }
        .values.find { |group| group.length > 1 }
      if duplicate
        keys = duplicate.map { |paper| paper["key"] }.join(", ")
        raise Jekyll::Errors::FatalException, "Duplicate publication DOI in #{keys}; review these entries."
      end
      missing_keys = @selected_keys - papers.map { |paper| paper["key"] }
      unless missing_keys.empty?
        Jekyll.logger.warn "Publications:", "selected_order contains unknown or non-public keys: #{missing_keys.join(', ')}"
      end
      papers.sort_by { |paper| [-paper["year"].to_i, paper["title"].downcase, paper["key"]] }
    end

    private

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

    def authors(entry)
      source = value(entry, :author)
      return [] unless source

      names = BibTeX::Names.parse(source)
      unless names && !names.to_a.empty?
        raise Jekyll::Errors::FatalException, "Check BibTeX author names in #{entry.key}."
      end

      # Each role keeps its own list even when several roles identify the same authors.
      role_positions = ROLES.map { |field, role| [role, value(entry, field).to_s.split(/[\s,]+/).map(&:to_i)] }.to_h
      names.each_with_index.map do |name, index|
        full_name = display(name.display_order)
        {
          "name" => full_name,
          "owner" => [full_name, display(name.to_s)].any? { |form| @aliases.include?(normalize(form)) },
          "roles" => role_positions.keys.select { |role| role_positions[role].include?(index + 1) }
        }
      end
    end

    def type(entry, status)
      explicit = value(entry, :site_type)
      if explicit && !TYPES.include?(explicit)
        raise Jekyll::Errors::FatalException, "BibTeX #{entry.key}: unrecognized site_type."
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
        raise Jekyll::Errors::FatalException, "BibTeX #{entry.key}: publication status and type conflict or require clarification."
      end

      kind
    end

    def citation(entry)
      fields = CITATION_FIELDS.to_h { |field| [field, entry[field]] }.compact
      BibTeX::Entry.new(fields.merge(bibtex_key: entry.key, bibtex_type: entry.type)).to_s.strip
    end

    def classifications(entry, venue, kind)
      defaults = {}
      if %w[journal conference].include?(kind) && !value(entry, :venue_classification).to_s.casecmp?("false")
        defaults = @venue_classifications[normalize(venue)] || {}
      end
      @visible_classifications.filter_map do |key|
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
        { "kind" => key, "value" => label, "source" => display(basis&.to_s) }
      end
    end

    def publication(entry)
      title = display(value(entry, :title))
      if title.to_s.empty?
        raise Jekyll::Errors::FatalException, "A public BibTeX entry is missing its title (#{entry.key})."
      end

      status = value(entry, :status)&.downcase
      unless STATUSES.include?(status)
        raise Jekyll::Errors::FatalException, "BibTeX #{entry.key}: reviewed records require status (#{STATUSES.join(', ')})."
      end
      kind = type(entry, status)
      patent_status = value(entry, :patent_status)&.downcase
      if kind == "patent" && !PATENT_STATUSES.include?(patent_status)
        raise Jekyll::Errors::FatalException, "BibTeX #{entry.key}: public patents require patent_status (#{PATENT_STATUSES.join(', ')})."
      end
      venue = display(value(entry, :journal) || value(entry, :journaltitle) || value(entry, :booktitle) ||
                      value(entry, :publisher) || value(entry, :eprinttype) || value(entry, :archiveprefix))
      year = (value(entry, :year) || value(entry, :date)).to_s[/\A\d{4}\b/]
      doi = value(entry, :doi)&.sub(%r{\A(?:https?://(?:dx\.)?doi\.org/|doi:\s*)}i, "")
      if doi && !doi.match?(%r{\A10\.\d{4,9}/[^\s[:cntrl:]<>]+\z})
        raise Jekyll::Errors::FatalException, "BibTeX #{entry.key}: malformed DOI."
      end

      {
        "key" => entry.key, "id" => "pub-#{Digest::SHA256.hexdigest(entry.key)[0, 16]}",
        "title" => title, "authors" => authors(entry), "venue" => venue, "year" => year,
        "type" => kind, "status" => status,
        "selected" => @selected_keys.include?(entry.key) || value(entry, :selected)&.downcase == "true",
        "research" => value(entry, :research).to_s.split(/\s*,\s*/).map(&:strip).uniq & @research_ids,
        "venue_key" => normalize(venue), "venue_label" => display(value(entry, :venue_short)) || @venue_labels[normalize(venue)],
        "volume" => display(value(entry, :volume)),
        "issue" => display(value(entry, kind == "patent" ? :issue : :number) || value(entry, :issue)),
        "patent_number" => kind == "patent" ? value(entry, :number) : nil,
        "patent_status" => patent_status,
        "pages" => display(value(entry, :pages))&.gsub("--", "–"),
        "doi" => doi, "doi_url" => doi && "https://doi.org/#{CGI.escape(doi).gsub('%2F', '/')}",
        "classifications" => classifications(entry, venue, kind),
        "abstract" => display(value(entry, :abstract)), "keywords" => display(value(entry, :keywords)),
        "pdf" => value(entry, :pdf), "code" => value(entry, :code),
        "project" => value(entry, :project) || value(entry, :url), "bibtex" => citation(entry)
      }
    end
  end
end
