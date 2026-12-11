{ config, osConfig, pkgs, lib, ... }:

let
  # Homebrew's prefix as nix-darwin knows it (/opt/homebrew on Apple Silicon).
  brewPrefix = osConfig.homebrew.prefix;

  # Neovim for vscode-neovim only, with its plugins built in (versions are
  # pinned by flake.lock). The terminal `nvim` (EDITOR) stays plain.
  # wrapRc = false keeps the wrapper from passing its own generated config,
  # so vscode-neovim's init.lua still loads.
  vscodeNeovim = pkgs.wrapNeovimUnstable pkgs.neovim-unwrapped {
    plugins = [ pkgs.vimPlugins.nvim-surround ];
    wrapRc = false;
  };

  # Mirrors Google calendars into ~/org/calendars/ for the Emacs agenda.
  # The script is ./org-cal-sync.sh; its launchd agent is further down.
  orgCalSync = pkgs.writeShellApplication {
    name = "org-cal-sync";
    runtimeInputs = [ pkgs.curl pkgs.ical2orgpy pkgs.coreutils ];
    text = builtins.readFile ./org-cal-sync.sh;
  };
in
{
  # Set once, on first install. Like system.stateVersion, don't bump it
  # casually: it keeps defaults stable, it doesn't pick the version.
  home.stateVersion = "26.11";

  # direnv loads .envrc files per directory; nix-direnv makes `use flake`
  # fast and keeps dev-shell dependencies from being garbage-collected.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    config.global.hide_env_diff = true;
  };

  # ---------------------------------------------------------------------------
  # CLI tools with home-manager modules. Each one installs the tool and adds
  # its shell setup to fish (and any other shell home-manager manages).
  # ---------------------------------------------------------------------------
  # Prompt. `settings` is written out as ~/.config/starship.toml.
  programs.starship = {
    enable = true;
    settings = {
      nodejs.disabled = true;
    };
  };

  # `--cmd cd` makes zoxide define `cd` (and `cdi`) itself, with completion,
  # instead of `z` plus an alias.
  programs.zoxide = {
    enable = true;
    options = [ "--cmd cd" ];
  };

  programs.fzf = {
    enable = true;                   # Ctrl-R history, Ctrl-T files, Alt-C dirs
    defaultOptions = [ "--layout=reverse" "--cycle" "--height=40%" ];
    colors = {                       # gruvbox
      bg = "#32302f";     "bg+" = "#3c3836";
      fg = "#ebdbb2";     "fg+" = "#ebdbb2";
      hl = "#928374";     "hl+" = "#fb4934";
      header = "#928374"; info = "#8ec07c";
      prompt = "#fb4934"; pointer = "#fb4934";
      marker = "#fb4934"; spinner = "#fb4934";
    };
  };

  programs.eza.enable = true;        # also adds ll, la, lt, lla aliases

  programs.bat = {
    enable = true;
    config = { theme = "gruvbox-dark"; style = "plain"; };
  };

  # Terminal. No extraConfig yet, so it writes a minimal wezterm.lua.
  programs.wezterm.enable = true;

  programs.vivid = {
    enable = true;
    activeTheme = "gruvbox-dark-hard"; # sets LS_COLORS
  };

  programs.emacs = {
    enable = true;
    package = pkgs.emacs;
    extraPackages = epkgs: [
      epkgs.treesit-grammars.with-all-grammars
      # Terminal. Nix builds ghostel's native module from source (it needs
      # Zig 0.16 exactly), pinned with the Lisp by flake.lock.
      epkgs.ghostel
      epkgs.evil-ghostel
    ];
  };


  # ---------------------------------------------------------------------------
  # git (writes ~/.config/git/config and ~/.config/git/ignore)
  # ---------------------------------------------------------------------------
  programs.git = {
    enable = true;
    settings = {
      user.name = "Sean Wall";
      user.email = "sean@wall.ninja";
      init.defaultBranch = "main";
      merge.conflictStyle = "zdiff3";
    };
    ignores = [ "**/.claude/settings.local.json" ];
    # Per-machine overrides that stay out of this repo (e.g. the work email
    # on the work laptop). Read after the settings above, so it wins; git
    # skips it silently on machines that don't have it.
    includes = [ { path = "~/.config/git/local"; } ];
  };

  # ---------------------------------------------------------------------------
  # ssh (writes ~/.ssh/config)
  # ---------------------------------------------------------------------------
  # enableDefaultConfig = false drops home-manager's old built-in defaults
  # (it warns that they're going away); openssh's own defaults apply instead.
  # The "*" block is always written last, after the specific hosts.
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "pve proxmox".User = "root";
      # Unlock keys with the passphrase saved by `ssh-add --apple-use-keychain`
      # and load them into the agent on first use, so nothing needs
      # re-adding after a reboot.
      "*" = {
        # UseKeychain is Apple's own patch to OpenSSH; without this, any other
        # ssh (e.g. Nix's openssh) rejects the whole file.
        IgnoreUnknown = "UseKeychain";
        UseKeychain = "yes";
        AddKeysToAgent = "yes";
      };
    };
  };

  # ---------------------------------------------------------------------------
  # Plain CLI tools (no config or shell setup needed)
  # ---------------------------------------------------------------------------
  home.packages = with pkgs; [
    # files and search
    fd
    ripgrep
    yazi

    # editor: EDITOR, and the binary behind vscode-neovim. Deliberately no
    # ~/.config/nvim, so it's a plain package rather than programs.neovim.
    neovim

    # git and GitHub
    gh
    gitu

    # Rust. rustup and its proxies (cargo, rustc, rust-analyzer...) come from
    # Nix; the toolchains themselves still live in ~/.rustup and are managed
    # with rustup commands. Projects pin theirs with per-project flakes.
    # rust-analyzer is a rustup component, not a package here: the rustup
    # package ships a rust-analyzer proxy that would collide with it.
    bacon
    rustup

    # AI: Claude Code's ACP adapter, which Emacs's agent-shell talks to.
    # Claude Code itself is the Homebrew cask on the personal Mac
    # (darwin-personal.nix) and Toolbox on the work laptop; this drives it.
    claude-agent-acp
    # Reads an image off the macOS clipboard; agent-shell uses it to paste
    # images into the prompt (Cmd-V / agent-shell-send-clipboard-image).
    pngpaste

    # other languages and tools
    pandoc   # document converter (org <-> markdown, docx, html, ...)
    uv       # python3 itself is in home-personal.nix (not on the work laptop)
    zig

    # containers (VMs via `podman machine`)
    podman

    # terminal
    herdr
    tuios

    # calendar sync (defined at the top; run it by hand to sync right away)
    orgCalSync
  ];

  # ---------------------------------------------------------------------------
  # Background jobs
  # ---------------------------------------------------------------------------
  # Google Calendar -> ~/org/calendars/*.org, every 30 min and at login.
  # Feed URLs: ~/.config/org-cal-sync/calendars ("name URL" per line). They
  # stay out of this repo: they're secret and the Nix store is world-readable.
  # Same script on both platforms; only the scheduler differs.

  # macOS: launchd agent. Log: ~/Library/Logs/org-cal-sync.log
  launchd.agents.org-cal-sync = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [ (lib.getExe orgCalSync) ];
      StartInterval = 1800;
      RunAtLoad = true;
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/org-cal-sync.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/org-cal-sync.log";
    };
  };

  # Linux: systemd user service + timer. Log: journalctl --user -u org-cal-sync
  # Persistent = true catches up on a run missed while the machine was off.
  systemd.user.services.org-cal-sync = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.Description = "Mirror Google calendars into ~/org/calendars";
    Service = {
      Type = "oneshot";
      ExecStart = lib.getExe orgCalSync;
    };
  };
  systemd.user.timers.org-cal-sync = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.Description = "Sync Google calendars every 30 minutes";
    Timer = {
      OnBootSec = "2m";
      OnUnitActiveSec = "30m";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };

  # ---------------------------------------------------------------------------
  # Dotfiles kept as files in this repo
  # ---------------------------------------------------------------------------
  # vscode-neovim's config (VS Code's settings.json points at this path).
  # mkOutOfStoreSymlink links to the repo checkout instead of a store copy,
  # so edits to init.lua apply immediately, without a rebuild. Plugins come
  # from vscodeNeovim (top of this file), not a plugin manager.
  xdg.configFile."vscode-neovim-config/init.lua".source =
    config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/.dotfiles/vscode-neovim-config/init.lua";

  # Emacs config (package itself: programs.emacs above). Only the hand-written
  # files are linked, so ~/.config/emacs stays a real directory holding
  # packages (elpa/), the native-comp cache and session state (history,
  # recentf, ...), none of which reach the repo. Out-of-store links, so edits
  # apply on restart and Customize can still write custom.el.
  xdg.configFile."emacs/early-init.el".source =
    config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/.dotfiles/emacs/early-init.el";
  xdg.configFile."emacs/init.el".source =
    config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/.dotfiles/emacs/init.el";
  xdg.configFile."emacs/custom.el".source =
    config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/.dotfiles/emacs/custom.el";

  # rift (tiling WM, macOS only; launchd agent in window-management.nix).
  # Out-of-store link so edits are picked up by rift's config watcher.
  xdg.configFile."rift/config.toml" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    source = config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/.dotfiles/rift/config.toml";
  };

  # VS Code settings for vscode-neovim. VS Code itself is the Homebrew cask
  # (package = null). mutableUserSettings merges these keys into the
  # existing settings.json on every switch (these win on conflict) instead
  # of replacing it with a read-only store link, so VS Code can still save
  # its own settings. The nvim path follows the Nix package (vscodeNeovim),
  # so it can't go stale the way /opt/homebrew/bin/nvim did.
  programs.vscode = {
    enable = true;
    package = null;
    profiles.default = {
      mutableUserSettings = true;
      userSettings = {
        "vscode-neovim.neovimExecutablePaths.darwin" = lib.getExe vscodeNeovim;
        "vscode-neovim.neovimInitVimPaths.darwin" =
          "${config.xdg.configHome}/vscode-neovim-config/init.lua";
        # Todo Tree looks for the ripgrep bundled inside VS Code, which newer
        # releases moved (now @vscode/ripgrep-universal), so it fails to find
        # one. Point it at the Nix ripgrep instead.
        "todo-tree.ripgrep.ripgrep" = lib.getExe pkgs.ripgrep;
      };
    };
  };

  # ---------------------------------------------------------------------------
  # Shell environment (used by every shell home-manager manages)
  # ---------------------------------------------------------------------------
  # Prepended to PATH in this order. ~/.cargo/bin holds `cargo install`
  # tools only; rustup itself comes from home.packages.
  home.sessionPath = [
    "$HOME/.cargo/bin"
    "$HOME/.local/bin"
    "$HOME/.opencode/bin"
  ];

  home.sessionVariables = {
    EDITOR = "nvim";
    COLORTERM = "truecolor";
    LANG = "en_US.UTF-8";
  };

  # ---------------------------------------------------------------------------
  # fish (the binary and login shell come from nix-darwin; this is the config)
  # ---------------------------------------------------------------------------
  programs.fish = {
    enable = true;

    # Every fish shell, interactive or not. What `brew shellenv` sets, except
    # PATH is appended rather than prepended, so a Nix copy of a tool wins
    # over a Homebrew copy of the same tool. Man pages need nothing: macOS
    # man finds share/man from the bin directories on PATH.
    # macOS only: brewPrefix comes from nix-darwin, which Linux doesn't have.
    shellInit = lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      set -gx HOMEBREW_PREFIX ${brewPrefix}
      set -gx HOMEBREW_CELLAR ${brewPrefix}/Cellar
      set -gx HOMEBREW_REPOSITORY ${brewPrefix}
      fish_add_path --global --append --path ${brewPrefix}/bin ${brewPrefix}/sbin
    '';

    shellAliases = {
      vi = "nvim";
      cat = "bat";
    };

    interactiveShellInit = ''
      set -g fish_greeting   # no greeting
    '' + lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''

      # Completions shipped by Homebrew formulae (brew's own, among others).
      set -a fish_complete_path ${brewPrefix}/share/fish/vendor_completions.d
    '';
  };
}
