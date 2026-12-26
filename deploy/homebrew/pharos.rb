# Homebrew formula for the standalone Pharos CLI.
#
# The formula installs the `pharos` executable that .github/workflows/cli-binaries.yml attaches
# to each v* GitHub Release, so it needs neither Node nor npm. The four sha256 values below are
# the v0.3.1 release's own SHA256SUMS, which is itself cosign-signed and verifiable against
# cli-binaries.yml at that tag.
#
# Tap: github.com/Bobcatsfan33/homebrew-pharos, where this file lives as Formula/pharos.rb.
#   brew tap bobcatsfan33/pharos && brew install pharos
#
# On a new release: update the version in all four URLs, the four sha256 values from that
# release's SHA256SUMS, and the version asserted in the test block; then
# `brew audit --strict pharos` and `brew test pharos`. The release workflow does this.
#
# `version` is deliberately not declared: Homebrew scans it from the URL, and declaring both is
# an audit failure (`version is redundant with version scanned from URL`).
class Pharos < Formula
  desc "Policy verdicts for AI agents, with a signed hash-chained evidence record"
  homepage "https://github.com/Bobcatsfan33/Pharos"
  license "Apache-2.0"

  on_macos do
    on_arm do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v0.3.1/pharos-darwin-arm64.tar.gz"
      sha256 "188672979f1b4471b8d28b8b5ba44672a32242a2430ff6df9a95684860a1baf2"
    end
    on_intel do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v0.3.1/pharos-darwin-x86_64.tar.gz"
      sha256 "4dbf764a5d9cc276a47c85ed10e3e369f2465db56ef5c23ca0dd603f30689869"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v0.3.1/pharos-linux-aarch64.tar.gz"
      sha256 "1e609d1b227f577f750d6e6c3fa733b36e7632a81d5b2ec2e9151aa267519e55"
    end
    on_intel do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v0.3.1/pharos-linux-x86_64.tar.gz"
      sha256 "6830dfcc55e1daa855f969aded548999f341ed6c98efe22c012905666a76f824"
    end
  end

  def install
    bin.install "pharos"
  end

  test do
    assert_match "0.3.1", shell_output("#{bin}/pharos --version")
    system bin/"pharos", "init"
    system bin/"pharos", "demo"
  end
end
