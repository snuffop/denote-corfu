# AGENTS.md — Denote-Corfu

## Project overview

Denote-Corfu is a standalone Emacs Lisp package providing automatic and explicit note-link completion using Denote and the native Emacs Completion at Point Functions (CAPF) interface.

The project aims to provide Zettlr-style live note suggestions within Emacs while preserving Denote's native architecture, filenames, identifiers, keywords and linking conventions.

- Repository: https://github.com/snuffop/denote-corfu
- Local directory: `~/Projects/Emacs/denote-corfu`
- License: GPL-3.0-or-later
- Primary development environment: Emacs 30.2, Doom Emacs, Arch Linux.
- Stable baseline: v0.1.2
- Current development target: v0.1.3

## Architecture

- Use native Emacs CAPF interfaces.
- Corfu is the preferred completion frontend, not a hard dependency.
- Denote is the only required external package.
- Remain independent of Doom Emacs.
- Prefer upstream public APIs over duplicated functionality.
- Do not hardcode Denote directory paths.
- Do not require external databases, cloud services or AI providers for core functionality.
- Avoid unnecessary dependencies.
- Preserve existing Denote functionality.

## Release roadmap

### 0.1.x — Core Denote

Concentrate exclusively on standard, single-directory Denote functionality.

- Automatic inline note suggestions.
- Explicit link completion.
- Title and keyword matching.
- Graphics and document completion.
- Native Denote links.
- Optional denote-data integration.
- File-extension-based link formatting.
- Rename-safe navigation.
- Completion caching and performance optimization.
- Comprehensive ERT regression testing.
- Org, Markdown and supported plain-text compatibility.

Do not introduce multi-silo complexity during the 0.1.x development cycle.

### 0.2.x — Multi-silo integration

Begin only after 0.1.x is stable.

- Optional denote-silo integration.
- Discover silo directories through upstream APIs.
- Cross-silo completion.
- Cross-silo navigation.
- Independent denote-data Boolean settings for the default directory and each silo.
- Custom link-format function.
- Optional custom link-resolution function.
- Duplicate identifier handling.
- Conditional dependency initialization.
- Extensive testing with and without silo integration.

Users may already implement custom Org link types for cross-silo navigation. Accommodate these implementations without requiring them.

Do not assume that native Denote identifiers automatically resolve across silos.

### 0.3.x — Knowledge discovery

Provisional scope:

- Unlinked mention detection.
- Context-aware suggestions.
- Related-note discovery.
- Ripgrep-based searching where appropriate.

### 0.4.x — Semantic discovery

Provisional scope:

- Optional local embeddings.
- Optional Ollama integration.
- Optional SQLite indexing.
- No mandatory cloud dependencies.

## Completion behavior

### Completion triggers

- Ordinary typing: automatic live suggestions.
- `[[`: explicit note-link completion.
- `[!`: graphics completion.
- `[&`: document completion.

The document trigger and minimum automatic completion length should remain configurable.

Initial proposed minimum completion length: three characters.

Explicit triggers and automatic completion must coexist without interfering with ordinary editing.

### Completion eligibility

Completion eligibility is determined by the source file's existence and supported extension.

| Buffer state | Completion |
|---|---|
| Existing file, unmodified | Enabled |
| Existing file, modified but unsaved | Enabled |
| New file not yet saved to disk | Disabled |
| New file saved for the first time | Enabled |
| Buffer without an associated filename | Disabled |
| Unsupported file extension | Disabled |

Use `buffer-file-name` and `file-exists-p` when determining eligibility.

Do not use `buffer-modified-p` to disable completion.

Reevaluate eligibility following file creation, Save As operations and filename changes.

### File-type detection

The source file extension determines inserted link syntax.

The target file extension determines candidate classification.

Do not rely exclusively on `major-mode`.

Supported source formats should follow native Denote support, including:

- Org.
- Markdown.
- Supported plain-text formats.

Use Denote's native file-type detection and link formatting APIs wherever possible.

Unsupported extensions must not activate completion by default.

## Matching and ranking

Return all eligible files whose titles or keywords match the input.

Apply the following ranking in descending priority:

1. Exact title match.
2. Title prefix match.
3. Exact keyword match.
4. Partial keyword match.
5. Partial title match.

Additional requirements:

- Case-insensitive matching.
- Return all matching candidates, not only the highest-ranked tier.
- Deduplicate candidates matching multiple criteria.
- Alphabetical sorting within each priority tier.
- Preserve ranking when optional metadata integration is enabled.
- Display keywords and file types in completion annotations.
- Apply appropriate target-type filtering for graphics and documents.

Denote keywords must be discoverable from native filenames without requiring denote-data.

Ensure the completion frontend does not inadvertently override the intended ranking or discard keyword-only matches.

## Link generation

Use native Denote link formatting and identifiers during 0.1.x.

Links must remain navigable after target files are renamed.

Avoid absolute-path links where native identifier-based links are supported.

Source file extensions determine the appropriate link syntax.

Do not introduce custom cross-silo link formats until 0.2.x.

### Future extension points

Proposed interfaces for 0.2.x:

- `denote-corfu-link-format-function`
- `denote-corfu-link-resolve-function`

These names and interfaces are provisional until implementation.

Custom formatters should allow users to integrate their own link types without modifying Denote-Corfu internals.

## Optional dependency management

Denote is the only hard dependency.

Denote-data is optional during 0.1.x.

Denote-silo becomes an optional dependency during 0.2.x.

Requirements:

- Conditional initialization.
- Explicit Boolean configuration toggles.
- Support dependencies loaded before or after Denote-Corfu.
- Idempotent initialization.
- Graceful fallback when optional dependencies are unavailable.
- Appropriate warnings when enabled dependencies are missing.
- Cache invalidation when integrations change.

