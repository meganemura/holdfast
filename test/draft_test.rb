# Drafts of a scope whose body a draft cannot fill, read without a repository.
require "minitest/autorun"
require "tmpdir"
require_relative "../lib/holdfast"

class DraftTest < Minitest::Test
  def test_a_non_method_target_needs_a_method_name
    result = draft("Hold", nil)
    assert_nil result.path
    assert_match(/method name/, result.holes.first)
  end

  def test_destructured_arguments_ask_for_inputs_instead_of_crashing
    ["def self.cut((a,b)); a; end", "def self.cut(*rest, (a,b)); b; end"].each do |source|
      result = draft("Hold.cut", source)
      assert_nil result.path
      assert_match(/destructured/, result.holes.first)
    end
  end

  def test_required_parameters_after_a_rest_are_not_dropped
    Dir.mktmpdir do |root|
      Holdfast::Change.git(root, "init", "-q")
      Holdfast::Change.git(root, "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "--allow-empty", "-qm", "base")
      result = draft("Hold.cut", "def self.cut(*rest, on_record); on_record; end", root:)
      refute result.complete?
      assert_includes result.holes, "on_record"
    end
  end

  def draft(name, source, root: "/nonexistent")
    target = Holdfast::Target.new(name:, kind: "method", file: "app/models/hold.rb", line: 1, why: ["modified"],
                                  tests: [], source:, reader: nil, span: {})
    change = Holdfast::Change.new(root:, base: "HEAD", head: "b", base_label: "main", mode: "change", named: [])
    return yield Holdfast::Draft.new(change, "HEAD", target) if block_given?

    Holdfast::Draft.for(change, "HEAD", target)
  end

  def test_a_pathless_draft_explains_why_it_cannot_be_written
    draft("Hold.open", "scope :open, &OPEN") do |writer|
      error = assert_raises(Holdfast::Error) { writer.write(writer.result) }
      assert_includes error.message, "no def found for open"
    end
  end

  def test_a_scope_given_as_a_block_argument_has_no_body_to_draft
    result = draft("Hold.open", "scope :open, &OPEN")
    assert_nil result.path
    assert_equal ["no def found for open"], result.holes
  end

  def test_a_scope_that_reads_it_or_a_numbered_parameter_asks_for_inputs
    ["scope :since, -> { where(\"created_at > ?\", it) }", "scope :since, -> { where(\"created_at > ?\", _1) }"].each do |source|
      result = draft("Hold.since", source)
      assert_nil result.path
      assert_match(/takes `_1` or `it` parameters/, result.holes.first)
    end
  end
end
