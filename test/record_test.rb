# What the record learns from an app's files alone: the boot test it picks
# and the database URL it names. Neither needs a database.
require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "uri"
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

  # An @ or a / in a password ends the user part or the host of a URL
  # unless it is encoded.
  def test_a_password_with_an_at_sign_and_a_slash_keeps_the_host_and_reads_back
    Dir.mktmpdir do |dir|
      write(dir, "config/database.yml", "test:\n  adapter: postgresql\n  username: app\n  password: p@ss/word\n  host: db\n")
      url = URI.parse(Holdfast::Record.read_facts(dir).dig("database", "url"))

      assert_equal "db", url.host
      assert_equal "app", URI.decode_www_form_component(url.user)
      assert_equal "p@ss/word", URI.decode_www_form_component(url.password)
    end
  end
end