Do not use unconditional load-order requirements for optional packages.

Use `with-eval-after-load` or other appropriate native Emacs mechanisms.

Verify upstream APIs before implementing integrations.

Do not invent upstream function names.

## Performance

Automatic completion must not introduce perceptible typing latency.

- Avoid repeatedly scanning the entire Denote directory on every keystroke.
- Cache candidate metadata appropriately.
- Invalidate caches when necessary.
- Handle file creation, deletion and renaming.
- Avoid unnecessary blocking operations.
- Keep cache behavior configurable where appropriate.

The original prototype used a fifteen-second cache. This is an implementation choice subject to testing, not a permanent requirement.

## Testing

Use Emacs' built-in ERT framework.

Distinguish unit tests from integration tests.

Mocked tests do not establish compatibility with real upstream packages.

Tests must use temporary directories and generated fixtures. Never modify the user's actual note collection.

### Core test coverage

- Automatic completion triggers.
- Explicit completion triggers.
- Minimum completion length.
- Title matching.
- Keyword matching.
- Partial keyword matching.
- Five-tier ranking.
- Alphabetical tie-breaking.
- Case-insensitive matching.
- Candidate deduplication.
- Duplicate titles.
- Duplicate identifiers.
- Graphics filtering.
- Document filtering.
- Completion annotations.
- Native link formatting.
- Navigation after target renaming.
- Source and target extension detection.
- Unsupported extensions.
- Unsaved new files.
- Modified existing files.
- Buffers without filenames.
- First-save activation.
- Save As operations.
- Filename extension changes.
- Extension and major-mode mismatches.
- Optional denote-data enabled and disabled.
- Optional dependency loading order.
- Missing optional dependencies.
- Cache invalidation.
- Real CAPF and Corfu behavior.

### Multi-silo test coverage — 0.2.x

Test both single-directory and multi-silo configurations extensively.

- Native silo directory discovery.
- Cross-silo candidate discovery.
- Cross-silo navigation.
- Custom link formatting.
- Custom link resolution.
- Renamed target files.
- Duplicate titles and identifiers across silos.
- Default-directory metadata settings.
- Per-silo metadata settings.
- Silo enabled and disabled.
- Denote-data enabled and disabled.
- Optional dependency combinations.
- Regression testing against all 0.1.x behavior.

## Release criteria

Do not advance from 0.1.x to 0.2.x until:

- All applicable ERT tests pass.
- Byte compilation produces no warnings.
- Native Denote integration is validated.
- Corfu integration is validated.
- Typing performance is acceptable.
- Links remain navigable after file renaming.
- Real-world testing under Doom Emacs succeeds.
- No known significant regressions remain.

Never report tests as passed unless they were actually executed successfully.

## Git workflow

GitHub is the canonical source of truth.

- `main`: stable releases.
- `develop`: active development.
- Feature branches: isolated changes where appropriate.
- Git tags: versioned releases.
- ZIP archives: release artifacts rather than the primary development mechanism.

Do not merge unvalidated development changes into `main`.

Configure GitHub Actions for ERT and byte compilation.

Test against supported Emacs versions where practical.

Keep commits focused and descriptive.

Do not advance release versions without appropriate validation.

## Documentation

Maintain the following files:

- `AGENTS.md` — authoritative development requirements and agent instructions.
- `PROJECT-PROMPT.md` — synchronized ChatGPT project instructions.
- `README.org` — installation, configuration and usage.
- `CHANGELOG.org` — release history, changes and known limitations.
- `doc/denote-corfu.texi` — native Emacs Info documentation.
- `doc/denote-corfu.info` — compiled Info manual when successfully generated.
- `LICENSE` — project licensing.

### Emacs-native documentation

- Public functions and variables require meaningful docstrings.
- Support `describe-function` and `describe-variable`.
- Use `defgroup` and `defcustom` for user-facing configuration.
- Provide Customize integration.
- Provide Info documentation accessible through `C-h i` when installed.

### Primary references

- Emacs Lisp Reference Manual: https://www.gnu.org/software/emacs/manual/html_node/elisp/
- Emacs Lisp Completion: https://www.gnu.org/software/emacs/manual/html_node/elisp/Completion.html
- Completion in Buffers: https://www.gnu.org/software/emacs/manual/html_node/elisp/Completion-in-Buffers.html
- ERT Manual: https://www.gnu.org/software/emacs/manual/html_node/ert/
- Denote Manual: https://protesilaos.com/emacs/denote
- Corfu: https://github.com/minad/corfu

Consult installed Emacs Info documentation and upstream package documentation before relying on assumptions about APIs.

## Development practices

- Work incrementally.
- Verify each significant change.
- Prefer small, testable changes.
- Do not introduce premature architectural complexity.
- Document approved project decisions from development conversations.
- Keep project instructions and repository documentation synchronized.
- Clearly distinguish implemented, tested, proposed and unverified functionality.
- Disclose blockers, limitations and unapproved design decisions.
- Never claim repository changes or test results without verification.

## Current development checkpoint

The v0.1.2 baseline is committed to `main` at `f87d343`.

The next release is v0.1.3.

Outstanding work:

- Establish the `develop` branch.
- Commit project documentation.
- Audit existing Emacs Lisp source.
- Correct completion eligibility for modified existing files.
- Validate completion ranking.
- Verify native Denote APIs.
- Verify optional denote-data APIs.
- Validate graphics and document completion.
- Expand ERT coverage.
- Run ERT tests.
- Run byte compilation.
- Configure GitHub Actions.
- Perform real-world integration testing.

Do not begin 0.2.x development until the core 0.1.x release criteria are satisfied.
