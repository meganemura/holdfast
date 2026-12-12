# The pin and sequence comparisons as they see the app's JSON.
require "minitest/autorun"
require_relative "../lib/holdfast"
require_relative "../lib/holdfast/runtime/observe"

class ObserveTest < Minitest::Test
  def test_an_absent_key_differs_from_an_explicit_null
    empty = { "returns" => [{}] }
    present = { "returns" => [{ "note" => nil }] }
    assert_equal ["returns[0].note: base (missing), head (none)"], Holdfast::Observe.differences(empty, present)
    assert_equal ["returns[0].note: base (none), head (missing)"], Holdfast::Observe.differences(present, empty)
    assert_equal ["x: base false, head (missing)"], Holdfast::Observe.differences({ "x" => false }, {})
    assert_empty Holdfast::Observe.differences(present, present)
  end

  def test_a_bad_pin_target_reports_the_target
    error = assert_raises(ArgumentError) { Holdfast::Observe.observe(self, {}, "Hold") }
    assert_includes error.message, "Hold"
  end

  def step(number, outcome = "ok")
    seq = %w[book cancel]
    { "area" => "desk", "seq" => seq, "index" => 0, "step" => number, "action" => seq[number - 1], "outcome" => outcome }
  end

  def rows(base, head)
    Holdfast::Stages::Observe.rows(base, head, ["desk.rb"], nil)
  end

  def test_an_empty_or_incomplete_run_is_not_clean
    full = [step(1), step(2)]
    failed = [step(0, "setup failed").merge("action" => "(setup)")]
    [[[], []], [full, []], [[step(1)], full], [full, [step(1)]], [failed, failed],
      [full, failed], [[step(1)], [step(1)]], [full, [step(1), step(1)]]].each do |base, head|
      assert_equal ["unchecked"], rows(base, head).map(&:kind), [base, head].inspect
    end
    assert_equal ["clean"], rows(full, full.reverse).map(&:kind)
  end

  def test_only_the_first_difference_of_an_ordering_counts
    changes = rows([step(1), step(2)], [step(2, "changed"), step(1, "changed")])
    assert_equal ["unintended_change"], changes.map(&:kind)
    assert_includes changes.first.reason, "book"
  end

  def test_intent_matches_the_changed_action
    full = [step(1), step(2)]
    changes = Holdfast::Stages::Observe.rows(full, [step(1), step(2, "changed")], ["desk.rb"], "cancel")
    assert_equal ["intended_change"], changes.map(&:kind)
  end

  def test_an_incomplete_order_does_not_hide_a_difference
    result = rows([step(1), step(2)], [step(1, "changed")])
    assert_equal %w[unchecked unintended_change], result.map(&:kind).sort
  end
end
