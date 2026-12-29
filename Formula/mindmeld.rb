class Mindmeld < Formula
  desc     "Continuity engine for an agent-fed knowledge base"
  homepage "https://github.com/aschreifels/homebrew-mindmeld"
  # 0.6.0, not v0.6.0: Homebrew's version field is the package's
  # own identity and feeds upgrade comparison, and `brew style` rejects a
  # leading "v" there (FormulaAudit/Version). The git tag and the release
  # asset filenames are a separate namespace and keep the "v" they were built
  # with — hence two tokens rather than one.
  version  "0.6.0"
  license  "Apache-2.0"

  # git:     `init` clones/pulls the knowledge base with it.
  # ripgrep: the sweep and several other organs shell out to `rg`.
  # yq:      mindmeld.toml is read through it.
  #
  # Declared before the platform blocks below because `brew style` wants that
  # order (FormulaAudit/ComponentsOrder).
  depends_on "git"
  depends_on "ripgrep"
  depends_on "yq"
  # Deliberately NOT depends_on "qmd": no Homebrew formula exists for qmd.
  # preflight already has a doc-pointer branch for a missing qmd — it
  # points the user at manual install instructions instead of failing the
  # whole install — and that stays the story for brew users too.

  # Four artifacts, one per platform `make dist` builds. Each `url` points
  # at that version's GitHub release on the tap repo; each `sha256` is the
  # matching line from dist/checksums.txt. Homebrew picks exactly one of
  # these four blocks per install, based on the running machine.
  on_macos do
    on_arm do
      url "https://github.com/aschreifels/homebrew-mindmeld/releases/download/v0.6.0/mindmeld_v0.6.0_darwin_arm64.tar.gz"
      sha256 "b2524ba0ead50f0a4bea62948858c7c5b10513a2eb4ae28a40205abc854559a8"
    end
    on_intel do
      url "https://github.com/aschreifels/homebrew-mindmeld/releases/download/v0.6.0/mindmeld_v0.6.0_darwin_amd64.tar.gz"
      sha256 "38c51b990df531555628adac6d6dffa44d19c67a49fffc944f95b997049fa2ea"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/aschreifels/homebrew-mindmeld/releases/download/v0.6.0/mindmeld_v0.6.0_linux_arm64.tar.gz"
      sha256 "90a46d5f32b682e6a742b1b6827fbe28e357cc1a80786e581008ae81360b88b2"
    end
    on_intel do
      url "https://github.com/aschreifels/homebrew-mindmeld/releases/download/v0.6.0/mindmeld_v0.6.0_linux_amd64.tar.gz"
      sha256 "9429f2e0083c135d167c1aca5a88bf1114aece17f124aac3258f0ae2f39d4da8"
    end
  end

  def install
    bin.install "bin/mindmeld"

    # The content ring, installed as one tree so the asset resolver's
    # keg candidate (<exe>/../libexec) finds every marker together.
    # skills, templates, bases, kb-scaffold, and mindmeld.toml.example are
    # the five paths the resolver requires as a set — ship four of them and
    # every command that resolves the ring fails its own marker check on a
    # brand-new install. hooks/ isn't itself a marker, but ships because
    # `init` symlinks the pulse hook out of it. docs/ isn't a marker either,
    # but ships because `mindmeld docs`/`docs install` read it straight off
    # the ring, same as hooks/. adapters/ is the third non-marker that has
    # to ship: shipped skills point readers at adapters/<name>/notes.md for
    # the harness facts they deliberately no longer carry themselves, so
    # omitting it leaves a brew install with skills referencing a path that
    # does not exist on that machine.
    libexec.install "skills", "templates", "bases", "kb-scaffold",
                     "hooks", "docs", "adapters", "mindmeld.toml.example"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/mindmeld --version")

    # `doctor` exits nonzero against a virgin HOME by design — there's no
    # knowledge base yet for it to find, so a fresh `brew test` failing on
    # exit code alone would be a false negative. Assert the provenance line
    # instead: the honest positive signal from this install is "the binary
    # resolved its content ring as a managed (brew) install," not "the
    # command exited zero."
    assert_match "managed", shell_output("#{bin}/mindmeld doctor 2>&1", 1)
  end
end
