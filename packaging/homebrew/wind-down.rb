# Homebrew formula for Wind-down. Lives in the neteinstein/homebrew-tap repository as
# Formula/wind-down.rb; the copy here is the source it's updated from. The tap's copy is
# authoritative for url/version/sha256: a release can only be pinned there, after the commit
# it points at exists on main. The app was called Bedtime up to 1.0.2: the tap's
# formula_renames.json maps the old `bedtime` formula to this one.
#
# Install:
#   brew install neteinstein/tap/wind-down         # pinned version below
#   brew install --HEAD neteinstein/tap/wind-down  # latest main
#
# Releasing a new version: point `url` at the new commit (or tag) archive, update `version`
# to match Support/Info.plist, and set `sha256` to the output of
#   curl -L <url> | shasum -a 256
class WindDown < Formula
  desc "Menu bar app that winds your Mac down at night: mute, dim, warm, Focus, quit apps"
  homepage "https://github.com/neteinstein/MacOS-Wind-down"
  url "https://github.com/neteinstein/MacOS-Wind-down/archive/COMMIT.tar.gz"
  version "1.0.6"
  sha256 "SHA256"
  license "SUL-1.0"
  head "https://github.com/neteinstein/MacOS-Wind-down.git", branch: "main"

  depends_on macos: :sonoma

  def install
    # Builds with the system Swift toolchain (Xcode 15+ command line tools are enough)
    # and ad-hoc signs, exactly like a manual source build. SwiftPM's own sandbox can't
    # nest inside Homebrew's build sandbox ("sandbox_apply: Operation not permitted").
    system "scripts/build-app.sh", "--disable-sandbox"
    prefix.install "build/Wind-down.app"
  end

  def caveats
    <<~EOS
      Wind-down is a menu bar app. To start it once:
        open "#{opt_prefix}/Wind-down.app"

      To start it at every login, use brew services (below) rather than
      "Open Wind-down at login" in the app's Settings: the service runs the app
      from #{opt_prefix}, which keeps pointing at the newest version after
      brew upgrade. Only one copy runs at a time.
        brew services start neteinstein/tap/wind-down

      Coming from Bedtime (the app's old name)? Wind-down takes over its rules
      the first time it runs. If you started Bedtime with brew services, start
      Wind-down's service instead:
        brew services start neteinstein/tap/wind-down

      If Homebrew refuses to load the formula from an untrusted tap, run:
        brew trust --formula neteinstein/tap/wind-down

      brew upgrade doesn't restart a running Wind-down. If you started it with
      brew services:
        brew services restart wind-down
      If you opened it yourself, open it again: the new version takes over.

      The build is ad-hoc signed, so macOS asks again after each upgrade for
      the permissions Wind-down uses (notifications, and System Events for
      Dark Mode). Your rules are kept.
    EOS
  end

  service do
    run opt_prefix/"Wind-down.app/Contents/MacOS/WindDown"
    process_type :interactive
  end

  test do
    assert_path_exists prefix/"Wind-down.app/Contents/MacOS/WindDown"
  end
end
