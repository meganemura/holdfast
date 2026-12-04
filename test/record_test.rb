# The boot test the record picks from an app's files alone, with no
# database.
require "minitest/autorun"
require "tmpdir"
require "fileutils"
require_relative "../lib/holdfast"

class RecordTest < Minitest::Test
  def write(dir, path, text)
    FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
    File.write(File.join(dir, path), text)
  end

  def commit(dir)
    git = ->(*args) { system("git", "-c", "user.name=t", "-c", "user.email=t@example.test", *args, chdir: dir, out: File::NULL, err: File::NULL) }
    git.("init", "-q")
    git.("add", ".")
    git.("commit", "-qm", "base")
  end

  # git lists a tracked symlink by its own path, not the files under it, so
  # no spec counted as committed and setup ran no boot test.
  def test_a_spec_folder_that_is_a_symlink_still_has_a_smallest_spec
    Dir.mktmpdir do |repo|
      write(repo, "shared/specs/models/big_spec.rb", "x" * 50)
      write(repo, "shared/specs/models/small_spec.rb", "x")
      FileUtils.mkdir_p(File.join(repo, "app"))
      File.symlink("../shared/specs", File.join(repo, "app", "spec"))
      commit(repo)
      write(repo, "shared/specs/models/new_spec.rb", "")

      assert_equal "spec/models/small_spec.rb", Holdfast::Record.smallest_test(File.join(repo, "app"), "rspec")
    end
  end

  # A spec the agent is still writing is not committed, and a failing one
  # picked as the boot test failed setup for every later command.
  def test_an_uncommitted_spec_is_never_the_boot_test
    Dir.mktmpdir do |app|
      write(app, "spec/spec_helper.rb", "require \"json\"\n")
      commit(app)
      write(app, "spec/models/new_spec.rb", "raise \"half written\"\n")

      assert_nil Holdfast::Record.smallest_test(app, "rspec")
    end
  end
end
