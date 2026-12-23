# pbsladek/homebrew-tap

Homebrew tap monorepo for publishing multiple CLI tools under a single tap.

## Usage

```bash
brew tap pbsladek/tap
brew install ai-mr-comment
```

For a noninteractive install, review the formula first and grant trust only to that formula.

```bash
brew tap pbsladek/tap
brew trust --formula pbsladek/tap/ai-mr-comment
brew install pbsladek/tap/ai-mr-comment
```

## Available Formulae

- `ai-mr-comment` - AI-generated MR/PR review comments from git diffs.

## Tap Structure

```text
.
├── Formula/
│   ├── ai-mr-comment.rb
│   └── <future-formula>.rb
├── LICENSE
└── README.md
```

Each tool should have a dedicated file in `Formula/` named `<formula>.rb`.

## CI Validation

This tap includes GitHub Actions workflows for:

- push/PR checks on this repo: Ruby style/lint, audit, and build-from-source install
- hourly checks for new, finalized releases of `pbsladek/ai-mr-comment`

Workflow logic is implemented in repo scripts:

- `.github/scripts/upstream-release-validation.rb`
- `.github/scripts/tap-ci.rb`
- `.github/scripts/ruby-lint.rb`
- `.github/scripts/ruby-fmt.rb`
- `.github/scripts/open-upstream-release-pr.rb`

The update workflow accepts stable versions newer than the formula. It reads public GitHub data without a cross-repository token.

Ruby checks:

- Lint: `.github/scripts/ruby-lint.rb`
- Format (write): `.github/scripts/ruby-fmt.rb write`
- Format (check only): `.github/scripts/ruby-fmt.rb check`

Unified local checks:

- `make lint` for Bash + Ruby lint and format checks
- `make fmt` to apply Bash + Ruby formatting

### Update ai-mr-comment

**Upstream Release Validation** checks the latest public GitHub release hourly. To check immediately, run the workflow on `main` from the Actions tab.

The check waits for the signed manifest and its signature bundle. Cosign verifies the identity of the upstream release workflow on `main`. The tap checks that the recorded workflow run succeeded, that the tag points to the signed commit, and that the source archive matches the signed SHA-256. A missing manifest, a failed run, or an existing update PR prevents a new PR.

Tap CI and release validation run on Ubuntu with Homebrew for Linux. The validation job audits, builds, and tests the proposed formula before a separate job opens a PR. Review and merge that PR to publish the update. The write job uses the tap's built-in `GITHUB_TOKEN`. Keep **Allow GitHub Actions to create and approve pull requests** enabled in the tap's Actions settings. The workflow only opens PRs.

## Add Another Project Later

1. Create `Formula/<name>.rb` with a `class <Name> < Formula`.
2. Point `url` at a released source tarball (or artifact).
3. Set `sha256` for that release.
4. Implement `install` and `test do`.
5. Commit and push to `main`.

Once pushed, users install with:

```bash
brew install pbsladek/tap/<name>
```
