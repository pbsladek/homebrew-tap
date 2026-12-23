#!/usr/bin/env ruby
# frozen_string_literal: true

require "digest"
require "tmpdir"
require_relative "lib/script_helpers"
require_relative "lib/ai_mr_comment_release"

module UpstreamRelease
  module_function

  REPO = AiMrCommentRelease::REPO
  WORKFLOW = ".github/workflows/release.yml"
  MANIFEST = "release-manifest.json"

  def api(path)
    JSON.parse(ScriptHelpers.capture_cmd!("curl", "-fsSL", "--retry", "2", "https://api.github.com/repos/#{REPO}/#{path}"))
  end

  def download(url, file)
    ScriptHelpers.run_cmd!("curl", "-fsSL", "--retry", "2", "--proto", "=https", "-o", file, url)
  end

  def verified_manifest(tag, dir)
    base = "https://github.com/#{REPO}/releases/download/#{tag}/#{MANIFEST}"
    file = File.join(dir, MANIFEST)
    download(base, file)
    download("#{base}.bundle", "#{file}.bundle")
    ScriptHelpers.run_cmd!("cosign", "verify-blob", "--bundle", "#{file}.bundle",
                           "--certificate-identity", "https://github.com/#{REPO}/#{WORKFLOW}@refs/heads/main",
                           "--certificate-oidc-issuer", "https://token.actions.githubusercontent.com", file)
    JSON.parse(File.read(file))
  end

  def latest(formula)
    info = api("releases/latest")
    tag = info.fetch("tag_name")
    return if info["draft"] || info["prerelease"] || !AiMrCommentRelease::TAG.match?(tag)
    return if Gem::Version.new(tag.delete_prefix("v")) <= AiMrCommentRelease.current_version(formula)

    files = info.fetch("assets").map { |asset| asset.fetch("name") }
    return unless files.include?(MANIFEST) && files.include?("#{MANIFEST}.bundle")

    Dir.mktmpdir do |dir|
      manifest = verified_manifest(tag, dir)
      raise "Wrong repository or tag" unless manifest["repository"] == REPO && manifest["tag"] == tag

      run_id = manifest.fetch("release_run_id")
      raise "Invalid release run ID" unless /\A[1-9]\d*\z/.match?(run_id)

      run = api("actions/runs/#{run_id}")
      raise "Unexpected release workflow" unless run["path"] == WORKFLOW && run["head_branch"] == "main"
      return unless run["conclusion"] == "success"

      source = manifest.fetch("source")
      release = AiMrCommentRelease.new(tag, source.fetch("sha256"), manifest.fetch("commit_sha"))
      raise "Source URL mismatch" unless source["url"] == release.url
      raise "Tag commit mismatch" unless api("commits/#{tag}").fetch("sha") == release.commit

      archive = File.join(dir, "source.tar.gz")
      download(release.url, archive)
      raise "Source checksum mismatch" unless Digest::SHA256.file(archive).hexdigest == release.sha256

      release
    end
  end
end

if __FILE__ == $PROGRAM_NAME
  release = UpstreamRelease.latest(File.read(AiMrCommentRelease::FILE))
  unless release
    puts "No newer finalized release."
    exit 0
  end

  File.open(ENV.fetch("GITHUB_OUTPUT"), "a") do |output|
    output.puts "version=#{release.version}", "src_sha256=#{release.sha256}", "commit_full=#{release.commit}"
    output.puts "branch=#{release.branch}"
  end
end
