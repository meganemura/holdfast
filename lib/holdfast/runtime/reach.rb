# rbs_inline: enabled

# Loaded through RUBYOPT into each test process jitcatch starts, before the
# app: it records which lines of the app each test file ran, so a row can say
# whether a test reached the changed lines or only named the method. It runs
# with no holdfast code loaded and writes one JSON file per process.
# It loads json only when it writes, after the app's bundle is set up: a
# json loaded here would be Ruby's default copy, and an app that pins
# another version then fails to boot ("already activated json").
require "coverage"

# eval: true also counts code compiled from a file name, which is how
# ActionView runs a template. Branches tell whether the body of a
# `return x if y` ran, which line counts cannot.
# A call to a one-line `def x = y` adds no line count, only a method count.
Coverage.start(lines: true, branches: true, methods: true, eval: true) unless Coverage.running?

# Which of the values the change added or removed (HOLDFAST_VALUES, each
# value's text in base64, comma-separated) an input drew: a row written with
# that value. Reads do not count: a scope that selects by a constant puts
# every member in each query.
HOLDFAST_WANTED = ENV.fetch("HOLDFAST_VALUES", "").split(",").map { _1.unpack1("m0").to_s.force_encoding(Encoding::UTF_8) } #: Array[String]
HOLDFAST_DREW = [] #: Array[String]
unless HOLDFAST_WANTED.empty?
  attach = TracePoint.new(:end) do |tp|
    next unless defined?(ActiveSupport::Notifications)

    tp.disable
    ActiveSupport::Notifications.subscribe("sql.active_record") do |*event|
      payload = event.last
      sql = payload[:sql].to_s
      next unless sql.match?(/\A\s*(INSERT|UPDATE)/i)

      binds = payload[:type_casted_binds]
      binds = binds.call if binds.respond_to?(:call)
      seen = Array(binds).map(&:to_s) + sql.scan(/'((?:[^']|'')*)'/).flatten
      HOLDFAST_DREW.concat(HOLDFAST_WANTED & seen)
      HOLDFAST_DREW.uniq!
    end
  end
  attach.enable
end

# Which of the comparisons the change moved across equality (HOLDFAST_EQUAL,
# each "file:line" on head, comma-separated) ran with both sides equal: only
# such an input tells `>` from `>=`. The VM compares numbers without a method
# call, so the operators are wrapped only when there is a comparison to
# watch, and the caller's line is read only when the sides are equal.
HOLDFAST_EQUAL_WANTED = ENV.fetch("HOLDFAST_EQUAL", "").split(",") #: Array[String]
HOLDFAST_EQUAL = [] #: Array[String]
HOLDFAST_CWD = "#{Dir.pwd}/" #: String
# @rbs module-self Comparable
module HoldfastEqualSides
  # The caller two frames up is the app's line that compared.
  #: (untyped left, untyped right) -> void
  def self.note(left, right)
    return unless right == left && (here = Kernel.caller_locations(2, 1)&.first)

    place = "#{(here.absolute_path || here.path).to_s.delete_prefix(HOLDFAST_CWD)}:#{here.lineno}"
    HOLDFAST_EQUAL << place if HOLDFAST_EQUAL_WANTED.include?(place) && !HOLDFAST_EQUAL.include?(place)
  end

  #: (untyped other) -> bool
  def <(other)
    HoldfastEqualSides.note(self, other)
    super
  end

  #: (untyped other) -> bool
  def <=(other)
    HoldfastEqualSides.note(self, other)
    super
  end

  #: (untyped other) -> bool
  def >(other)
    HoldfastEqualSides.note(self, other)
    super
  end

  #: (untyped other) -> bool
  def >=(other)
    HoldfastEqualSides.note(self, other)
    super
  end
end
unless HOLDFAST_EQUAL_WANTED.empty?
  # Times, dates and strings compare through Comparable; BigDecimal loads
  # with the app, so it is wrapped once it is defined.
  [Integer, Float, Comparable].each { _1.prepend(HoldfastEqualSides) }
  decimals = TracePoint.new(:end) do |tp|
    next unless defined?(BigDecimal)

    tp.disable
    BigDecimal.prepend(HoldfastEqualSides)
  end
  decimals.enable
end

