# frozen_string_literal: true

require "jekyll"
require "fileutils"
require "tmpdir"
require_relative "../_plugins/bibliography"

BibTeX.log.level = Logger::FATAL

def check(condition, description)
  abort description unless condition
end

Dir.mktmpdir do |source|
  path = File.join(source, AcademicSite::Bibliography::PATH)
  FileUtils.mkdir_p(File.dirname(path))
  data = {
    "profile" => { "name" => { "en" => "Hang Liu", "zh" => "刘行" } },
    "publication_settings" => { "owner_aliases" => ["Liu, Hang"] }
  }
  bibliography = AcademicSite::Bibliography.new(Struct.new(:source, :data).new(source, data))
  sample = <<~BIB
    @article{paper,
      title = {加密测试},
      author = {刘行 and 其他作者 and 第三位作者},
      journal = {刊名},
      ccf = {T1},
      public = {true},
      status = {early_access},
      corresponding_author = {1,3},
      cofirst_author = {1,2},
      student_author = {2,3},
      first_author = {1},
      note = {Print note}
    }
  BIB
  File.write(path, sample)
  paper = bibliography.read(require_approval: true).fetch(0)
  check(paper["language"] == "zh", "Chinese title should determine language.")
  check(paper["authors"].first["owner"], "Chinese owner name should be matched.")
  check(paper["authors"].map { |author| author["roles"] } ==
        [%w[corresponding cofirst], %w[cofirst student], %w[corresponding student]],
        "Multiple roles, multiple authors and legacy first_author should be supported.")
  check(paper["classifications"].first["value"] == "T1", "T1 should survive without conversion.")
  check(paper["bibtex"].include?("Print note") &&
        !paper["bibtex"].match?(/ccf|student_author|cofirst_author|corresponding_author|first_author|language/),
        "Copyable BibTeX should contain only citation fields.")
  File.write(path, sample.sub("刘行 and", "Liu, Hang and").sub("title =", "language = {en},\n  title ="))
  paper = bibliography.read.fetch(0)
  check(paper["language"] == "en" && paper["authors"].first["owner"], "An explicit language and the reversed owner name should work.")

  invalid = [
    [sample.sub("student_author = {2,3}", "student_author = {4}"), ":10: paper: student_author:"],
    [sample.sub("cofirst_author = {1,2}", "cofirst_author = {abc}"), ":9: paper: cofirst_author:"],
    [sample.sub("public = {true}", "public = {false}"), ":6: paper: public:"],
    [sample.sub("status = {early_access}", "status = {unknown}"), ":7: paper: status:"],
    [sample.sub("ccf = {T1}", "ccf = {T0}"), ":5: paper: ccf:"],
    [sample.sub("title =", "doi = {not-a-doi},\n  title ="), ":2: paper: doi:"],
    [sample + sample, ":14: paper: citation key:"],
    [sample[0...-2], ":1: paper: syntax:"],
    [sample.b + "\xff".b, ":14: encoding:"]
  ]
  with_doi = sample.sub("title =", "doi = {10.1234/example},\n  title =")
  invalid << [with_doi + with_doi.sub("{paper,", "{other,"), "duplicate DOI in paper, other"]
  invalid.each do |source_text, expected|
    File.binwrite(path, source_text)
    begin
      bibliography.read(require_approval: true)
      abort "Invalid record accepted (expected #{expected})."
    rescue Jekyll::Errors::FatalException => error
      check(error.message.include?(expected), "Expected #{expected}, got #{error.message}")
    end
  end

  data["publication_settings"]["classification_labels"] = []
  bibliography = AcademicSite::Bibliography.new(Struct.new(:source, :data).new(source, data))
  papers = [
    ["z_t1_first", "刘行 and Other Author", "T1", "", 2026],
    ["y_first", "Hang Liu and Other Author", "C", "", 2026],
    ["x_student", "Student Author and Liu, Hang", "A", "student_author = {1},", 2026],
    ["w_corresponding", "Other Author and 刘行", "B", "corresponding_author = {2},", 2026],
    ["v_a_other", "Other Author and Liu, Hang", "A", "corresponding_author = {1},", 2026],
    ["u_other", "Other Author and 刘行", "C", "student_author = {2},", 2026],
    ["a_newest", "Other Author and Hang Liu", "C", "", 2027]
  ]
  File.write(path, papers.reverse.map do |key, authors, ccf, role, year|
    "@article{#{key}, title={#{key}}, author={#{authors}}, journal={Journal}, year={#{year}}, " \
      "ccf={#{ccf}}, #{role} status={published}, public={true}}"
  end.join("\n"))
  sorted = bibliography.read
  expected = %w[a_newest z_t1_first y_first w_corresponding x_student v_a_other u_other]
  check(sorted.map { |paper| paper["key"] } == expected, "Year and authorship groups should sort independently of label visibility.")

  data["publication_settings"].merge!(
    "owner_aliases" => ["Liu, Hang", "H. Liu"],
    "legacy_supervisor_first_keys" => %w[supervisor_first supervisor_corresponding]
  )
  bibliography = AcademicSite::Bibliography.new(Struct.new(:source, :data).new(source, data))
  author_cases = [
    ["first", "Hang Liu and Other Author", "", true],
    ["first_alias", "H. Liu and Other Author", "", true],
    ["cofirst", "Other Author and Second Author and Liu, Hang", "cofirst_author={1,3},", true],
    ["student_with_owner_corresponding", "Student Author and Other Author and 刘行",
     "student_author={1}, corresponding_author={2,3},", true],
    ["supervisor_first", "Supervisor Author and Hang Liu", "cofirst_author={2},", false],
    ["supervisor_corresponding", "Supervisor Author and Hang Liu",
     "cofirst_author={2}, corresponding_author={2},", true],
    ["roles_of_other_authors", "Other Author and Second Author and Hang Liu",
     "cofirst_author={1,2}, corresponding_author={2},", false],
    ["only_student_first", "Student Author and Liu, Hang", "student_author={1},", false],
    ["only_legacy_first", "Other Author and Hang Liu", "first_author={2}, selected={true},", false],
    ["no_owner", "Other Author and Second Author", "corresponding_author={1,2},", false]
  ]
  File.write(path, author_cases.map do |key, authors, fields, _|
    "@article{#{key}, title={#{key}}, author={#{authors}}, journal={Journal}, year={2026}, " \
      "#{fields} status={published}, public={true}}"
  end.join("\n"))
  by_key = bibliography.read.to_h { |entry| [entry["key"], entry] }
  author_cases.each do |key, _, _, expected|
    check(by_key.fetch(key)["owner_first_or_corresponding"] == expected, "Unexpected author filter result for #{key}.")
  end

  data["publication_settings"].merge!(
    "classification_labels" => %w[ccf cas],
    "venue_labels" => { "Journal" => "JRN", "J. Name" => "JRN", "刊名" => "CHN" },
    "venue_citations" => { "JRN" => "J. Name" },
    "venue_classifications" => { "JRN" => { "cas" => 2, "cas_top" => true, "show_ccf" => false } }
  )
  bibliography = AcademicSite::Bibliography.new(Struct.new(:source, :data).new(source, data))
  related = sample.sub("{paper,", "{override,").sub("journal = {刊名},", "journal = {J. Name},\n  cas = {1},\n  cas_top = {false},")
  File.write(path, sample.sub("journal = {刊名}", "journal = {Journal}") + related)
  papers = bibliography.read.to_h { |entry| [entry["key"], entry] }
  inherited = papers.fetch("paper")
  override = papers.fetch("override")
  check(papers.values.map { |entry| entry["venue_key"] }.uniq == ["jrn"], "Names mapped to one abbreviation should share one venue facet.")
  check(inherited["ccf_grade"] == "T1" && inherited["classifications"].map { |tag| tag["kind"] } == ["cas"],
        "Venue visibility should hide CCF only from the page.")
  check(inherited["classifications"].first.values_at("value", "top", "inline_rank") == ["2", true, true],
        "The abbreviation should inherit its CAS Top badge.")
  check(override["classifications"].first.values_at("value", "top") == ["1", false],
        "Paper-level CAS zone and Top fields should override the venue.")
  check(inherited.values_at("venue_label", "venue_citation") == ["JRN", "J. Name"] &&
        inherited["bibtex"].include?("journal = {Journal}"),
        "The badge and abbreviated citation should be separate from the journal in BibTeX.")
  File.write(path, sample)
  native = bibliography.read.fetch(0)
  check(native.values_at("venue_label", "venue_citation", "venue_key") == [nil, "刊名", "chn"],
        "Chinese venues should keep their original name and omit the badge.")
end
puts "Bibliography checks passed."
