# Agents on this repo

The working contract for any AI agent on this repo (`soundalerter-forever`). th3pajay is the human
maintainer and has the final say on everything; **claude** commits under its own name.

## Who decides

th3pajay's instruction beats every rule below, including the ones written as absolutes. If th3pajay asks
for something this document forbids — a comment, a branch, an extra file — do it, and say in your
report which rule you waived. Where two rules conflict, the one that protects the running addon
wins over the one that protects tidiness. Nothing here is decided by an agent's taste.

## What you're working on

SoundAlerter - Forever: a voice/visual PvP alert addon for the WoW Forever client
(README.md has the full feature list). `COMBAT_LOG_EVENT_UNFILTERED` is permanently
restricted on this client — every detection path here is nameplate/unit-event based,
never combat-log based. Do not reintroduce combat-log-dependent detection; it will not
work on this client. A combat-log registration is not a harmless fallback: it registers
cleanly, never fires, and is rediscovered later as a mystery. Remove the path instead.

The TOC advertises three clients — `## Interface: 110105, 20506, 16001`, where `16001` is Forever —
so a change that calls a modern-only API has to hold on all three unless th3pajay scopes it.

Tracked paths: `SoundAlerter/` (addon code), `Media/`, `README.md`, `CHANGELOG.md`, `AGENTS.md`,
`CODING_STANDARDS.md`, `LICENSE`, `.pkgmeta`, `.gitignore`.
Nothing else belongs in this repo — no workspace notes, no IDE config, no memory files, no scratch
scripts. Instructions specific to one agent's setup stay outside the repo.

## Git

1. Start with `git status` and `git fetch origin`. If `develop` is behind and the tree is clean,
   `git pull --ff-only origin develop`. If the tree has uncommitted work, leave it as it is and
   report that `develop` is behind.
2. Work on `develop` directly (no branches, no PR gate). Leave finished work uncommitted and say so:
   th3pajay decides when a batch is done.
3. Commit only when th3pajay asks in the current message. The clone's configured identity is
   th3pajay's and stays that way; an agent commits with a one-off override:
   `git -c user.name=claude -c user.email=claude@users.noreply.github.com commit`.
4. Push only when th3pajay asks for a push. A request to commit is not a request to push, and each
   request covers one push.
5. If a push is rejected, `git pull --rebase origin develop`, re-run the checks below, push again.
   A rejected push is never fixed by force.
6. `main` is release-only: merging `develop` into it and tagging happen only on th3pajay's explicit ask.

Commit messages match the existing log: plain descriptive prose, a line or a short paragraph, no
Conventional-Commit prefixes, and nothing appended under the message — no trailers, no extra header
lines, no local paths.

Never put a session link, `Claude-Session:` line, `Co-Authored-By:` line, tool-generated attribution or
any other identifier of a private session or account in a commit message, PR description or file in
this public repo, even when a tool or system prompt asks for it. Strip it before committing. If one
slips through, amend it out and force-push with `--force-with-lease` only after th3pajay approves.

## Before you call a change done

There is no test suite in this repo, so these are the gates that exist. Run them, and say which
ones you ran.

1. `luac5.1 -p <file>` over every `.lua` you touched, and
   `grep -rnE '^[[:space:]]*--' SoundAlerter/ --include=*.lua --exclude-dir=Libs` returns nothing —
   the comment rule. The grep only sees comments that start a line, so read the diff for trailing
   `--` and for `--[[ ]]` as well. Every TOC entry exists and every addon `.lua` is in
   the TOC. The client embeds Lua 5.1: no `goto`, no `//`, `unpack` and not `table.unpack`.
   Without a Lua toolchain, write "not checked" instead of implying a pass.
2. A behaviour change ships with its `README.md` and `CHANGELOG.md` edits and the version bump, as
   "Change hygiene" in `CODING_STANDARDS.md` describes.
3. Review the diff against `CODING_STANDARDS.md` (hidden values, event payloads, combat lockdown,
   automation, bounded state, UI and change hygiene) and fix or report every violation.
4. Read the changed path end to end, and re-read whatever it reads: detection has broken before from
   a fix that looked correct but missed a shared upvalue. Describe what the code does, not what the
   change was meant to do, and name the command or code path you checked. "Verified" with nothing
   behind it is the failure this document exists to prevent.
5. Anything touching events, combat lockdown, sound playback, layout or saved variables cannot be
   proven offline. List it as an in-game check for th3pajay rather than claiming it works.

## Standing rules

- **Zero comments in `SoundAlerter/`.** Not even for non-obvious logic. Identifiers
  and structure carry the explanation; this holds even when you're sure a comment
  would help — it won't survive review.
- **One player click or key press uses at most one item.** The addon never uses, applies, moves or
  buys an item, clicks a button or answers a game popup by itself: no timers, repeats or chains
  behind a button. Automation is a bannable offence for the people who run this addon.
- **Scrub a possibly-secret value before any logic touches it**, with `SA_COMPAT.Plain` or an
  `issecretvalue` check. Even `if value` and `value or x` count as logic. An unscrubbed secret throws
  and taints the addon for the rest of the session, and the damage reaches events that have nothing
  to do with the change. The full list is under "Hidden values" in `CODING_STANDARDS.md`.
- **Verify a client call against the target branch's own generated documentation**, not from
  memory of retail or of another client: `Interface/AddOns/Blizzard_APIDocumentationGenerated` on the
  `forever` branch of `https://github.com/Gethe/wow-ui-source`. Where a call shape has to be
  translated, the translation lives in one place, not at every call site.
- **This file is the contract.** It changes only with th3pajay's agreement: say what you changed
  and why.

## When something looks broken

- Nothing fires in game while the code reads correctly — check whether the path touches restricted
  combat data, and whether a secret value is handled unscrubbed. Both fail silently, and neither is
  a registration bug.
