class ClaudeStatusBarNative < Formula
  desc "Menu bar status indicator for Claude Code, with native hooks (no Node.js)"
  homepage "https://github.com/gtmn/claude-status-bar"
  url "https://github.com/gtmn/claude-status-bar/archive/refs/tags/v0.4.5.1.tar.gz"
  sha256 "acfe8ee094b4bdc42b69d330976eea60513042795414728b2ea53dff1ddee6d0"
  license "MIT"
  head "https://github.com/gtmn/claude-status-bar.git", branch: "main"

  # Fork of m1ckc3s/claude-status-bar (the `claude-status-bar` cask): its hooks run the app's own
  # binary instead of Node.js. Built from source on this Mac, ad-hoc signed: nothing is downloaded
  # as a binary, so Gatekeeper has nothing to quarantine and no Developer ID is needed.
  depends_on macos: :monterey

  conflicts_with cask: "claude-status-bar", because: "both install Claude Status Bar.app with the same hooks"

  def install
    ENV["CSB_VERSION"] = version.to_s unless build.head?
    ENV["ARCHS"] = Hardware::CPU.arch.to_s
    system "./build.sh"
    prefix.install "build/Claude Status Bar.app"
  end

  def caveats
    <<~EOS
      Open it once: that adds its hooks to ~/.claude/settings.json (it starts by
      itself with every Claude Code session after that):
        open "#{opt_prefix}/Claude Status Bar.app"

      Or add them from a terminal (and remove them before uninstalling):
        "#{opt_prefix}/Claude Status Bar.app/Contents/MacOS/ClaudeStatusBar" --install
        "#{opt_prefix}/Claude Status Bar.app/Contents/MacOS/ClaudeStatusBar" --uninstall
    EOS
  end

  test do
    exe = prefix/"Claude Status Bar.app/Contents/MacOS/ClaudeStatusBar"
    assert_predicate exe, :executable?
    system "codesign", "--verify", prefix/"Claude Status Bar.app"

    # The installer adds the hooks with the stable opt path, and a hook event writes the session file.
    ENV["HOME"] = testpath
    ENV["CLAUDE_STATUSBAR_NO_LAUNCH"] = "1"
    assert_match "Installed", shell_output("\"#{exe}\" --install")
    assert_match "--hook prompt", (testpath/".claude/settings.json").read
    pipe_output("\"#{exe}\" --hook prompt", '{"session_id":"t","cwd":"/tmp/p"}', 0)
    assert_match '"state":"thinking"', (testpath/".claude/statusbar/state.d/t.json").read
  end
end
