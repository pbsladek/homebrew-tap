#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "lib/script_helpers"
require_relative "lib/ai_mr_comment_release"

release = AiMrCommentRelease.from_env
base = ENV.fetch("BASE_BRANCH")
raise "Invalid base branch" unless /\A[a-zA-Z0-9._\/-]+\z/.match?(base)

file = AiMrCommentRelease::FILE
title = "chore(formula): bump ai-mr-comment to #{release.version}"
run_url = "https://github.com/#{ENV.fetch('GITHUB_REPOSITORY')}/actions/runs/#{ENV.fetch('GITHUB_RUN_ID')}"
metadata = <<~BODY
  Release-Tag: #{release.version}
  Source-URL: #{release.url}
  Source-SHA256: #{release.sha256}
  Commit: #{release.commit[0, 7]}
  Commit-Full: #{release.commit}
  Workflow-Run: #{run_url}
BODY

ScriptHelpers.run_cmd!("git", "fetch", "origin", base)
ScriptHelpers.run_cmd!("git", "checkout", "-b", release.branch, "origin/#{base}")
File.write(file, release.render(File.read(file)))
ScriptHelpers.run_cmd!("git", "add", file)
remote = "origin/#{release.branch}"
if system("git", "show-ref", "--verify", "--quiet", "refs/remotes/#{remote}")
  ScriptHelpers.run_cmd!("git", "diff", "--exit-code", "--cached", remote, "--", file)
else
  ScriptHelpers.run_cmd!("git", "-c", "user.name=github-actions[bot]",
                         "-c", "user.email=41898282+github-actions[bot]@users.noreply.github.com",
                         "commit", "-m", title, "-m", metadata)
  ScriptHelpers.run_cmd!("git", "push", "origin", release.branch)
end

puts ScriptHelpers.run_cmd!("gh", "pr", "create", "--head", release.branch, "--base", base,
                            "--title", title, "--body", metadata, "--assignee", "pbsladek")
