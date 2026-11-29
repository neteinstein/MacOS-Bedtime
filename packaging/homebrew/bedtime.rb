# Homebrew formula for Bedtime. Lives in the neteinstein/homebrew-tap repository as
# Formula/bedtime.rb; the copy here is the source it's updated from. The tap's copy is
# authoritative for url/version/sha256: a release can only be pinned there, after the commit
# it points at exists on main.
#
# Install:
#   brew install neteinstein/tap/bedtime         # pinned version below
#   brew install --HEAD neteinstein/tap/bedtime  # latest main
#
# Releasing a new version: point `url` at the new commit (or tag) archive, update `version`
# to match Support/Info.plist, and set `sha256` to the output of
#   curl -L <url> | shasum -a 256
class Bedtime < Formula
  desc "Menu bar app that winds your Mac down at night: mute, dim, warm, Focus, quit apps"
  homepage "https://github.com/neteinstein/MacOS-Bedtime"
  url "https://github.com/neteinstein/MacOS-Bedtime/archive/COMMIT.tar.gz"
  version "1.0.2"
  sha256 "SHA256"
  license "SUL-1.0"
  head "https://github.com/neteinstein/MacOS-Bedtime.git", branch: "main"

  depends_on macos: :sonoma

  def install
    # Builds with the system Swift toolchain (Xcode 15+ command line tools are enough)
    # and ad-hoc signs, exactly like a manual source build. SwiftPM's own sandbox can't
    # nest inside Homebrew's build sandbox ("sandbox_apply: Operation not permitted").
    system "scripts/build-app.sh", "--disable-sandbox"
    prefix.install "build/Bedtime.app"
  end

  def caveats
    <<~EOS
      Bedtime is a menu bar app. To start it once:
        open "#{opt_prefix}/Bedtime.app"

      To start it at every login, use brew services (below) rather than
      "Open Bedtime at login" in the app's Settings: the service runs the app
      from #{opt_prefix}, which keeps pointing at the newest version after
      brew upgrade. Only one copy runs at a time.
        brew services start neteinstein/tap/bedtime

      If Homebrew refuses to load the formula from an untrusted tap, run:
        brew trust --formula neteinstein/tap/bedtime

      brew upgrade doesn't restart a running Bedtime. If you started it with
      brew services:
        brew services restart bedtime
      If you opened it yourself, open it again: the new version takes over.

      The build is ad-hoc signed, so macOS asks again after each upgrade for
      the permissions Bedtime uses (notifications, and System Events for
      Dark Mode). Your rules are kept.
    EOS
  end

  service do
    run opt_prefix/"Bedtime.app/Contents/MacOS/Bedtime"
    process_type :interactive
  end

  test do
    assert_path_exists prefix/"Bedtime.app/Contents/MacOS/Bedtime"
  end
end