# What ran since the last take, as { file => lines } and { file => arms },
# for the app's own files. Each take clears the counts, so the file's total
# is the union of every take.
HOLDFAST_ROOT = "#{Dir.pwd}/" #: String
# `ruby file` keeps the file in $0, not in ARGV, as Minitest runs.
HOLDFAST_SCRIPT = $0 #: String
HOLDFAST_TOTAL = { "hits" => Hash.new { |h, k| h[k] = [] }, "arms" => Hash.new { |h, k| h[k] = [] } } #: Hash[String, Hash[String, Array[Integer | String]]]
# @rbs!
#   class Object
#     private def holdfast_take: () -> Hash[String, Hash[String, Array[Integer | String]]]
#   end
def holdfast_take
  hits = {} #: Hash[String, Array[Integer]]
  arms = {} #: Hash[String, Array[String]]
  # SimpleCov stops coverage from its own at_exit, which runs before this
  # file's; what each example ran was taken already.
  return { "hits" => hits, "arms" => arms } unless Coverage.running?

  Coverage.result(stop: false, clear: true).each do |path, counts|
    next unless path.start_with?(HOLDFAST_ROOT)

    relative = path.delete_prefix(HOLDFAST_ROOT)
    next unless relative.start_with?("app/", "lib/")

    lines = counts.is_a?(Hash) ? counts[:lines] : counts
    ran = Array(lines).each_with_index.filter_map { |count, i| i + 1 if count.to_i.positive? }
    methods = counts.is_a?(Hash) && counts[:methods] || {}
    ran |= methods.filter_map { |(_, _, first, _, last, _), n| first if first == last && n.positive? }
    taken = (counts.is_a?(Hash) && counts[:branches] || {}).values.flat_map { |a| a.filter_map { |(_, _, line, column, last, last_column), n| "#{line}:#{column}-#{last}:#{last_column}" if n.positive? } }
    hits[relative] = ran unless ran.empty?
    arms[relative] = taken unless taken.empty?
  end
  hits.each { |k, v| HOLDFAST_TOTAL["hits"][k] |= v }
  arms.each { |k, v| HOLDFAST_TOTAL["arms"][k] |= v }
  { "hits" => hits, "arms" => arms }
end

# One test file holds examples that agree and examples the change added, so
# a file's lines cannot say which example drew a new branch. Each example's
# own lines are kept by the line it is declared on, the line jitcatch
# reports for it.
HOLDFAST_EXAMPLES = {} #: Hash[Integer?, Hash[String, Hash[String, Array[Integer | String]]]]
# @rbs module-self RSpec::Core::Example
module HoldfastRSpecExample
  #: (*untyped) -> untyped
  def run(*)
    holdfast_take
    super
  ensure
    HOLDFAST_EXAMPLES[metadata[:line_number]] = holdfast_take
  end
end
# @rbs module-self Minitest::Test
module HoldfastMinitestTest
  #: (*untyped) -> untyped
  def run(*)
    holdfast_take
    super
  ensure
    line = (method(name).source_location&.last rescue nil)
    HOLDFAST_EXAMPLES[line] = holdfast_take if line
  end
end
holdfast_hook = TracePoint.new(:end) do |tp|
  if defined?(RSpec::Core::Example) && !RSpec::Core::Example.include?(HoldfastRSpecExample)
    RSpec::Core::Example.prepend(HoldfastRSpecExample)
    tp.disable
  elsif defined?(Minitest::Test) && !Minitest::Test.include?(HoldfastMinitestTest)
    Minitest::Test.prepend(HoldfastMinitestTest)
    Minitest.after_run { holdfast_write_reach } if Minitest.respond_to?(:after_run)
    tp.disable
  end
end
holdfast_hook.enable

# The record is written once the tests ran. Minitest runs them from its
# own at_exit, which `-rminitest/autorun` can register before this file
# loads, so this at_exit can come first; under autorun the record is
# written by Minitest.after_run, once.
HOLDFAST_WRITTEN = [] #: Array[bool]
# @rbs!
#   class Object
#     private def holdfast_write_reach: () -> void
#   end
def holdfast_write_reach
  dir = ENV["HOLDFAST_REACH_DIR"]
  test = [HOLDFAST_SCRIPT, *ARGV].reverse.find { _1.include?(".jitcatch/") }
  return unless dir && test && HOLDFAST_WRITTEN.empty?

  HOLDFAST_WRITTEN << true

  require "json"
  holdfast_take
  record = { "side" => ENV["TEST_ENV_NUMBER"], "test" => test.sub(%r{\A.*?\.jitcatch/}, ""), "hits" => HOLDFAST_TOTAL["hits"],
             "drew" => HOLDFAST_DREW, "equal" => HOLDFAST_EQUAL, "arms" => HOLDFAST_TOTAL["arms"], "examples" => HOLDFAST_EXAMPLES.compact }
  File.write(File.join(dir, "reach-#{ENV["TEST_ENV_NUMBER"]}-#{Process.pid}.json"), JSON.generate(record))
end

at_exit do
  autorun = defined?(Minitest) && Minitest.class_variable_defined?(:@@installed_at_exit) && Minitest.class_variable_get(:@@installed_at_exit)
  holdfast_write_reach unless autorun
end
