require "fileutils"
require "minitest/autorun"
require "open3"
require "tmpdir"
require_relative "../sync_orchard"

class SyncOrchardTest < Minitest::Test
  def setup
    @directory = Dir.mktmpdir("sync-orchard-test-")
    @bin = File.join(@directory, "bin")
    @ssh_calls = File.join(@directory, "ssh-calls")
    @remote_home = File.join(@directory, "remote home")
    FileUtils.mkdir_p([@bin, File.join(@remote_home, "code")])
    @environment_before = ENV.to_h
    ENV["PATH"] = "#{@bin}:#{ENV.fetch('PATH')}"
    ENV["SYNC_TEST_SSH_CALLS"] = @ssh_calls
    ENV["SYNC_TEST_REMOTE_HOME"] = @remote_home
    executable("ssh", <<~'RUBY')
      File.open(ENV.fetch("SYNC_TEST_SSH_CALLS"), "a") { |file| file.puts(ARGV.join(" ")) }
      exit 255 if ENV["SYNC_TEST_SSH_FAIL"]
      exec({"HOME" => ENV.fetch("SYNC_TEST_REMOTE_HOME")}, "sh", "-c", ARGV.last)
    RUBY
    publish_a_change
  end

  def teardown
    ENV.replace(@environment_before)
    FileUtils.remove_entry(@directory)
  end

  def test_an_offline_machine_is_reported_without_attempting_ssh
    result = sync_host("laptop.example", tailscale_status(is_laptop_online: false), "main", @commit, @origin)

    assert_equal "offline", result
    refute File.exist?(@ssh_calls)
  end

  def test_an_online_machine_that_ssh_cannot_reach_is_reported_as_blocked
    ENV["SYNC_TEST_SSH_FAIL"] = "1"

    result = sync_host("laptop.example", tailscale_status(is_laptop_online: true), "main", @commit, @origin)

    assert_equal "blocked: remote pull failed", result
  end

  def test_an_online_machine_receives_the_pushed_change_over_ssh
    FileUtils.mv(@peer, File.join(@remote_home, "code/orchard"))
    remote_checkout = File.join(@remote_home, "code/orchard")

    result = sync_host("laptop.example", tailscale_status(is_laptop_online: true), "main", @commit, @origin)

    assert_equal "updated", result
    assert_equal @commit, run_git(remote_checkout, "rev-parse", "HEAD")
  end

  def test_local_commits_are_not_rebased_or_reset
    File.write(File.join(@peer, "local-work"), "keep me\n")
    run_git(@peer, "add", "local-work")
    run_git(@peer, "commit", "-m", "Local work")
    commit_before = run_git(@peer, "rev-parse", "HEAD")

    result = sync_checkout(@peer, "main", @commit, @origin)

    assert_equal "blocked: fast-forward pull did not complete", result
    assert_equal commit_before, run_git(@peer, "rev-parse", "HEAD")
  end

  def test_an_online_clean_checkout_receives_the_pushed_change
    result = sync_checkout(@peer, "main", @commit, @origin)

    assert_equal "updated", result
    assert_equal "new\n", File.read(File.join(@peer, "setting"))
    assert_equal @commit, run_git(@peer, "rev-parse", "HEAD")
  end

  def test_preserves_local_work_and_reports_a_blocked_pull
    File.write(File.join(@peer, "setting"), "my work\n")
    commit_before = run_git(@peer, "rev-parse", "HEAD")

    result = sync_checkout(@peer, "main", @commit, @origin)

    assert_equal "blocked: local changes", result
    assert_equal "my work\n", File.read(File.join(@peer, "setting"))
    assert_equal commit_before, run_git(@peer, "rev-parse", "HEAD")
  end

  def test_does_not_switch_a_peer_off_its_working_branch
    run_git(@peer, "switch", "-c", "work")

    result = sync_checkout(@peer, "main", @commit, @origin)

    assert_equal "blocked: different branch", result
    assert_equal "work", run_git(@peer, "branch", "--show-current")
  end

  def test_an_up_to_date_checkout_can_keep_uncommitted_work
    sync_checkout(@peer, "main", @commit, @origin)
    File.write(File.join(@peer, "local-notes"), "keep me\n")

    result = sync_checkout(@peer, "main", @commit, @origin)

    assert_equal "current", result
    assert File.exist?(File.join(@peer, "local-notes"))
  end

  private

  def publish_a_change
    @origin = File.join(@directory, "origin.git")
    author = File.join(@directory, "author")
    @peer = File.join(@directory, "peer")
    FileUtils.mkdir_p(@origin)
    run_git(@origin, "init", "--bare", "--initial-branch=main")
    clone_with_an_identity(author)
    File.write(File.join(author, "setting"), "old\n")
    run_git(author, "add", "setting")
    run_git(author, "commit", "-m", "Initial")
    run_git(author, "push", "origin", "main")
    clone_with_an_identity(@peer)
    File.write(File.join(author, "setting"), "new\n")
    run_git(author, "commit", "-am", "Update")
    run_git(author, "push", "origin", "main")
    @commit = run_git(author, "rev-parse", "HEAD")
  end

  def clone_with_an_identity(checkout)
    run_git(@directory, "clone", @origin, checkout)
    run_git(checkout, "config", "user.name", "Example")
    run_git(checkout, "config", "user.email", "example@example.invalid")
  end

  def run_git(directory, *arguments)
    output, status = Open3.capture2e("git", "-C", directory, *arguments)
    raise output unless status.success?
    output.strip
  end

  def tailscale_status(is_laptop_online:)
    {
      "Self" => {"DNSName" => "runner.example."},
      "Peer" => {"peer" => {"DNSName" => "laptop.example.", "Online" => is_laptop_online}}
    }
  end

  def executable(name, body)
    path = File.join(@bin, name)
    File.write(path, "#!/usr/bin/env ruby\n#{body}")
    File.chmod(0755, path)
  end
end
