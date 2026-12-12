# Evidence from one side alone is not a comparison.
require "minitest/autorun"
require "open3"
require "tmpdir"
require_relative "../lib/holdfast"

class EvidenceTest < Minitest::Test
  def result(kind)
    source = Holdfast::Stages::Diff::Source.new(path: "spec/book_spec.rb", targets: [], origin: "authored", edited: [1])
    outcome = Holdfast::Stages::Diff::Outcome.new(source:, test: { "line" => 1 }, kind:, reason: "", evidence: "", repro: "", next_step: "check the failure")
    reach = { source.path => { "2" => { "app/book.rb" => [7] } } }
    reach[source.path]["1"] = { "app/book.rb" => [7] } if kind == "clean"
    Holdfast::Stages::Diff::Result.new(outcomes: [outcome], reach:, failure: nil)
  end

  def test_a_head_only_spec_cannot_clear_a_reader
    Dir.mktmpdir do |root|
      Holdfast::Change.git(root, "init", "-q")
      Holdfast::Change.git(root, "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "--allow-empty", "-qm", "base")
      change = Holdfast::Change.read(root, base_ref: "HEAD", named: [])
      reader = Holdfast::Target.new(name: "app/book.rb:7", kind: "reader", file: "app/book.rb", line: 7, why: ["read"],
                                    tests: [], source: nil, reader: nil, span: {})
      %w[no_base unchecked clean].each do |kind|
        diff = result(kind)
        owner = Holdfast::Stages::Fold.owners(diff, [], {})
        assert_equal({ 0 => nil }, owner)
        row = Holdfast::Stages::Fold.value_row("Book::LABEL", [reader], diff, owner, change)
        assert_equal(kind == "clean" ? "clean" : "unchecked", row.kind, kind)
      end
    end
  end

  def test_a_silent_probe_failure_keeps_the_exit_code
    Dir.mktmpdir do |root|
      change = Holdfast::Change.new(root, "base", "head", "main", "hunt", [])
      record = Holdfast::Record.new("side_setup" => "exit 17")
      row = Holdfast::Stages::Hunt.draft(change, record, root, {})
      assert_equal "unchecked", row.kind
      assert_includes row.reason, "exited 17"
    end
  end

  def test_no_workers_cannot_report_a_successful_hunt
    script = File.expand_path("../lib/holdfast/sequences/run.rb", __dir__)
    Dir.mktmpdir do |root|
      %w[-j --cases --timeout].each do |option|
        output, status = Open3.capture2e(RbConfig.ruby, script, option, "0", "--json", "out.json", "area.rb", chdir: root)
        refute status.success?, output
        assert_includes output, "#{option} must be positive"
        refute File.exist?(File.join(root, "out.json"))
      end
    end
  end
end
