# nixos_config

My NixOS + Home Manager setup for the laptop **`loz_dell_nixos`** (user `lbesnard`).
It started as a copy of [ZaneyOS](https://gitlab.com/Zaney/zaneyos) (~v2.3, Feb 2025) and
has since diverged: it no longer tracks upstream, and it is on **NixOS 26.11** (stable) with a
few packages pulled from `nixos-unstable`.

## Fresh install (from the NixOS 26.11 graphical ISO)

For putting this config on a freshly wiped machine, the same Dell or a different one. The idea: install a plain NixOS with the ISO's
installer, then switch it over to this flake.

### 0. Before you wipe: back up your keys

Copy these somewhere off the laptop (USB stick, password manager):

- `/etc/ssh/ssh_host_ed25519_key` and `/etc/ssh/ssh_host_ed25519_key.pub` (needs `sudo`).
  agenix decrypts `secrets/*.age` with this key.
- `~/.ssh/` (your user key can also decrypt, and re-encrypt, the secrets).

Also push any uncommitted or unpushed work, in this repo and the dotfiles repos.

### 1. Install plain NixOS

Boot the [26.11 graphical ISO](https://releases.nixos.org/nixos/26.11/nixos-26.11.2683.1a164748c5d5/nixos-graphical-26.11.2683.1a164748c5d5-x86_64-linux.iso)
in UEFI mode and run the installer:

- username **`lbesnard`** (must match `username` in `flake.nix`), and set a password
- include a **swap** partition, **no disk encryption** (this config assumes none)
- allow unfree software; the desktop choice doesn't matter, this config brings Hyprland

Reboot into it and connect to the network.

### 2. Get this repo

```sh
nix-shell -p git --run 'git clone https://github.com/lbesnard/nixos_config.git ~/nixos_config'
```

The clone must be at `~/nixos_config`, the `fr` / `fu` aliases expect it there.

Do **not** run `install-zaneyos.sh`; it is an upstream leftover that clones ZaneyOS, not this repo.

### 3. Restore the host key

With the backup in the current directory:

```sh
sudo install -m 600 ssh_host_ed25519_key /etc/ssh/ssh_host_ed25519_key
sudo install -m 644 ssh_host_ed25519_key.pub /etc/ssh/ssh_host_ed25519_key.pub
```

No backup? Then, on a machine that has your user key: put the new `.pub` in `secrets/secrets.nix`
as `system`, run `agenix -r` in `secrets/` and commit. `random_secret.age` is encrypted to the old
host key only, so it can't be re-keyed without that key.

### 4. Build and reboot into it

**A different machine than the Dell** (or any new one): run the script. It asks for a name, GPU
and `stateVersion` (with sensible defaults), creates `hosts/<name>/` from the installer's hardware
config, adds it to `flake.nix`, and builds. Run it from the clone:

```sh
cd ~/nixos_config
./scripts/add-host.sh
```

Add `--help` to see the options (`--no-build` to only create the files, `-y` to skip the questions).
The Dell's webcam and sleep fixes are not copied, because they are specific to its model. Copy
them from `hosts/loz_dell_nixos/default.nix` if the machine needs them.

**The same Dell, reinstalled**: reuse its folder, only the disk details change. The committed
`hardware.nix` has the UUIDs of the old partitions and won't boot on new ones.

```sh
cp /etc/nixos/hardware-configuration.nix ~/nixos_config/hosts/loz_dell_nixos/hardware.nix
sudo env NIX_CONFIG='experimental-features = nix-command flakes' \
  nixos-rebuild boot --flake "path:$HOME/nixos_config#loz_dell_nixos"
```

Either way, then `sudo reboot`. The build uses `boot` rather than `switch`, so the display manager
and desktop aren't swapped out under you. The first build is long (darktable alone compiles for
~1 h). If it goes wrong, pick the previous generation in the boot menu to get the plain install back.

For the Dell, `system.stateVersion` and `home.stateVersion` are `25.05`, from the original install.
Never change them on an existing install.

### 5. After the first boot

- Clone `dotfiles` and `dotfiles_private` into `~/github_repos/`, then run `fr` so they get linked.
- Check Tailscale with `tailscale status`. The auth key in `secrets/tailscale_token.age` may have
  expired; if so, run `sudo tailscale up`.
- Commit and push the new files (`hardware.nix` for the Dell; the new `hosts/<name>/` and `flake.nix` for another machine).

## Multiple machines

Every machine is **the same system**. Shared config lives in `hosts/common/`, and a host folder
only holds what is specific to that hardware.

```
hosts/
├── common/              # identical on every machine
│   ├── config.nix       # packages, services, locale, Hyprland, ...
│   ├── home.nix
│   ├── users.nix
│   ├── variables.nix
│   └── ...              # tailscale, mounts, joplin, ...
└── loz_dell_nixos/      # only what is specific to the Dell
    ├── default.nix      # imports ../common + ipu6 webcam, i915 fix, intel drivers, stateVersion
    ├── home.nix         # imports ../common/home.nix + stateVersion
    └── hardware.nix     # from nixos-generate-config
```

Where does a setting go? If you'd want it on a brand new laptop from another brand, it's `common/`.
If it's about this GPU, webcam, disk or firmware, it's the host folder.

### Adding a machine

The quick way is `./scripts/add-host.sh` on the new machine (see Fresh install, step 4).
By hand, for a machine called `desktop`:

1. Install plain NixOS from the ISO and clone this repo to `~/nixos_config` (see Fresh install).
2. Create `hosts/desktop/` with three files:
   - `hardware.nix`: a copy of `/etc/nixos/hardware-configuration.nix`
   - `default.nix`:
     ```nix
     { ... }:
     {
       imports = [
         ../common/config.nix
         ./hardware.nix
       ];

       drivers.amdgpu.enable = true; # or drivers.intel / drivers.nvidia
       system.stateVersion = "26.11"; # the release it is first installed with
     }
     ```
   - `home.nix`:
     ```nix
     { ... }:
     {
       imports = [ ../common/home.nix ];
       home.stateVersion = "26.11";
     }
     ```
3. Add `"desktop"` to the `hosts` list in `flake.nix`. The folder name is also the hostname.
4. Add its `/etc/ssh/ssh_host_ed25519_key.pub` to `secrets/secrets.nix` and run `agenix -r` (on a
   machine that can already decrypt). Each machine keeps its own host key. `random_secret.age` can
   only be re-keyed with the Dell's host key.
5. `git add` the new files (a flake in a git repo ignores untracked files), then
   `sudo nixos-rebuild boot --flake .#desktop` and reboot.

### Day to day

- Change something shared in `hosts/common/`, commit and push. On the other machines: `git pull`, `fr`.
- `flake.lock` is shared too. Run `fu` on one machine, commit the lock, and only `fr` on the others,
  so they all run the same versions.

## Daily commands

| Alias | What it does |
|-------|--------------|
| `fr`  | **f**lake **r**ebuild: apply this repo to the machine (`nh os switch ...`) |
| `fu`  | **f**lake **u**pdate: same, but first updates `flake.lock` (newer packages) |
| `ncg` | **c**lean **g**arbage: delete old generations and free disk space |

They are defined in `hosts/common/home.nix` (the `.alias.nixos` file) and rely on `nh`.
Typical workflow: edit a file, run `fr`, and if it breaks, reboot and pick the previous generation in the boot menu.

Without the aliases:

```sh
sudo nixos-rebuild switch --flake ~/nixos_config#loz_dell_nixos   # apply
nixos-rebuild build --flake .#loz_dell_nixos                      # test-build only, changes nothing
nix flake update                                                  # bump flake.lock
```

## Crash course: Nix, flakes, Home Manager

- **NixOS**: the whole system (packages, services, users, drivers) is described in `.nix` files.
  You change the files and rebuild; you never `apt install` things by hand.
  Every rebuild creates a **generation**, so you can always roll back.
- **Nix language**: `.nix` files are mostly attribute sets (`{ name = value; }`) and functions
  (`{ pkgs, ... }: { ... }`). A file is usually a *module* that sets options.
  Search for packages at <https://search.nixos.org/packages> and for options at
  <https://search.nixos.org/options>.
- **Flake** (`flake.nix`): the entry point. It lists the **inputs** (where nixpkgs, Home Manager,
  Stylix, agenix come from) and the **outputs** (here, one system called `loz_dell_nixos`).
  `flake.lock` pins the exact version of every input so builds are reproducible. Updating the
  lock (`fu` / `nix flake update`) is how you get newer software.
- **Home Manager**: does the same job as NixOS but for the *user* (`~/.config/...`, shell, git,
  Hyprland, per-user packages). Here it is built into the system rebuild, so one `fr` applies both.
- **Two kinds of files**: *system* settings go in `config.nix` (and `users.nix`), *user* settings go in
  `home.nix`. If an option isn't found, it is probably in the other one.
- **`pkgs-unstable`**: a second package set (nixos-unstable) passed to modules for the few
  packages that need to be newer, e.g. `pkgs-unstable.tailscale`.

## How the flake wires things together

```
flake.nix
 ├─ mkHost <host>, once per name in `hosts`
 │   ├─ agenix, stylix, home-manager modules
 │   ├─ hosts/<host>/default.nix                      <- system: hardware-specific
 │   │   └─ hosts/common/config.nix                   <- system: shared
 │   └─ home-manager user lbesnard -> hosts/<host>/home.nix
 │       └─ hosts/common/home.nix                     <- user: shared
```

The list of hosts and the username are set in `flake.nix` (`hosts`, `username`); `host` and `username` are and passed to
every module, so files can use `${host}` and `${username}`.

## Layout

| Path | Purpose |
|------|---------|
| `flake.nix`, `flake.lock` | Inputs, the list of machines, pinned versions |
| `hosts/common/` | **Shared by every machine.** `config.nix` (system), `home.nix` (user), `users.nix` (user packages/groups), `mounts.nix` (on-demand NFS pictures mounts: `mount_beefunk_pics`, `mount_efunknuc_pics`), `variables.nix` (git identity, browser, terminal, keyboard layouts) |
| `hosts/common/*.nix` | Self-contained feature modules: `tailscale`, `kanata` (Space+Up/Down = PgUp/PgDn), `switch-frame-tap` (see its `.md`), `joplin`, `task-tui`, `zoomus` (currently disabled) |
| `hosts/loz_dell_nixos/` | The Dell, hardware-specific only: `default.nix`, `hardware.nix`, `home.nix` |
| `hosts/default/` | Leftover ZaneyOS template; **not used** by the build |
| `modules/` | Reusable system modules: GPU drivers (amd/intel/nvidia/prime), kernel patches, VM guest services, hardware clock. `apple-silicon-support` and `firmware` are for Asahi Macs and are not used by the Dell |
| `config/` | Program configs imported by `home.nix`: `hyprland.nix`, `waybar.nix`, `rofi/`, `swaync.nix`, `wlogout`, `zsh.nix`, `tmux.nix`, `neovim.nix` (+ `lazyvim/`), `keepmenu`, `ssh_clients.nix`, `fastfetch`, `wallpapers/` |
| `scripts/` | Small helper scripts packaged as Nix (wallpaper setter, screenshots, rofi launcher, keybinding viewer, ...). Added to the user's packages in `home.nix` |
| `secrets/` | Encrypted secrets (agenix `.age` files) and who can decrypt them |

## Dotfiles

Most dotfiles are **not** managed by Nix. They live in separate repos cloned at
`~/github_repos/dotfiles` (public) and `~/github_repos/dotfiles_private`, and are symlinked with
[dotbot](https://github.com/anishathalye/dotbot), the same way on every machine.
`config/dotfiles.nix` runs dotbot on each rebuild (a Home Manager *activation script*) and skips the
files NixOS owns itself: `~/.bashrc`, `~/.config/gh`, `~/.aws`.

Rule of thumb: Hyprland, Waybar, rofi, zsh, tmux and neovim are configured here via Nix (`config/`);
other apps (e.g. alacritty) come from the dotfiles repo.

## Secrets (agenix)

Secrets (AWS credentials, Tailscale token) are stored encrypted in `secrets/*.age` and decrypted at
boot with the machine's SSH key. Which keys can read each secret is listed in `secrets/secrets.nix`.

```sh
cd secrets && agenix -e aws_cred.age   # edit a secret
```

## Hyprland

- Main modifier is `SUPER`. Settings and binds are in `config/hyprland.nix`.
- `SUPER+SHIFT+R` toggles keyboard layout (`us,fr,no`, see `variables.nix`).
- Clicking the bindings icon (󱕴) in Waybar shows the full list of keybindings (`list-hypr-bindings`).
- Wallpapers are in `config/wallpapers/` (trimmed from upstream) and set by `swww`.

## Common tasks

- **Add a system package**: `environment.systemPackages` in `hosts/common/config.nix`, then `fr`.
- **Add a user package**: `users.nix` or `home.packages` in `home.nix`, then `fr`.
- **Add a new feature file**: create `hosts/common/foo.nix`, add `./foo.nix` to `imports` in `config.nix`.
- **Update everything**: `fu`.
- **Something broke after an update**: reboot, choose the previous generation in the boot menu, then `git checkout flake.lock`.
- **Disk full**: `ncg`.

## Updating darktable (pinned on purpose)

darktable is built with AI support (`withAi = true`, `hosts/common/config.nix`). That variant is
**not in the binary cache**, so it compiles locally (~1 h). To keep `fu` fast, it comes from its own
flake input, `nixpkgs-darktable` in `flake.nix`, pinned to a fixed nixpkgs **commit hash**. `fu` /
`nix flake update` never changes it. Other unstable packages (digikam, tailscale, ...) use
`nixpkgs-unstable` and update normally.

To upgrade darktable manually:

1. See which version is in nixpkgs-unstable now, and get the latest commit hash:
   ```sh
   git ls-remote https://github.com/NixOS/nixpkgs nixos-unstable      # first column = commit hash
   nix eval --raw github:nixos/nixpkgs/<hash>#darktable.version        # check the darktable version at that commit
   ```
   Pick a commit whose darktable version is the one you want (`nixos-unstable` only moves after its tests
   pass, so its latest commit is a safe choice). The version currently pinned is
   `nix eval --raw github:nixos/nixpkgs/31ecbaca1bdefa45dffc409f0250bd8039ea0010#darktable.version`
   (use the hash currently in `flake.nix`).
2. Put the hash in the URL of `nixpkgs-darktable` in `flake.nix`:
   ```nix
   nixpkgs-darktable.url = "github:nixos/nixpkgs/<new-hash>";
   ```
3. Refresh the lock for that input only, then rebuild (expect ~1 h of compiling once):
   ```sh
   nix flake lock
   fr
   ```
4. If it fails, `git checkout flake.nix flake.lock` goes back to the previous pin (already built, so instant).

Don't want AI? Use `pkgs-unstable.darktable` in `users.nix` (cached, no compile) and delete the
`nixpkgs-darktable` input, the `pkgs-darktable` line in `flake.nix` and the `pkgs-darktable` argument in `users.nix`.

## Relationship to ZaneyOS

Upstream is far ahead (v2.6.x: Noctalia shell, `zcli`, nixvim, multi-profile flake) and the layouts no
longer match, so merging is impractical. Treat it as a reference only: check its `CHANGELOG.md` when
something breaks after an update, and copy individual fixes by hand.
