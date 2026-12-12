# Whether the tests that ran a changed method drew what the change added,
# read from the reach the recorder writes, with no database.
require "minitest/autorun"
require "prism"
require "tmpdir"
require_relative "../lib/holdfast"

class DrawnTest < Minitest::Test
  SOURCE = <<~RUBY
    class PlanChange
      def call
        return :refused if @target.archived?
        :done
      end
    end
  RUBY

  def test_two_case_arms_on_one_line_require_two_distinct_hits
    Dir.mktmpdir do |root|
      file = "app/fees.rb"
      FileUtils.mkdir_p(File.join(root, "app"))
      File.write(File.join(root, file), "def fee(x); 0; end\n")
      git = ->(*args) { Holdfast::Change.git(root, "-c", "user.name=t", "-c", "user.email=t@example.test", *args) }
      git.("init", "-q")
      git.("add", ".")
      git.("commit", "-qm", "base")
      text = "def fee(x); case x; when 1 then :a; when 2 then :b; end; end"
      File.write(File.join(root, file), "#{text}\n")
      change = Holdfast::Change.read(root, base_ref: "HEAD", named: [])
      target = Holdfast::Target.new(name: "Fees#fee", kind: "method", file:, line: 1, why: [], tests: [], source: text,
                                    reader: nil, span: { "new_start" => 1, "new_end" => 1 })
      needs = Holdfast::Drawn.needs(change, target, { file => { "head" => [1] } })
      assert_equal 2, needs.size
      a, b = [":a", ":b"].map { |v| "1:#{text.index(v)}-1:#{text.index(v) + v.size}" }
      assert_equal [a, b], needs.map(&:arm).sort
      reach = { "spec/a.rb" => { "2" => { file => [1], Holdfast::Stages::Diff::ARMS + file => [a] } } }
      missing = Holdfast::Drawn.missing(needs, [outcome("spec/a.rb", 1)], reach)
      assert_equal [b], missing.map(&:arm)
    end
  end

  def test_a_compound_arm_uses_the_span_of_all_statements
    source = "if x; a; b; end"
    _, arm, = Holdfast::Drawn.branches(Prism.parse(source).value, [1]).first
    assert_equal "1:6-1:10", arm
  end

  def need
    line, arm, = Holdfast::Drawn.branches(Prism.parse(SOURCE).value, [3]).first
    Holdfast::Drawn::Need.new(value: nil, file: "app/services/plan_change.rb", line:, arm:, why: "added")
  end

  # Drawn reads only the test file and the example line of an outcome.
  def outcome(path, line)
    source = Holdfast::Stages::Diff::Source.new(path:, targets: [], origin: "kept", edited: nil)
    Holdfast::Stages::Diff::Outcome.new(source:, test: { "line" => line }, kind: "", reason: "", evidence: "", repro: "", next_step: "")
  end

  # Every run of `return x if y` runs its line, so the line says nothing
  # about the body; only the arm the recorder saw taken does.
  def test_a_same_line_branch_counts_only_when_its_arm_was_taken
    file = "app/services/plan_change.rb"
    arms = Holdfast::Stages::Diff::ARMS + file
    passed_by = outcome("spec/a_spec.rb", 4)
    took = outcome("spec/b_spec.rb", 9)
    reach = {
      "spec/a_spec.rb" => { "2" => { file => [3, 4], arms => ["3:4-3:20"] } },
      "spec/b_spec.rb" => { "2" => { file => [3], arms => [need.arm] } }
    }

    assert_equal [need], Holdfast::Drawn.missing([need], [passed_by], reach)
    assert_empty Holdfast::Drawn.missing([need], [took], reach)
  end

  # One file holds the examples that agree and the one the change added;
  # the file's union must not lend the new example's arm to the others.
  def test_an_example_is_judged_by_its_own_lines_when_they_were_kept
    file = "app/services/plan_change.rb"
    arms = Holdfast::Stages::Diff::ARMS + file
    old = outcome("spec/plan_change_spec.rb", 4)
    added = outcome("spec/plan_change_spec.rb", 44)
    reach = {
      "spec/plan_change_spec.rb" => { "2" => { file => [3, 4], arms => [need.arm] } },
      "spec/plan_change_spec.rb:4" => { "2" => { file => [3, 4], arms => [] } },
      "spec/plan_change_spec.rb:44" => { "2" => { file => [3], arms => [need.arm] } }
    }

    assert_equal [need], Holdfast::Drawn.missing([need], [old], reach)
    assert_empty Holdfast::Drawn.missing([need], [added], reach)
    assert_equal [3, 4], Holdfast::Stages::Diff.ran(reach, outcome("spec/plan_change_spec.rb", 7), "2")[file]
  end
end
