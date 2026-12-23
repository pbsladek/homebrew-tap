# frozen_string_literal: true

require "json"

class AiMrCommentRelease
  REPO = "pbsladek/ai-mr-comment"
  FILE = "Formula/ai-mr-comment.rb"
  TAG = /\Av\d+\.\d+\.\d+\z/

  attr_reader :version, :sha256, :commit

  def initialize(version, sha256, commit)
    raise ArgumentError, "Invalid stable release tag" unless TAG.match?(version)
    raise ArgumentError, "Invalid source checksum" unless /\A[a-f0-9]{64}\z/.match?(sha256)
    raise ArgumentError, "Invalid release commit" unless /\A[a-f0-9]{40}\z/.match?(commit)

    @version = version
    @sha256 = sha256
    @commit = commit
  end

  def self.from_env
    new(ENV.fetch("VERSION"), ENV.fetch("SRC_SHA256"), ENV.fetch("COMMIT_FULL"))
  end

  def url
    "https://github.com/#{REPO}/archive/refs/tags/#{version}.tar.gz"
  end

  def branch
    "automation/bump-ai-mr-comment-#{version}"
  end

  def self.current_version(formula)
    tag = formula[%r{^  url "https://github\.com/pbsladek/ai-mr-comment/archive/refs/tags/v(\d+\.\d+\.\d+)\.tar\.gz"$}, 1]
    raise "Cannot determine installed formula version" unless tag

    Gem::Version.new(tag)
  end

  def render(formula)
    raise "Expected a newer release" unless Gem::Version.new(version.delete_prefix("v")) > self.class.current_version(formula)

    updated = formula.dup
    {
      /^  url ".+"$/ => %(  url "#{url}"),
      /^  sha256 "[0-9a-f]{64}"$/ => %(  sha256 "#{sha256}"),
      /-X main\.Commit=\w+/ => "-X main.Commit=#{commit[0, 7]}",
      /-X main\.CommitFull=\w+/ => "-X main.CommitFull=#{commit}",
      /system "go", "build", \*std_go_args\(ldflags: ldflags\.join\(" "\)\), "(?:\.|\.\/cmd\/ai-mr-comment)"/ =>
        'system "go", "build", *std_go_args(ldflags: ldflags.join(" ")), "./cmd/ai-mr-comment"'
    }.each do |pattern, replacement|
      raise "Unexpected formula format: #{pattern}" unless updated.sub!(pattern) { replacement }
    end
    updated
  end
end
