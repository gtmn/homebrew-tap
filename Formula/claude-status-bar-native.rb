class ClaudeStatusBarNative < Formula
  desc "Menu bar status for Claude Code, native hooks and a transcript fallback"
  homepage "https://github.com/gtmn/claude-status-bar"
  url "https://github.com/gtmn/claude-status-bar/archive/refs/tags/v0.4.5.4.tar.gz"
  sha256 "872363f931c736c9de1d68083683011bf2985fbecca7680ea42b4662f0bb17c3"
  license "MIT"
  head "https://github.com/gtmn/claude-status-bar.git", branch: "main"

  # Fork of m1ckc3s/claude-status-bar (the `claude-status-bar` cask): its hooks run the app's own
  # binary instead of Node.js, and where Claude Code runs no own hooks it reads the session
  # transcripts instead. Built from source on this Mac, ad-hoc signed: nothing is downloaded
  # as a binary, so Gatekeeper has nothing to quarantine and no Developer ID is needed.
  depends_on macos: :monterey

  conflicts_with cask: "claude-status-bar", because: "both install Claude Status Bar.app with the same hooks"

  def install
    ENV["CSB_VERSION"] = version.to_s unless build.head?
    ENV["ARCHS"] = Hardware::CPU.arch.to_s
    system "./build.sh"
    prefix.install "build/Claude Status Bar.app"
  end

  # Where Claude Code doesn't run your own hooks (they are what open the app), the service keeps it
  # running from login; a service copy doesn't quit itself.
  service do
    run opt_prefix/"Claude Status Bar.app/Contents/MacOS/ClaudeStatusBar"
    run_at_load true
    keep_alive false
  end

  def caveats
    <<~EOS
      Open it once: that adds its hooks to ~/.claude/settings.json (it starts by
      itself with every Claude Code session after that):
        open "#{opt_prefix}/Claude Status Bar.app"

      If Claude Code runs only managed hooks on this Mac (an organisation policy),
      run it as a service instead: it then reads the session transcripts, now and
      at every login:
        brew services start claude-status-bar-native

      Add or remove the hooks from a terminal (remove them before uninstalling):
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

    # The transcript fallback reads a prompt and a pending tool call.
    (testpath/"s.jsonl").write <<~JSONL
      {"type":"user","message":{"role":"user","content":"hi"},"timestamp":"2027-01-15T08:00:00.000Z"}
      {"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"Bash"}]},"timestamp":"2027-01-15T08:00:01.000Z"}
    JSONL
    assert_match "permission|Awaiting permission|Bash",
                 shell_output("\"#{exe}\" --transcript-state #{testpath}/s.jsonl 1800000060 no")
  end
end
