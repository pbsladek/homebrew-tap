# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require_relative "../../.github/scripts/lib/script_helpers"

RSpec.describe ScriptHelpers do
  describe ".fail!" do
    it "prints to stderr and exits with status 1" do
      expect {
        expect { ScriptHelpers.fail!("Something went wrong") }
          .to output(/Something went wrong/).to_stderr
      }.to raise_error(SystemExit) do |error|
        expect(error.status).to eq(1)
      end
    end
  end

  describe ".run_cmd!" do
    it "returns stdout on success" do
      status = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture3).with("echo", "hello").and_return(["hello\n", "", status])

      result = ScriptHelpers.run_cmd!("echo", "hello")
      expect(result).to eq("hello\n")
    end

    it "warns stderr and exits on failure" do
      status = instance_double(Process::Status, success?: false)
      allow(Open3).to receive(:capture3).with("false").and_return(["", "error message", status])

      expect {
        expect { ScriptHelpers.run_cmd!("false") }
          .to output(/error message/).to_stderr
      }.to raise_error(SystemExit) do |error|
        expect(error.status).to eq(1)
      end
    end
  end

  describe ".ensure_tool!" do
    around do |example|
      Dir.mktmpdir do |dir|
        ClimateControl.modify(PATH: dir) { example.run }
      end
    end

    it "finds an executable without an external command utility" do
      File.symlink(RbConfig.ruby, File.join(ENV.fetch("PATH"), "brew"))
      expect { ScriptHelpers.ensure_tool!("brew") }.not_to raise_error
    end

    it "rejects directories and files without execute permission" do
      File.write(File.join(ENV.fetch("PATH"), "brew"), "")
      Dir.mkdir(File.join(ENV.fetch("PATH"), "git"))
      expect(ScriptHelpers.tool_available?("brew")).to be(false)
      expect(ScriptHelpers.tool_available?("git")).to be(false)
    end

    it "exits if tool is not available" do
      expect {
        expect { ScriptHelpers.ensure_tool!("missing_tool") }.to output(/Required tool not found: missing_tool/).to_stderr
      }.to raise_error(SystemExit) do |error|
        expect(error.status).to eq(1)
      end
    end
  end
end
