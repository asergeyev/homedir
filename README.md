# homedir -- opinionated way to prepare mac for work

Workstation setup for Apple Silicon macOS with **zero Homebrew**, applied by reinstalling: wipe the Mac, then rebuild it from this repo plus a backup of the files worth keeping. No Migration Assistant, no full Time Machine restore.

- **Host macOS:**
  - Xcode Command Line Tools (`git`, `make`, `ssh`, `curl`)
  - [`mise`](https://mise.jdx.dev/) for runtimes and core CLIs: `go` (latest 1.x), `node`, `pnpm`, `rust` (stable, through rustup; `cargo install` puts tools in `~/.cargo/bin`), `uv`, `jq`, `yq`, `gh`, `glab`, `rg`, `delta`, `oasdiff`, `shellcheck`, `mc` (Midnight Commander, from conda-forge)
  - `uv`-managed Python: the newest is the default `python3`/`python` in `~/.local/bin`, with 3.12 alongside for irregular CA clients
  - Go tools in `~/go/bin` (`gopls`, `gofumpt`, `golangci-lint-v2`, `dlv`, `garble`, `protoc-gen-go`, `docker-credential-ecr-login`; the private ones your `~/.zprofile-work` lists come with [work](#6-add-work-any-time-later))
  - OrbStack for `docker`, `docker compose`, `docker buildx` and the Linux machines below, with one 20 GB memory limit for all of them, not started at login. Docker's `credsStore` is `ecr-login`, so ECR images pull with your `AWS_PROFILE`; other registries pull anonymously.
  - Standalone `clickhouse` client
  - VS Code (Zed optional), Claude.app and Antigravity.app with their CLIs (`claude`, `agy`); the rest in [`APPS.md`](APPS.md)
- **OrbStack Linux machines** (Lima stays only as an [emergency rollback](#rolling-back-to-lima)):
  - `dev`: Ubuntu toolbox for `aws`, `ansible`, `terraform`/`tf`, `terragrunt`, `kubectl`, `k9s`, `helm`, `trivy`, `nmap`, `iperf3`. On the host each is a `~/.local/bin` link to `bin/vm-shim`, which runs it in `dev` with your AWS profile, region and `KUBECONFIG`, never secrets (`kubectl` is OrbStack's own; `dev kubectl` runs the VM's). With its output piped or redirected (`aws … | less`), a command gets no keyboard input, so it can't prompt: otherwise OrbStack would take over the terminal from the pager. The VM home links `~/.aws`, `~/.kube`, `~/.ssh`, `~/.s3cfg` and `~/.config/{gh,glab-cli}` to the Mac copies and trusts every CA in `~/.config/ca-certificates/`.
  - `clickhouse`: scratch instance, latest version by default; stopped until `orbctl start clickhouse`.

A minimal reinstall works without internet too: the restore needs only what macOS ships and the backup carries homedir, so restore `secrets,~/projects/homedir/` instead of cloning, run `01`–`03`, and continue from `04` once online.

## Configs: copied, compared with homedir-sync

`conf/` holds the configs for zsh, git, mise, VS Code and mc. `install/03-link-configs.sh` copies each one in [`conf/configs.txt`](conf/configs.txt) into `~` where there is none yet. From then on the file is yours: the backup saves it, the restore puts it back, and nothing you or a tool change in it (`git config --global`, VS Code, mc) reaches this public repo by itself.

`homedir-sync` shows how the `sync` ones compare. It checks each against `conf/` and against the copy from when the two last matched, so it knows which side changed (yours, homedir's pulled from another Mac, or both). `--diff` adds the differences, of every config or of one file, ignoring whitespace unless that is all that differs. Copying either way and committing `conf/` are yours to do; the next run remembers that the two match.

```sh
# See which configs differ from homedir's, then what differs in one of them
homedir-sync
homedir-sync --diff ~/.zshrc
```

The `seed` ones are copied once and never synced back: `ignore-revs`, mc's options (mc rewrites them on every exit) and hotlist, and the two work templates. To start a tool over from homedir's copy, `--reset` overwrites yours, so use it carefully: your changes are gone (the old file stays as `<file>.bak.<time>`):

```sh
# Overwrite your mc hotlist with homedir's
./install/03-link-configs.sh --reset mc-hotlist
```

Nothing compares the `seed` ones, so a change in one worth giving the next Mac stays here. [`conf/review-configs.md`](conf/review-configs.md) is a prompt for Claude Code: it compares every config with yours, seed ones included, sorts the differences (for homedir, work-only, secret, this Mac only, tool churn) and makes the changes to `conf/` you pick:

```sh
# From this checkout: review every config and propose changes to conf/
claude "Follow conf/review-configs.md"
```

The zsh and git configs are personal. Work settings go in `~/.zprofile-work`, sourced last by `~/.zprofile` (`GOPRIVATE`, the private Go tools `11` installs, work aliases), and `~/.config/git/config-work`, included last by the git config (a work `[user]`, SSH rewrites for private orgs). homedir ships both as commented templates (tools `zsh-work` and `git-work`, so `--reset zsh,git` leaves them alone; never synced, so your work settings stay out of this repo); the restore brings yours back in its `work` group, with the work SSH hosts in `~/.ssh/config-work` ([step 6](#6-add-work-any-time-later)).

Scripts in `bin/`, the dev-VM shims, the Lima templates and the xbar plugin stay symlinks into this checkout. `03` also links `bin/agentic/`, Claude Code's warn-only Bash hooks, into `~/.claude/hooks/`; a hook removed here leaves a dangling link there to delete.

## Reinstall

First save the old Mac's state ([Saving Mac state before reinstall](#saving-mac-state-before-reinstall)). Then:

### 1. Erase and set up macOS

1. **System Settings → General → Transfer or Reset → Erase All Content and Settings…**
2. On first boot:
   - Create your user with the same short name as on the old Mac, so absolute paths in restored files (`/Users/<you>/projects`, the Obsidian vault) still match.
   - Turn on **FileVault**.
   - **Skip Migration Assistant.**
3. Install the Xcode Command Line Tools:
   ```sh
   xcode-select --install
   ```

### 2. 1Password, secrets, homedir, macOS preferences, host tools

GitHub SSH goes through 1Password's SSH agent (the restored `~/.ssh/config` points `github.com` at it). homedir is public, so it clones anonymously over https and only pushes (and step 6's private Go tools) go over SSH; set 1Password up first. The first two steps happen in its window: 1Password has no supported way to sign in or turn the agent on from a script.

1. Download it from https://1password.com/downloads/mac, open it and sign in.
2. Turn on the SSH agent: **Settings → Developer → Use the SSH agent**. If it offers to change `~/.ssh/config`, skip that: the restore below brings yours back, which already points `github.com` at the agent.
3. Make 1Password the Mac's password manager: in **System Settings → General → AutoFill & Passwords**, under **AutoFill from**, turn **1Password** on and **Passwords** off, so apps and Safari offer 1Password to save and fill passwords and passkeys and Apple Passwords stops offering. In **Safari → Settings → AutoFill**, also untick **User names and passwords**.
4. Review what iCloud keeps: **System Settings → (your name) → iCloud → Passwords** (under **See All** if it isn't listed), **Sync this Mac**. On, this Mac's Apple Passwords, passkeys and Wi-Fi networks are backed up to iCloud and synced with your other Apple devices; off, they stay on this Mac only. Step 3 doesn't change this: passwords already in iCloud stay there until you delete them in the Passwords app.

Then:

```sh
# Re-link the backup folder on the external drive (named for the day the backup was made)
ln -sfn /Volumes/<Drive>/reinstall.<YYYY-MM-DD> ~/BACKUP_FOLDER

# Secrets first: SSH and GPG keys, the GitHub CLI login, shell history. Work comes later (step 6). The backup carries
# this script.
bash ~/BACKUP_FOLDER/homedir-restore --only secrets

# Check the SSH agent: 1Password asks you to approve the key, then GitHub answers "Hi <you>! You've successfully
# authenticated" (and exits 1, as it gives no shell)
ssh -T git@github.com

# Clone homedir anonymously: no git config and no prompts, so 1Password stays out of it; pushes still go over SSH
mkdir -p ~/projects
GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 git clone https://github.com/asergeyev/homedir.git ~/projects/homedir
cd ~/projects/homedir
git remote set-url --push origin git@github.com:asergeyev/homedir.git

# macOS preferences: ⌘' for Writing Tools, the pointer size, the Russian (PC) input source, file extensions, the
# screenshot folder, ~/projects in the Finder sidebar; Touch ID for sudo and the firewall on (each says why, then asks
# for an admin password) and a FileVault check
./install/01-macos-defaults.sh

# Link scripts, Claude Code's hooks and the xbar plugin; copy the tool configs where none exist
./install/03-link-configs.sh

# Restart this shell on homedir's zsh config (the new PATH, 200k-line history) with exec, not by closing the window:
# a Terminal shell started before 03 trims the restored ~/.zsh_history to macOS's 1000 lines when it exits
exec zsh -l

# Bootstrap mise, uv Pythons, the clickhouse client, Go tools, the claude and agy CLIs and Fira Code
./install/04-bootstrap-host.sh
```

Then add desktops in Mission Control up to 4 on the main display, for the ⌘1–⌘4 shortcuts step 4 restores: they have per-Mac ids, so the backup can't carry them. The ⌘' shortcut applies after a logout; one at the end (step 5) covers it and the restore.

### 3. GUI apps and OrbStack

What gets installed and why: [`APPS.md`](APPS.md).

1. Install the apps every reinstall gets, then pick from the rest. 06 and 07 ask about each app and skip the ones already installed; apps marked off are asked about only with `--all`. For App Store picks, sign into the **App Store** app first.
   ```sh
   # No questions: the apps you always want
   ./install/05-install-apps.sh

   # Asks about each: other apps (vendor download, App Store, or their download page)
   ./install/06-install-optional-apps.sh

   # Asks about each: Safari extensions (App Store); turn them on in Safari > Settings > Extensions
   ./install/07-install-safari-extensions.sh
   ```
   To remove an optional app later, uninstall an App Store one with mas. Drag any other one from `/Applications` to the Trash; Zoom (a .pkg) and Logi Options+ (an installer) also put files outside the app, which this leaves behind. 06 and 07 offer a removed app again on the next run: put `off` in front of its line, or delete the line, to stop that.
   ```sh
   # Remove an App Store app; its id is the first argument on its mas_app line in 06 or 07, or comes from `mas list`
   sudo mas uninstall --dry-run <id>
   sudo mas uninstall <id>
   ```
2. Open **OrbStack** (05 installed it) once and let it install its command-line tools (`orb`, `orbctl`, `docker`, `kubectl` into `/usr/local/bin`; it asks for an admin password). Its machines come in step 4.
3. Link the VS Code CLI (and Zed's, if 06 installed Zed) and install the curated extensions:
   ```sh
   # code and zed CLI links, VS Code extensions
   ./install/08-vscode-extensions.sh
   ```

**On the photo machine only**, also run the photo apps script. It asks about Lightroom Classic and Photoshop, which install through Adobe Creative Cloud:
```sh
# Photo machine only: asks about each photo app and opens its download page
./install/09-install-photo-apps.sh
```

### 4. Restore the rest from the backup

Nothing comes back unasked: only what the manifest lists, and of that only what you pick. Quit Claude (the app and any `claude` session), iTerm2, Safari, VS Code, Obsidian, Zed, Viscosity and Insomnia, then from Terminal.app. Safari's settings sit in its sandbox, which macOS hides from a terminal without Full Disk Access: open Safari once and quit it, and turn Terminal on in System Settings → Privacy & Security → Full Disk Access first. Terminal's own settings are skipped while you run it there; restore them afterwards from iTerm2 with `homedir-restore --only '~/Library/Preferences/com.apple.Terminal.plist'`.

```sh
# The plan: each item, and whether it is new here, the same or different; changes nothing
./bin/homedir-restore
```

```sh
# Restore by group and by path
./bin/homedir-restore --only claude,apps,vault,projects,~/.config/zed/,~/.config/mise/config.toml
```

```sh
# Or item by item: restore, skip, diff, keep the backup's copy beside yours, a directory whole or file by file
./bin/homedir-restore --guided
```

- `--only` takes groups (`secrets work config claude apps vault projects personal`), paths in the backup (`~/x`, or a `~/BACKUP_FOLDER/home/x` path pasted from a listing; a directory or a file) and Claude Code MCP servers (`mcp:NAME`). `--guided` walks every group (skip `work` there until step 6), or the `--only` list; `vault`, `projects` and `personal` go whole. `--all` restores every group at once and `--dry-run` shows the plan for `--only` or `--all`.
- Your configs come back over the copies homedir made in step 2. Afterwards `homedir-sync` shows which differ from homedir's, and `--diff` how. From a Mac not set up from homedir (like the old Homebrew one), keep homedir's (`./install/03-link-configs.sh --reset zsh,git` puts them back, yours kept as `.bak`) and take over only what's personal: its `.zprofile` loads Homebrew and its `.zshrc` has no `mise activate`.
- A file in both places gets the backup's copy. The restore deletes nothing, never replaces a symlink (homedir's links stay) and leaves repos already in `~/projects` alone; the summary lists what it left. A directory leaves out the manifest items inside it, which come with their own group. An interrupted run resumes when you run it again.
- `secrets` and `work` get `go-rwx`. App and macOS preferences (iTerm2, Terminal, Safari, the keyboard shortcuts, the Dock with its hot corners, the input sources) go through `defaults import`. The shortcuts, the Dock, the desktop picture and screen saver, and the Quick Actions in `~/Library/Services` apply at once (the restore reloads them), the rest when you log out in step 5. iTerm2's, Terminal's and Safari's are skipped, and listed as failed, while that app runs, since it would write its own back over them. MCP servers are merged into `~/.claude.json` (the ClickHouse ones with `work`, the rest with `claude`), and after `claude` it checks that the hooks, status line and vault path its settings name exist.
- Then apply what came back: `mise install` for tools a restored `~/.config/mise/config.toml` adds, and `orb restart docker` if the backup had `~/.orbstack/config/docker.json`. Anything the backup missed: copy it from Time Machine.

Then set up OrbStack and its machines, after `mise install` so the shims skip any CLI your mise config puts on the host:

```sh
# OrbStack's memory limit and start-at-login, Docker's credsStore (ecr-login), the dev machine and ~/.local/bin shims
# for its infra CLIs (aws, tf, ansible-playbook, helm, ...), then the clickhouse machine, left stopped
./install/10-setup-orbstack.sh
```

After adding or removing a CA in `~/.config/ca-certificates/`, provision `dev` again: `orb -m dev bash -s < conf/orbstack/provision-dev.sh`.

### 5. Log out, then set the rest by hand

Log out and back in: it applies step 2's ⌘' shortcut and the shortcuts, Dock and input sources the restore imported. Then set by hand what the backup can't carry:

- **Key repeat and pointer speed:** System Settings → Keyboard (Key repeat rate fastest, Delay until repeat shortest) and → Mouse (Tracking speed).
- **Touch ID for sudo in iTerm2:** if sudo there still asks for the password, turn off iTerm2 → Settings → Advanced → "Allow sessions to survive logging out and back in".
- **Printers and scanners:** System Settings → Printers & Scanners → Add Printer lists AirPrint printers on the network; a multifunction printer brings its scanner along. They live in the system's CUPS setup, not your home, so the backup can't carry them.
- **Menu bar items** (System Settings → Control Center): which icons show (Wi-Fi, Sound, battery percentage) and the clock's date and weekday.
- **Logitech mouse buttons and scrolling:** come from Logi Options+'s own settings backup (step 3).
- **Contacts no account syncs:** once iCloud's and Google's contacts are in, choose Contacts → File → Import and pick `~/BACKUP_FOLDER/extra/contacts.vcf`. If it reports duplicates, keep the existing cards so only the missing ones are added. `extra/AddressBook/` is a raw copy of the old Contacts store, every account's cards included, for anything the vCard lacks. Never copy it into `~/Library`: it would clash with the live store.
- **Text replacements:** come back through iCloud. Shortcuts.app shortcuts do too, but only if its iCloud Sync is on (see [TODO.md](TODO.md)).

### 6. Add work, any time later

Steps 1–5 restore everything but the work group. To add it, quit Claude (the app and any `claude` session), Viscosity and Insomnia, link the backup folder as in step 2 and, from this checkout:

```sh
# Work zsh and git settings, the work SSH hosts (~/.ssh/config-work), AWS, kube, CAs, glab, Viscosity, Insomnia and
# the ClickHouse MCP servers
./bin/homedir-restore --only work

# The private Go tools ~/.zprofile-work lists, over SSH with your git config (1Password asks to approve the key);
# homedir-upgrade keeps them current from then on
./install/11-work-tools.sh

# The dev machine (step 4): link the work files into it and trust the work CAs
orb -m dev bash -s < conf/orbstack/provision-dev.sh

# Check the private modules: lists refs over SSH without prompting for credentials
git ls-remote https://github.com/orgname/<repo> HEAD
```

New shells pick up the work zsh settings. Your `~/.ssh/config` loads the work hosts with `Include config-work` after its own, behind `Match all` so the include applies to every host; without the file, ssh skips it.

## Saving Mac state before reinstall

On the old Mac, from this checkout:

1. Attach an **APFS (Encrypted)** external drive, create today's backup folder on it and link it:
   ```sh
   # Today's folder on the drive, e.g. reinstall.2026-11-22
   mkdir -p /Volumes/<Drive>/reinstall.$(date +%F)
   ln -sfn /Volumes/<Drive>/reinstall.$(date +%F) ~/BACKUP_FOLDER
   ```
2. Optional: copy the config changes you want to keep into homedir's `conf/`, so the new Mac starts from them. Commit them on a branch and get them to `main` (step 5):
   ```sh
   # See which configs differ from homedir's, and how
   ./bin/homedir-sync --diff
   # Or have Claude Code review all of them, seed ones included, and propose changes to conf/
   claude "Follow conf/review-configs.md"
   ```
3. Run the backup script. It copies everything [`conf/backup-manifest.txt`](conf/backup-manifest.txt) lists into `~/BACKUP_FOLDER/home/`, laid out like `~` (`~/projects` without `node_modules`/`.venv`/`.terraform`). It also saves to `extra/` the user-scope Claude Code MCP servers and a full copy of `~/.claude.json` (never restored whole; a project-local MCP server is only in there), and your contacts, which you import by hand (reinstall step 5): `contacts.vcf` with every card Contacts shows (the first time, macOS asks to let the terminal control Contacts) and, as a last resort, `AddressBook/`, a raw copy of the whole Contacts store with the cards of any account Contacts hides. It writes a git report of every repo and worktree, and puts its own copy of `homedir-restore` and the manifest next to them. To back up something new, add a line to the manifest in the group the restore should bring it back with. Safari's settings and the Contacts store need Full Disk Access for your terminal (System Settings → Privacy & Security); without it the backup lists them as failed.
   ```sh
   # Everything the manifest lists, work and personal (~/Documents, ~/Desktop, ~/Downloads) included;
   # --omit-work or --omit-personal leaves that group out
   ./bin/homedir-backup
   ```
4. Check the copy. Without options the restore only shows its plan, comparing what the backup holds with this Mac, so right after the backup every item should say `same`. One that doesn't was copied badly, unless you used it since (shell history, Claude Code). The plan can't see a file or item that never reached the backup, compares the vault, projects and personal groups only by size and time, and skips repos in `~/projects` and symlinks, which the restore leaves alone.
   ```sh
   # Compare the backup with this Mac; changes nothing
   ./bin/homedir-restore
   ```
5. Review `~/BACKUP_FOLDER/git-report/summary.txt` and push any branches you want in origin before wiping. Under each repo, `commits on no remote` lists the commits no remote branch had at your last fetch, a detached HEAD's included (the backup also names those repos as it runs). homedir's own changes must be on its default branch on GitHub, because reinstall step 2 clones that.
6. Leave the Time Machine backup untouched as an emergency fallback.

## Keeping the Mac lean

1. **One tool per category:** OrbStack only (no Rancher Desktop, Colima, Podman, or Lima alongside it); `mise` + `uv` only (no Brew, `nvm`, `pyenv`, `rbenv`, `tfenv`); Insomnia only (no Bruno, Postman, Scalar).
2. **Keep host `mise` lean:** heavy or rarely used infra CLIs live in the `dev` machine ([`conf/orbstack/provision-dev.sh`](conf/orbstack/provision-dev.sh)), which can be wiped and rebuilt.
3. **Periodic upgrades:** `homedir-upgrade` (`./install/04-bootstrap-host.sh --upgrade`) brings mise and its tools, the uv Pythons' patch releases, the ClickHouse client, the Go tools and the `claude` and `agy` CLIs to their newest versions, and reinstalls the private Go tools your `~/.zprofile-work` lists (`11`). Run `homedir-prune` afterwards.
4. **Periodic cleanup:** `homedir-prune` prunes `mise`, `uv` (skipped while something runs uv, as Claude Code's MCP servers do), Go build and test caches, Docker and old Claude Code CLI binaries, and lists the OrbStack and Lima machines with the disk each uses.
5. **Skip vendor updater daemons:** Adobe Creative Cloud, Canon EOS Webcam Utility, JetBrains Toolbox and WiFiman, unless actively needed.

## Rolling back to Lima

OrbStack is the current choice; Lima stays only as an emergency rollback. Quit and delete `OrbStack.app`, run `./install/90-optional-setup-lima.sh` and open a new shell. It installs Lima and a standalone Docker CLI, creates the `docker`, `clickhouse` and `dev` VMs from `conf/lima/_templates/`, links the same VM shims (`bin/dev` finds `limactl` by itself) and points `DOCKER_HOST` at the `docker` VM. Lima has no host `kubectl`: use `dev kubectl`.
