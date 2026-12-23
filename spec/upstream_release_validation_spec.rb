# frozen_string_literal: true

require "spec_helper"
require_relative "../.github/scripts/upstream-release-validation"

RSpec.describe UpstreamRelease do
  let(:formula) { File.read(AiMrCommentRelease::FILE) }
  let(:tag) { "v99.0.1" }
  let(:sha) { "a" * 40 }
  let(:archive) { "source bytes" }
  let(:checksum) { Digest::SHA256.hexdigest(archive) }
  let(:url) { "https://github.com/pbsladek/ai-mr-comment/archive/refs/tags/#{tag}.tar.gz" }
  let(:info) do
    { "tag_name" => tag, "assets" => %w[release-manifest.json release-manifest.json.bundle].map { |name| { "name" => name } } }
  end
  let(:manifest) do
    {
      "tag" => tag, "repository" => "pbsladek/ai-mr-comment", "commit_sha" => sha, "release_run_id" => "123",
      "source" => { "sha256" => checksum, "url" => url }
    }
  end
  let(:run) { { "path" => ".github/workflows/release.yml", "head_branch" => "main", "conclusion" => "success" } }

  before do
    allow(described_class).to receive(:api).with("releases/latest").and_return(info)
    allow(described_class).to receive(:api).with("actions/runs/123").and_return(run)
    allow(described_class).to receive(:api).with("commits/#{tag}").and_return({ "sha" => sha })
    allow(described_class).to receive(:download) do |source, file|
      case source
      when url then File.binwrite(file, archive)
      when /manifest\.json\z/ then File.write(file, JSON.generate(manifest))
      when /manifest\.json\.bundle\z/ then File.write(file, "signature")
      else raise "Unexpected download #{source}"
      end
    end
    allow(ScriptHelpers).to receive(:run_cmd!).with(
      "cosign", "verify-blob", "--bundle", end_with("release-manifest.json.bundle"),
      "--certificate-identity", "https://github.com/pbsladek/ai-mr-comment/.github/workflows/release.yml@refs/heads/main",
      "--certificate-oidc-issuer", "https://token.actions.githubusercontent.com", end_with("release-manifest.json")
    )
  end

  it "renders the verified release for the actual CLI package" do
    release = described_class.latest(formula)
    expect(ScriptHelpers).to have_received(:run_cmd!).once
    updated = release.render(formula)
    expect(updated).to include(%(url "#{url}"), %(sha256 "#{checksum}"), "-X main.Commit=aaaaaaa",
                               "-X main.CommitFull=#{sha}", '"./cmd/ai-mr-comment"')
    expect(described_class.latest(updated)).to be_nil
  end

  it "does not process older, draft or prerelease versions" do
    [{ "tag_name" => "v0.0.1" }, { "draft" => true }, { "prerelease" => true }, { "tag_name" => "v99.0.2-rc.1" }].each do |change|
      allow(described_class).to receive(:api).with("releases/latest").and_return(info.merge(change))
      expect(described_class.latest(formula)).to be_nil
    end
    expect(described_class).not_to have_received(:download)
  end

  it "waits for the signed manifest" do
    info["assets"].pop
    expect(described_class.latest(formula)).to be_nil
    expect(described_class).not_to have_received(:download)
  end

  it "ignores a failed or unfinished run even after assets were uploaded" do
    [nil, "failure", "cancelled"].each do |conclusion|
      run["conclusion"] = conclusion
      expect(described_class.latest(formula)).to be_nil
    end
    expect(described_class).not_to have_received(:download).with(url, anything)
  end

  it "rejects an invalid signature before fetching source" do
    allow(ScriptHelpers).to receive(:run_cmd!).and_raise(SystemExit.new(1))
    expect { described_class.latest(formula) }.to raise_error(SystemExit)
    expect(described_class).not_to have_received(:download).with(url, anything)
  end

  it "rejects a run from another workflow" do
    run["path"] = ".github/workflows/test.yml"
    expect { described_class.latest(formula) }.to raise_error(/Unexpected release workflow/)
  end

  it "rejects a replayed manifest" do
    manifest["tag"] = "v1.2.3"
    expect { described_class.latest(formula) }.to raise_error(/Wrong repository or tag/)
  end

  it "rejects a moved tag" do
    manifest["commit_sha"] = "b" * 40
    expect { described_class.latest(formula) }.to raise_error(/Tag commit mismatch/)
  end

  it "rejects other source locations before downloading" do
    manifest["source"]["url"] = "https://example.invalid/file"
    expect { described_class.latest(formula) }.to raise_error(/Source URL mismatch/)
  end

  it "rejects a bad checksum" do
    manifest["source"]["sha256"] = "b" * 64
    expect { described_class.latest(formula) }.to raise_error(/Source checksum mismatch/)
  end
end

RSpec.describe "Upstream release workflow" do
  it "uses only repository credentials and reserves writes for the validated PR" do
    require "yaml"

    workflow = File.read(".github/workflows/upstream-release-validation.yml")
    expect(workflow).not_to include("secrets.", "repository_dispatch")
    config = YAML.safe_load(workflow)
    expect(config.fetch("permissions")).to eq("contents" => "read")
    jobs = config.fetch("jobs")
    writers = jobs.select { |_, job| job.fetch("permissions", {}).value?("write") }
    expect(writers.keys).to eq(["open-formula-pr"])
    expect(writers.fetch("open-formula-pr").fetch("needs")).to contain_exactly("check", "validate")
  end
end
