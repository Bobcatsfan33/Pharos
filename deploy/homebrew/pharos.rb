# DRAFT Homebrew formula for the standalone Pharos CLI. NOT INSTALLABLE UNTIL A RELEASE SHIPS
# BINARIES.
#
# The formula installs the `pharos` executable that .github/workflows/cli-binaries.yml attaches
# to each v* GitHub Release, so it needs neither Node nor npm. To activate it:
#   1. Tag a release and let cli-binaries.yml publish pharos-<platform>.tar.gz + SHA256SUMS.
#   2. Replace VERSION and the four sha256 placeholders with the release's SHA256SUMS lines.
#   3. Create github.com/Bobcatsfan33/homebrew-pharos, commit this as Formula/pharos.rb, then
#      `brew audit --strict --new pharos` and `brew test pharos`.
#      Users: brew tap bobcatsfan33/pharos && brew install pharos
class Pharos < Formula
  desc "Real-time policy verdicts for AI agents with a signed, hash-chained evidence record"
  homepage "https://github.com/Bobcatsfan33/Pharos"
  version "VERSION"
  license "Apache-2.0"

  on_macos do
    on_arm do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v#{version}/pharos-darwin-arm64.tar.gz"
      sha256 "REPLACE_WITH_SHA256_DARWIN_ARM64"
    end
    on_intel do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v#{version}/pharos-darwin-x86_64.tar.gz"
      sha256 "REPLACE_WITH_SHA256_DARWIN_X86_64"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v#{version}/pharos-linux-aarch64.tar.gz"
      sha256 "REPLACE_WITH_SHA256_LINUX_AARCH64"
    end
    on_intel do
      url "https://github.com/Bobcatsfan33/Pharos/releases/download/v#{version}/pharos-linux-x86_64.tar.gz"
      sha256 "REPLACE_WITH_SHA256_LINUX_X86_64"
    end
  end

  def install
    bin.install "pharos"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/pharos --version")
    system bin/"pharos", "init"
    system bin/"pharos", "demo"
  end
end
