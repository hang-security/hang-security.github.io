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
end
puts "Bibliography checks passed."
