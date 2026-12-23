class AiMrComment < Formula
  desc "Generate AI-powered MR/PR comments from git diffs"
  homepage "https://github.com/pbsladek/ai-mr-comment"
  url "https://github.com/pbsladek/ai-mr-comment/archive/refs/tags/v1.12.3.tar.gz"
  sha256 "065f2f97554910b3a91d3ccee89fddec04c92dc575218d37b374e4926fef3f24"
  license "MIT"

  depends_on "go" => :build

  def install
    ldflags = %W[
      -s -w
      -X main.Version=#{version}
      -X main.Commit=325331f
      -X main.CommitFull=325331f9b5a02431f5a3ac1cbe0f6c5aa3d9f317
    ]
    system "go", "build", *std_go_args(ldflags: ldflags.join(" ")), "./cmd/ai-mr-comment"
  end

  test do
    assert_match "Generate MR/PR comments using AI", shell_output("#{bin}/ai-mr-comment --help")
  end
end
