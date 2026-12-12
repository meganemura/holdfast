# Runs the skill's examples and a short hunt on the clinic fixture moved to
# SQLite: its Gemfile names sqlite3 in place of pg and its database.yml names
# one file. Races and the hunt empty their tables with SQL that SQLite takes,
# and each side gets a database file of its own under .holdfast/db/, so the
# app's own test database is never written. Needs the sqlite3 gem installed
# for this Ruby, so it skips without it; HOLDFAST_SQLITE=required makes that
# a failure.
require "minitest/autorun"
require "json"
require "tmpdir"
require "fileutils"
require "yaml"
require "open3"
require_relative "skill_examples_test"

class SqliteTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def sqlite_clinic(dir, sequences: false)
    sqlite = Gem::Specification.find_all_by_name("sqlite3").max_by(&:version)
    unless sqlite
      flunk "HOLDFAST_SQLITE=required and the sqlite3 gem is not installed" if ENV["HOLDFAST_SQLITE"] == "required"
      skip "install the sqlite3 gem to run the fixture on SQLite"
    end
    app = File.join(dir, "clinic")
    FileUtils.cp_r(File.join(__dir__, "fixture", "clinic"), app)
    gemfile = File.join(app, "Gemfile")
    File.write(gemfile, File.read(gemfile).sub(/^gem "pg".*$/, %(gem "sqlite3", "#{sqlite.version}")))
    if sequences
      require_relative "../lib/holdfast/version"
      File.open(gemfile, "a") { |file| file.puts %(gem "hegeltest", "#{Holdfast::HEGELTEST_VERSION}", require: false) }
    end
    File.write(File.join(app, "config", "database.yml"), "test:\n  adapter: sqlite3\n  database: storage/test.sqlite3\n  timeout: 5000\n")
    File.write(File.join(app, ".gitignore"), "/.holdfast/\n/log/\n/tmp/\n/storage/\n")
    out, status = Open3.capture2e({ "BUNDLE_GEMFILE" => gemfile }, "bundle", "lock", "--local", chdir: app)
    assert status.success?, out
    git = ->(*args) { Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", *args, chdir: app) }
    git.("init", "-q", "-b", "main")
    git.("add", "-A")
    git.("commit", "-qm", "clinic")
    app
  end

  def test_check_support_names_only_known_absences_and_always_shows_an_outcome
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir)
      script = <<~'RUBY'
        require_relative "config/environment"
        require "holdfast/runtime/check_support"
        show = Object.new.extend(HoldfastCheck)
        failure = NameError.new("uninitialized constant Missing")
        puts JSON.generate([
          HoldfastCheck.absent(failure),
          HoldfastCheck.absent(NameError.new("uninitialized constant Missing", :Missing)),
          HoldfastCheck.absent(ActionController::RoutingError.new("")),
          HoldfastCheck.absent(NoMethodError.new("missing", :fetch, receiver: Class.new.new)),
          show.send(:holdfast_show, Class.new.new),
          HoldfastCheck.first_lines(RuntimeError.new("")),
          HoldfastCheck::Job.new("Deliver", [], nil, nil, "ready").inspect,
          HoldfastCheck::Job.new("Deliver", [], 2, nil, "scheduled").inspect
        ])
      RUBY
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      assert_equal [nil, "no constant Missing", "no route", "no method fetch on an anonymous class",
                    "(anonymous class)", "RuntimeError", "Deliver() ready", "Deliver() in 2s scheduled"],
                   JSON.parse(out.lines.last)
    end
  end

  def test_a_failed_setup_or_action_keeps_the_original_error_without_a_backtrace
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir, sequences: true)
      script = <<~'CODE'
        require "holdfast/sequences/propose"
        error = Class.new(StandardError) { def backtrace = nil }
        def setup_message(&setup)
          definition = Sequences::Definition.new("calendar", shared: false)
          definition.setup(&setup)
          Sequences::Runner.new(definition).reset!
        rescue StandardError => e
          [e.class.name, e.message]
        end
        setup = setup_message { raise error, "missing calendar" }
        factory = setup_message { create(:missing_factory) }
        empty = setup_message { world_size(:appointments, 4..2) }
        definition = Sequences::Definition.new("visit", shared: false)
        definition.setup { world_size(:appointments, 1..2) }
        runner = Sequences::Runner.new(definition)
        runner.reset!(sizes: [10])
        definition.action(:book) { raise error, "missing date" }
        stats = Sequences.probe(definition, walks: 1, steps: 1)
        definition.action(:book) { raise error, "" }
        blank = Sequences.probe(definition, walks: 1, steps: 1)
        definition.action(:book) { 503 }
        failed = Sequences.probe(definition, walks: 1, steps: 1)
        puts JSON.generate([setup, factory, empty, runner.log.first[:label],
                            stats[:book][:errors], blank[:book][:errors], failed[:book][:errors]])
      CODE
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      setup, factory, empty, label, errors, blank, failed = JSON.parse(out.lines.last)
      assert_equal "Sequences::SetupError", setup.first
      assert_includes setup.last, "missing calendar"
      assert_includes factory.last, "create(:missing_factory) failed"
      assert_includes empty.last, "appointments"
      assert_includes empty.last, "4..2"
      assert_equal "appointments 2", label
      assert_equal({ "missing date" => 1 }, errors)
      assert_equal({ "Sequences::Failure" => 1 }, blank)
      assert_equal({ "book answered HTTP 503" => 1 }, failed)
    end
  end

  def test_an_empty_probe_leaves_the_fixture_alone
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir, sequences: true)
      script = <<~'CODE'
        require "holdfast/sequences/propose"
        FactoryBot.create(:appointment, patient_token: "before")
        stats = Propose.probe([])
        unscoped = Propose::Draft.new(:create, {}, "{}", :route, nil, nil)
        raise "unexpected door" if Propose.door_key(unscoped)
        definition = Sequences::Definition.new("manual", shared: false)
        definition.action(:pending, record: :TODO) { raise "must not run" }
        skipped = Sequences.probe(definition, walks: 1, steps: 1)
        puts JSON.generate([stats, skipped[:pending][:runs], Appointment.pluck(:patient_token)])
      CODE
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      assert_equal [{}, 0, ["before"]], JSON.parse(out.lines.last)
    end
  end

  def test_new_bounds_run_inside_the_shared_rules_even_with_a_trailing_helper
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir, sequences: true)
      script = <<~'CODE'
        require "holdfast/sequences/propose"
        %i[slots_left max_visits visits_count percent_complete].each do |column|
          Appointment.connection.add_column(:appointments, column, :integer)
        end
        Appointment.reset_column_information
        path = Rails.root.join("invariants.rb")
        ["module AppointmentNotes; end", "Sequences.everywhere do"].each do |source|
          path.write(source)
          raise "changed unrelated or incomplete code" unless Propose.add_drafted(path).empty? && path.read == source
        end
        path.write(<<~RULES)
          # Café hours
          Sequences.everywhere do
            invariant(:appointments_percent_complete_within_0_100) { "custom" }
          end

          module AppointmentNotes
            def self.title = "Schedule"
          end
        RULES
        added = Propose.add_drafted(path)
        again = Propose.add_drafted(path)
        load path
        rules = Sequences::Definition.new("calendar").invariants
        FactoryBot.create(:appointment, slots_left: -1, max_visits: 2, visits_count: 3)
        puts JSON.generate([added, again, rules.transform_values(&:call), AppointmentNotes.title])
      CODE
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      added, again, rules, title = JSON.parse(out.lines.last)
      assert_equal %w[appointments_slots_left_not_negative appointments_visits_count_within_max_visits], added.sort
      assert_empty again
      assert_equal "custom", rules.fetch("appointments_percent_complete_within_0_100")
      assert_includes rules.fetch("appointments_slots_left_not_negative"), "slots_left is never below zero"
      assert_includes rules.fetch("appointments_visits_count_within_max_visits"), "visits_count never passes max_visits"
      assert_equal "Schedule", title
    end
  end

  def test_desk_session_matches_the_scoped_multiline_lookup
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir, sequences: true)
      File.write("#{app}/config/routes.rb", <<~'CODE')
        Rails.application.routes.draw do
          get "/login", to: "desk#new"
          post "/login", to: "desk#create"
        end
      CODE
      File.write("#{app}/app/controllers/desk_controller.rb", <<~'CODE')
        class DeskController < ActionController::Base
          def new
            render plain: form_authenticity_token
          end

          def create
            staff = Appointment.where(status: 'tentative').find_by!(
              # patient_token: params[:unused]
              patient_token: params.fetch(:token)
            )
            session[:staff] = staff.id if staff
            render json: { id: session[:staff] }
          end
        end
      CODE
      script = <<~'CODE'
        require "holdfast/sequences/propose"
        sign_in = Propose.session_sign_in
        include FactoryBot::Syntax::Methods
        fixture = eval(sign_in.fetch(:setup))
        params = eval("{" + sign_in.fetch(:body).join(", ") + "}")
        client = ActionDispatch::Integration::Session.new(Rails.application)
        client.get(sign_in.fetch(:path))
        params[:authenticity_token] = client.response.body
        client.post(sign_in.fetch(:path), params: params)
        raise client.response.status.to_s unless client.response.status == 200
        raise "wrong fixture" unless JSON.parse(client.response.body).fetch("id") == fixture.id
        puts JSON.generate([fixture.status, params[:token], fixture.patient_token])
      CODE
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      status, sent, stored = JSON.parse(out.lines.last)
      assert_equal "tentative", status
      refute_empty sent
      assert_equal stored, sent
    end
  end

  def test_setup_connects_a_factory_whose_only_parent_is_named_by_its_kind
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir, sequences: true)
      script = <<~'CODE'
        require "holdfast/sequences/propose"
        ActiveRecord::Base.connection.create_table(:events) do |t|
          t.string :kind
          t.references :appointment
        end
        class Event < ApplicationRecord
          belongs_to :appointment, optional: true
        end
        FactoryBot.define do
          factory :event do
            kind { "appointment" }
          end
        end
        include FactoryBot::Syntax::Methods
        def world_size(name, range) = range.last
        eval(Propose.setup_lines([], ["events"]).join("\n"))
        puts JSON.generate([Appointment.order(:id).ids, Event.order(:id).pluck(:appointment_id)])
      CODE
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      appointments, parents = JSON.parse(out.lines.last)
      assert_equal 3, appointments.size
      assert_equal appointments, parents
    end
  end

  def test_a_nested_route_uses_the_concrete_parent_after_a_polymorphic_association
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir, sequences: true)
      script = <<~'RUBY'
        require "holdfast/sequences/propose"
        class Patient < ApplicationRecord; end
        class Visit < ApplicationRecord
          belongs_to :subject, polymorphic: true
          belongs_to :patient, foreign_key: :registered_patient_id
        end
        params = {}
        path = Propose.path_params("/patients/:patient_id/visits/:id", params)
        puts JSON.generate([path, params])
      RUBY
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      assert_equal ['/patients/#{visit.registered_patient_id}/visits/#{visit.id}', { "visit" => "visits" }], JSON.parse(out.lines.last)
    end
  end

  def test_a_change_with_no_targets_writes_no_json_lines
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir)
      File.open(File.join(app, "app/models/appointment.rb"), "a") { |file| file.puts "# No behavior changed." }
      out, status = holdfast(app, "run", "--budget", "30")
      assert status.success?, out
      assert_equal [], File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")), out
    end
  end

  def test_observe_keeps_changes_to_both_named_and_anonymous_fakes
    Dir.mktmpdir do |dir|
      app = sqlite_clinic(dir, sequences: true)
      script = <<~RUBY
        require_relative "config/environment"
        require "active_support/testing/time_helpers"
        require "holdfast/sequences/sequences"
        class Gateway; end
        anonymous = Class.new(Gateway)
        fakes = [Gateway.new, anonymous.new]
        definition = Sequences::Definition.new(:payments)
        definition.setup {}
        definition.outside_calls(Gateway)
        definition.action(:charge) do
          fakes.each { |fake| fake.instance_variable_set(:@charged, true) }
          "charged"
        end
        Sequences.observe(definition, out: "observed.jsonl")
      RUBY
      env = { "RAILS_ENV" => "test", "BUNDLE_GEMFILE" => File.join(app, "Gemfile"), "SEQ_OBSERVE_LENGTH" => "1" }
      out, status = Open3.capture2e(env, RbConfig.ruby, "-I#{ROOT}/lib", "-e", script, chdir: app)
      assert status.success?, out
      assert_equal [nil, "Gateway"], JSON.parse(File.read(File.join(app, "observed.jsonl"))).fetch("outside")
    end
  end

  # The clinic as an app that does not load Active Job: no railtie, no jobs.
  def without_active_job(app)
    application = File.join(app, "config", "application.rb")
    File.write(application, File.read(application).sub(%(require "active_job/railtie"\n), ""))
    environment = File.join(app, "config", "environments", "test.rb")
    File.write(environment, File.read(environment).sub(/^  config\.active_job.*\n/, ""))
    FileUtils.rm_rf(File.join(app, "app", "jobs"))
    Open3.capture2e("git", "add", "-A", chdir: app)
    Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "no jobs", chdir: app)
    app
  end

  def holdfast(app, *args) = Open3.capture2e({ "BUNDLE_GEMFILE" => File.join(app, "Gemfile") }, RbConfig.ruby, File.join(ROOT, "bin", "holdfast"), *args, chdir: app)

  def test_the_skill_examples_race_on_sqlite_as_on_postgresql_on_files_of_their_own
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      files = SkillExamplesTest.examples.each_with_index.map { |text, i| File.join(dir, "example#{i + 1}.yml").tap { File.write(_1, text) } }
      out, status = holdfast(app, "check", *files, "--here")
      assert_equal 2, status.exitstatus, out
      rows = File.readlines(File.join(app, ".holdfast", "check", "main", "check.jsonl")).map { JSON.parse(_1) }
      rows.each { assert_equal SkillExamplesTest::EXPECTED.fetch(_1["target"]), _1["kind"], "#{_1["target"]}: #{_1["reason"]}\n#{out}" }
      assert_equal SkillExamplesTest::EXPECTED.size, rows.size
      record = JSON.parse(File.read(File.join(app, ".holdfast", "record.json")))
      assert_match(%r{\Asqlite3:/\S+/clinic/\.holdfast/db/test\z}, record.dig("database", "url"))
      assert_match(%r{DATABASE_URL=sqlite3:\S+/\.holdfast/db/test_c2 TEST_ENV_NUMBER=c2 bundle exec rspec}, out)
      refute File.exist?(File.join(app, "storage", "test.sqlite3")), "the app's own test database is never written"
    end
  end

  def test_a_hunt_on_sqlite_finds_the_sweep_overwriting_a_check_in
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      out, status = holdfast(app, "run", "--budget", "60")
      assert_equal 2, status.exitstatus, out
      rows = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }
      area = rows.find { _1["target"] == "sequences: check_ins" }
      assert area, out
      assert_equal "bug_suspect", area["kind"], out
      refute_includes out, "holdfast failed"
      refute File.exist?(File.join(app, "storage", "test.sqlite3")), "the app's own test database is never written"
    end
  end

  # An app may commit a migration before its schema file has it, and its own
  # CI runs db:migrate after db:schema:load. Setup used to stop there on
  # ActiveRecord::PendingMigrationError.
  def test_setup_runs_a_migration_the_schema_file_lacks_and_leaves_the_schema_file_alone
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      FileUtils.mkdir_p(File.join(app, "db", "migrate"))
      File.write(File.join(app, "db", "migrate", "2_add_note_to_appointments.rb"), <<~RUBY)
        class AddNoteToAppointments < ActiveRecord::Migration[8.1]
          def change = add_column(:appointments, :note, :string)
        end
      RUBY
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "note", chdir: app)
      schema = File.read(File.join(app, "db", "schema.rb"))
      out, status = holdfast(app, "check", "--here", "--suspect", '{says: "a note is kept", given: {appointment: {note: "late"}}, do: "x = appointment", expect: "x.note == \"late\""}')
      assert_equal 0, status.exitstatus, out
      assert_includes out, "refuted=1", out
      assert_equal schema, File.read(File.join(app, "db", "schema.rb"))
    end
  end

  # RSpec's stub sits in front of a hook on the module, so a race could not
  # hold at a module method the suspicion stubs until the stub itself held.
  def test_a_race_holds_at_a_module_method_the_suspicion_stubs
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      suspicion = <<~YAML
        - says: the sweep holds at the gateway while a check-in waits
          given: {stub: {ruby: "allow(PaymentGateway).to receive(:client).and_return(FakePaymentGateway.new); :stubbed"}, appointment: {status: booked, starts_at: -20m}}
          race: [NoShowSweepJob.perform_now, "CheckIn.new(appointment).call"]
          pause: PaymentGateway.client
          expect: appointment.status == "no_show"
      YAML
      File.write(File.join(dir, "stub.yml"), suspicion)
      out, = holdfast(app, "check", File.join(dir, "stub.yml"), "--here")
      row = JSON.parse(File.readlines(File.join(app, ".holdfast", "check", "main", "check.jsonl")).first)
      refute_equal "could_not_run", row["kind"], out
      assert_includes row["evidence"].join("\n"), "held at PaymentGateway.client", out
    end
  end

  # An app below the repository root runs its tests there, while the
  # change names its files from the root, so no row counted what a test
  # reached and every row was unchecked.
  def test_an_app_in_a_folder_of_its_repository_counts_what_its_tests_reach
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      FileUtils.rm_rf(File.join(app, ".git"))
      model = File.join(app, "app", "models", "appointment.rb")
      File.write(model, File.read(model).sub(/^end/, "\n  def label = status.upcase\nend"))
      spec = File.join(app, "spec", "models", "appointment_spec.rb")
      File.write(spec, File.read(spec).sub(/^end/, %(  it("labels its status") { expect(build(:appointment, status: "booked").label).to be_a(String) }\nend)))
      tidy = File.join(app, "script", "tidy.rb")
      FileUtils.mkdir_p(File.dirname(tidy))
      File.write(tidy, "module Tidy\n  def self.run = 1\nend\n")
      git = ->(*args) { Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", *args, chdir: dir) }
      git.("init", "-q", "-b", "main")
      git.("add", "-A")
      git.("commit", "-qm", "clinic")
      File.write(model, File.read(model).sub("status.upcase", "status.capitalize"))
      File.write(tidy, File.read(tidy).sub("= 1", "= 2"))

      out, = holdfast(app, "run", "--budget", "30")
      rows = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }
      label = rows.find { _1["target"] == "Appointment#label" }
      assert label, out
      assert_equal "unintended_change", label["kind"], out
      refute(rows.any? { _1["target"] == "Tidy.run" }, out)
      assert_includes out, "outside app/ and lib/, not checked: Tidy.run"
    end
  end

  # `do` saw no calls list, so `calls(X, :verb)` there raised on nil and
  # the suspicion could not run.
  def test_a_do_reads_the_calls_of_its_own_action
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      File.write(File.join(dir, "calls.yml"), <<~YAML)
        - says: the sweep charges a missed booking once, counted inside do
          given: {appointment: {status: booked, starts_at: -20m}}
          do: "NoShowSweepJob.perform_now; @charged = calls(PaymentGateway, :charge).size"
          expect: "@charged == 1"
      YAML
      out, = holdfast(app, "check", File.join(dir, "calls.yml"), "--here")
      row = JSON.parse(File.readlines(File.join(app, ".holdfast", "check", "main", "check.jsonl")).first)
      assert_equal "refuted", row["kind"], "#{row["reason"]}\n#{out}"
      assert_includes row["reason"], "observed 1", out
    end
  end

  # Drafting reads every controller of the app, so one form it could not
  # read failed the whole hunt.
  def test_drafting_reads_a_controller_that_permits_nothing_and_finds_by_a_local_key_or_a_splat
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      File.write(File.join(app, "app", "controllers", "reschedules_controller.rb"), <<~RUBY)
        class ReschedulesController < ActionController::API
          def create
            Appointment.find(params[:id]).update!(params.require(:appointment).permit)
            column = :patient_token
            Appointment.find_by(column => params[:token])&.touch
            search = { status: "booked" }
            Appointment.find_by(**search)&.touch
            params.expect(**search)
            Rails.logger.info(params[:note])
            head :ok
          end
        end
      RUBY
      routes = File.join(app, "config", "routes.rb")
      File.write(routes, File.read(routes).sub(/^end/, %(  post "/appointments/:id/reschedule", to: "reschedules#create"\nend)))
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "reschedule", chdir: app)
      out, = holdfast(app, "run", "--budget", "30")
      refute_includes out, "holdfast failed", out
      assert File.file?(File.join(app, ".holdfast", "sequences", "reschedules.rb")), out
    end
  end

  # A service that calls Net::HTTP itself has no `.client` a spec replaces:
  # its real call is the environment, never a bug_suspect row.
  def test_a_real_network_call_in_the_hunt_is_the_environment_and_the_draft_names_the_service
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      File.write(File.join(app, "app", "services", "arrival_notice.rb"), <<~RUBY)
        require "net/http"

        module ArrivalNotice
          def self.send_for(appointment)
            client = Net::HTTP.new("notices.invalid", 80, "proxy.invalid", 8080)
            client.post("/arrivals", appointment.id.to_s)
          end
        end
      RUBY
      check_in = File.join(app, "app", "services", "check_in.rb")
      File.write(check_in, File.read(check_in).sub("    @appointment\n  end", "    ArrivalNotice.send_for(@appointment)\n    @appointment\n  end"))
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "notice", chdir: app)
      out, = holdfast(app, "run", "--budget", "30")
      rows = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }
      network = rows.select { _1["reason"].to_s.include?("real network call to notices.invalid:80") }
      refute_empty network, out
      network.each { assert_equal "unchecked", _1["kind"], out }
      refute(rows.any? { _1["kind"] == "bug_suspect" && _1["reason"].include?("notices.invalid") }, out)
      drafted = Dir[File.join(app, ".holdfast", "sequences", "*.rb")].map { File.read(_1) }.join
      assert_includes drafted, "TODO: ArrivalNotice calls a real host"
    end
  end

  # `<=` turned into `<` differs only where both sides are equal. A test that
  # ran the line with a day between them agreed on both sides, and the row
  # said clean; it stays unchecked until an input makes the sides equal, and
  # such an input shows the change.
  def test_a_changed_comparison_operator_is_checked_only_by_an_input_with_equal_sides
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      model = File.join(app, "app", "models", "appointment.rb")
      File.write(model, File.read(model).sub(/^end/, "\n  def started_by?(now)\n    starts_at <= now\n  end\nend"))
      spec = File.join(app, "spec", "models", "appointment_spec.rb")
      File.write(spec, File.read(spec).sub(/^end/, %(  it("has started a day after") { expect(build(:appointment, starts_at: 1.day.ago).started_by?(Time.current)).to be(true) }\nend)))
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "started", chdir: app)
      File.write(model, File.read(model).sub("starts_at <= now", "starts_at < now"))

      out, = holdfast(app, "run", "--budget", "30")
      rows = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }
      row = rows.find { _1["target"] == "Appointment#started_by?" }
      assert row, out
      assert_equal "unchecked", row["kind"], out
      assert_includes row["evidence"].join("\n"), "not drawn: `starts_at == now`", out
      assert_includes row["next"], "an input where `starts_at == now`", out

      evidence = File.join(app, ".holdfast", "evidence", "appointment-started_by")
      FileUtils.mkdir_p(evidence)
      File.write(File.join(evidence, "edge_spec.rb"), <<~RUBY)
        require "rails_helper"

        RSpec.describe Appointment do
          it("has started at its own start") { t = Time.current.change(usec: 0); expect(build(:appointment, starts_at: t).started_by?(t)).to be(true) }
        end
      RUBY
      out, = holdfast(app, "run", "--budget", "30")
      rows = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }
      assert_equal "unintended_change", rows.find { _1["target"] == "Appointment#started_by?" }&.fetch("kind"), out
    end
  end

  # Drafting read ActiveJob::Base whether the app loaded it or not, so the
  # hunt of an app with no Active Job drafted nothing.
  def test_the_hunt_drafts_the_routes_of_an_app_that_does_not_load_active_job
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = without_active_job(sqlite_clinic(dir))
      out, = holdfast(app, "run", "--budget", "30")
      refute_includes out, "NameError", out
      refute_includes out, "drafting the areas", out
      refute_empty Dir[File.join(app, ".holdfast", "sequences", "*.rb")].reject { File.basename(_1) == "invariants.rb" }, out
    end
  end

  # Areas grew only from routes and endpoints, so an app whose writes are
  # all in jobs drafted no area, and the hunt said nothing touched the change.
  def test_a_job_that_no_route_shares_a_table_with_gets_an_area_of_its_own
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      File.write(File.join(app, "config", "routes.rb"), "Rails.application.routes.draw do\nend\n")
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "no routes", chdir: app)
      out, = holdfast(app, "run", "--budget", "30")
      areas = Dir[File.join(app, ".holdfast", "sequences", "*.rb")].reject { File.basename(_1) == "invariants.rb" }
      assert_equal ["appointments.rb"], areas.map { File.basename(_1) }, out
      assert_includes File.read(areas.first), "NoShowSweepJob.perform_now", out
    end
  end

  # With nothing changed and nothing drafted, the row said no area touched
  # the changed files and that there was nothing to hunt.
  def test_a_hunt_that_drafted_no_area_says_so_and_names_the_file_to_write
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      File.write(File.join(app, "config", "routes.rb"), "Rails.application.routes.draw do\nend\n")
      without_active_job(app)
      out, = holdfast(app, "run", "--budget", "30")
      row = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }.find { _1["target"] == "(sequences)" }
      assert row, out
      assert_equal "unchecked", row["kind"], out
      assert_includes row["reason"], "found no write area", out
      assert_includes row["next"], ".holdfast/sequences/", out
      assert_includes row["next"], %(Sequences.define("desk")), out
    end
  end

  # A base that does not set up is not a base without the feature: the rows
  # read "on head only" as if the change brought each result in, and each
  # repeated the setup error.
  def test_a_base_that_does_not_set_up_is_said_once_and_rows_do_not_read_as_a_change
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      application = File.join(app, "config", "application.rb")
      healthy = File.read(application)
      File.write(application, healthy.sub(%(require "rails"\n), %(require "rails"\nrequire "no_such_library_for_holdfast"\n)))
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "broken", chdir: app)
      File.write(application, healthy)
      out, = holdfast(app, "check", "--suspect", '{says: "a booked appointment stays booked", given: {appointment: {status: booked}}, do: "x = appointment", expect: "x.status == \"booked\""}')
      assert_equal 1, out.scan("no_such_library_for_holdfast").size, out
      assert_match(/^base \h{7} did not set up: /, out)
      row = JSON.parse(File.readlines(File.join(app, ".holdfast", "check", "main", "check.jsonl")).last)
      assert_equal "refuted", row["kind"], out
      assert row["reason"].start_with?("on head only, since base did not set up: "), out
      refute_includes row["reason"], "cannot run it", out
    end
  end

  # A hunt whose probe database did not set up said only that, and the cause
  # was in no row. An error whose class does not say "error" is the cause
  # too: rake prints it right after `aborted!`.
  def test_a_hunt_whose_probe_database_does_not_set_up_names_the_error
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      holdfast(app, "check", "--here", "--suspect", '{says: "a note is kept", given: {appointment: {status: booked}}, do: "x = appointment", expect: "x.status == \"booked\""}')
      application = File.join(app, "config", "application.rb")
      broken = %(module Probe; class Unreachable < StandardError; end; end\nraise Probe::Unreachable, "db.internal is unreachable"\n)
      File.write(application, File.read(application).sub(%(require "rails"\n), %(require "rails"\n#{broken})))
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "broken", chdir: app)
      out, = holdfast(app, "run", "--budget", "30")
      row = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }.find { _1["target"] == "(sequences)" }
      assert row, out
      assert_includes row["reason"], "the probe database did not set up: ", out
      assert_includes row["reason"], "Probe::Unreachable: db.internal is unreachable", out
    end
  end

  # A suspicion that names `jobs` in an app with no Active Job failed on a
  # NameError inside holdfast's support code, and the row read as a broken
  # suspicion with no word of what was missing.
  def test_a_suspicion_that_names_jobs_in_an_app_without_active_job_says_what_is_missing
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = without_active_job(sqlite_clinic(dir))
      out, = holdfast(app, "check", "--here", "--suspect", '{says: "nothing is enqueued", given: {}, do: "x = 1", expect: "jobs.empty?"}')
      row = JSON.parse(File.readlines(File.join(app, ".holdfast", "check", "main", "check.jsonl")).last)
      assert_equal "could_not_run", row["kind"], out
      assert_includes row["reason"], "this app does not load Active Job", out
      refute_includes row["reason"], "inside holdfast", out
      assert_includes row["next"], "leave `jobs`", out
    end
  end

  # The same comparison with its sides swapped needs no input of its own,
  # and a clean row names the drafted pin that never ran because it still
  # has holes, so the reader does not take the draft for evidence.
  def test_a_clean_row_names_the_drafted_pin_that_never_ran
    Dir.mktmpdir("holdfast-sqlite") do |dir|
      app = sqlite_clinic(dir)
      model = File.join(app, "app", "models", "appointment.rb")
      File.write(model, File.read(model).sub(/^end/, "\n  def started_by?(now)\n    starts_at <= now\n  end\nend"))
      spec = File.join(app, "spec", "models", "appointment_spec.rb")
      File.write(spec, File.read(spec).sub(/^end/, %(  it("has started a day after") { expect(build(:appointment, starts_at: 1.day.ago).started_by?(Time.current)).to be(true) }\nend)))
      Open3.capture2e("git", "add", "-A", chdir: app)
      Open3.capture2e("git", "-c", "user.name=t", "-c", "user.email=t@example.test", "commit", "-qm", "started", chdir: app)
      File.write(model, File.read(model).sub("starts_at <= now", "now >= starts_at"))

      out, = holdfast(app, "run", "--budget", "30")
      row = File.readlines(File.join(app, ".holdfast", "verdicts.jsonl")).map { JSON.parse(_1) }.find { _1["target"] == "Appointment#started_by?" }
      assert row, out
      assert_equal "clean", row["kind"], out
      assert_includes row["evidence"].join("\n"), "drafted pin not filled, so it never ran: .holdfast/drafts/appointment-started_by.inputs.json", out
      assert_includes row["next"], "fill now", out
    end
  end
end
