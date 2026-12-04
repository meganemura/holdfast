# The lines a row quotes from a setup that failed, read from the output of
# real failures with no database: a rake task and a Bundler that cannot
# find a gem.
require "minitest/autorun"
require_relative "../lib/holdfast"

class SetupOutputTest < Minitest::Test
  RAKE = <<~OUT
    bin/rails aborted!
    Probe::Unreachable: db.internal is unreachable (Probe::Unreachable)
    /app/config/initializers/probe.rb:2:in '<main>'
    /app/config/environment.rb:5:in '<top (required)>'
    Tasks: TOP => db:prepare
    (See full trace by running task with --trace)
  OUT

  BUNDLER = <<~OUT
    /ruby/lib/ruby/4.0.0/bundler/resolver.rb:375:in 'Bundler::Resolver#raise_not_found!': Could not find gem 'hegeltest (= 0.0.1)' in locally installed gems. (Bundler::GemNotFound)

    The source contains the following gems matching 'hegeltest':
      * hegeltest-0.5.2-x86_64-linux
    \tfrom /ruby/lib/ruby/4.0.0/bundler/resolver.rb:582:in 'block in Bundler::Resolver#prepare_dependencies'
    \tfrom /ruby/lib/ruby/4.0.0/bundler/setup.rb:32:in '<top (required)>'
    \tfrom <internal:/ruby/lib/ruby/4.0.0/rubygems/core_ext/kernel_require.rb>:139:in 'Kernel#require'
  OUT

  # The hunt quoted the first line that said "error", and with none it
  # quoted rake's trailer, `(See full trace ...)`, in place of the cause;
  # a backtrace line came first here.
  def test_the_error_rake_aborted_on_comes_first_whatever_its_class_is_called
    lines = Holdfast::Record.failure_lines(RAKE)

    assert_equal "Probe::Unreachable: db.internal is unreachable (Probe::Unreachable)", lines.first
    refute lines.any? { _1.start_with?("Tasks:", "(See full trace") }, lines.inspect
  end

  # The header that says base did not set up carried every `from` frame
  # of Bundler's backtrace.
  def test_the_frames_after_an_uncaught_error_are_left_out
    lines = Holdfast::Record.failure_lines(BUNDLER)

    assert_includes lines.first, "Could not find gem 'hegeltest (= 0.0.1)'"
    refute lines.any? { _1.include?("from /") }, lines.inspect
  end
end
