# frozen_string_literal: true

require "spec_helper"
require "yaml"
require_relative "../.github/scripts/lib/script_helpers"

RSpec.describe "Homebrew runners" do
  %w[tap-ci upstream-release-validation].each do |workflow|
    it "runs #{workflow} on Ubuntu" do
      jobs = YAML.safe_load_file(".github/workflows/#{workflow}.yml").fetch("jobs")
      expect(jobs.values.map { |job| job.fetch("runs-on") }).to all(match(/\Aubuntu-/))
    end
  end
end

RSpec.describe "Tap CI" do
  let(:target) { "pbsladek/tap/ai-mr-comment" }

  before do
    allow(ScriptHelpers).to receive(:ensure_tool!)
    allow(ScriptHelpers).to receive(:capture_cmd!).with("brew", "tap").and_return("")
    allow(ScriptHelpers).to receive(:run_cmd!)
  end

  it "trusts the checked-out formula before auditing on GitHub runners" do
    expect(ScriptHelpers).to receive(:run_cmd!).with("brew", "tap", "--custom-remote", "pbsladek/tap", anything).ordered
    expect(ScriptHelpers).to receive(:run_cmd!).with("brew", "trust", "--formula", target).ordered
    expect(ScriptHelpers).to receive(:run_cmd!).with("brew", "audit", "--strict", "--online", target).ordered
    ClimateControl.modify(GITHUB_ACTIONS: "true", TAP_NAME: "pbsladek/tap") { load ".github/scripts/tap-ci.rb" }
  end

  it "leaves local Homebrew trust settings alone" do
    ClimateControl.modify(GITHUB_ACTIONS: nil) { load ".github/scripts/tap-ci.rb" }
    expect(ScriptHelpers).not_to have_received(:run_cmd!).with("brew", "trust", any_args)
  end
end
