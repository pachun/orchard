#!/usr/bin/env ruby
require "etc"
require "json"
require "open3"
require "shellwords"
require "timeout"

SECONDS_A_COMMAND_MAY_TAKE = 30
SECONDS_SSH_MAY_TAKE_TO_CONNECT = 5
EXTRA_SECONDS_SSH_MAY_TAKE_TO_EXIT = 10
PULL_INTO_THIS_MACHINE = "pull-into-this-machine"
HOSTNAME = /\A[a-zA-Z0-9.-]+\z/

class CommandFailed < StandardError; end

def output_of(*command, seconds_allowed: SECONDS_A_COMMAND_MAY_TAKE, input: "")
  Open3.popen2(*command, err: File::NULL) do |stdin, stdout, running_command|
    Timeout.timeout(seconds_allowed) do
      stdin.write(input)
      stdin.close
      output = stdout.read
      raise CommandFailed unless running_command.value.success?
      output.strip
    end
  rescue Timeout::Error
    Process.kill("KILL", running_command.pid)
    raise CommandFailed
  end
rescue SystemCallError
  raise CommandFailed
end

def git(directory, *arguments)
  output_of("git", "-C", directory.to_s, *arguments)
end

def orchard_checkout
  File.join(Dir.home, "code/orchard")
end

def machine_list
  File.join(Dir.home, ".config/orchard-private/orchard-machines.json")
end

def fast_forward(directory, branch, commit)
  git(directory, "pull", "--ff-only", "origin", branch)
  git(directory, "merge-base", "--is-ancestor", commit, "HEAD")
  "updated"
rescue CommandFailed
  "blocked: fast-forward pull did not complete"
end

def sync_checkout(directory, branch, commit, origin)
  if git(directory, "remote", "get-url", "origin") != origin
    "blocked: different origin"
  elsif git(directory, "branch", "--show-current") != branch
    "blocked: different branch"
  elsif git(directory, "rev-parse", "HEAD") == commit
    "current"
  elsif !git(directory, "status", "--porcelain").empty?
    "blocked: local changes"
  else
    fast_forward(directory, branch, commit)
  end
end

def run_this_script_wherever_ruby_is(arguments)
  "if command -v ruby >/dev/null; " \
    "then ruby - #{arguments}; " \
    "else mise exec -- ruby - #{arguments}; fi"
end

def pull_over_ssh(host, branch, commit, origin)
  this_script = File.read(__FILE__)
  pull_arguments = [PULL_INTO_THIS_MACHINE, branch, commit, origin].shelljoin
  output_of(
    "ssh",
    "-o", "BatchMode=yes",
    "-o", "ConnectTimeout=#{SECONDS_SSH_MAY_TAKE_TO_CONNECT}",
    "#{Etc.getpwuid.name}@#{host}",
    run_this_script_wherever_ruby_is(pull_arguments),
    input: this_script,
    seconds_allowed: SECONDS_A_COMMAND_MAY_TAKE + EXTRA_SECONDS_SSH_MAY_TAKE_TO_EXIT
  )
rescue CommandFailed
  "blocked: remote pull failed"
end

def without_trailing_dot(dns_name)
  dns_name.delete_suffix(".")
end

def sync_host(host, tailscale_status, branch, commit, origin)
  this_machine = without_trailing_dot(tailscale_status.dig("Self", "DNSName"))
  is_online_by_host = tailscale_status.fetch("Peer", {}).values.to_h do |peer|
    [without_trailing_dot(peer.fetch("DNSName")), peer.fetch("Online", false)]
  end
  if host == this_machine
    sync_checkout(orchard_checkout, branch, commit, origin)
  elsif !is_online_by_host[host]
    "offline"
  else
    pull_over_ssh(host, branch, commit, origin)
  end
end

def configured_hosts
  hosts = JSON.parse(File.read(machine_list)).fetch("hosts")
  is_a_list_of_hostnames =
    hosts.is_a?(Array) && hosts.all? { |host| host.is_a?(String) && host.match?(HOSTNAME) }
  abort "Invalid Orchard machine configuration" unless is_a_list_of_hostnames
  hosts
end

def sync_every_configured_machine
  hosts = configured_hosts
  directory = File.expand_path("..", __dir__)
  branch = git(directory, "branch", "--show-current")
  commit = git(directory, "rev-parse", "HEAD")
  origin = git(directory, "remote", "get-url", "origin")
  published_commit = git(directory, "ls-remote", "origin", "refs/heads/#{branch}").split.first
  abort "Push the current branch successfully before synchronizing." unless published_commit == commit
  tailscale_status = JSON.parse(output_of("tailscale", "status", "--json"))
  results = hosts.map { |host| [host, sync_host(host, tailscale_status, branch, commit, origin)] }
  results.each { |host, result| puts "#{host}: #{result}" }
  results.none? { |_host, result| result.start_with?("blocked:") }
end

def main(arguments)
  if arguments.first == PULL_INTO_THIS_MACHINE
    branch, commit, origin = arguments.drop(1)
    puts sync_checkout(orchard_checkout, branch, commit, origin)
    true
  elsif File.file?(machine_list)
    sync_every_configured_machine
  else
    puts "No private Orchard machines configured; no remote checkouts changed."
    true
  end
end

exit main(ARGV) if __FILE__ == $PROGRAM_NAME
