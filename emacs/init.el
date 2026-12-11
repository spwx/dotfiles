;;; init.el --- main config -*- lexical-binding: t; -*-

;;;; Package sources
;; GNU ELPA and NonGNU ELPA are configured by default; MELPA has most
;; everything else (evil, magit, ...).
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
;; Installed by Nix (home.nix). MELPA's date versions look newer, so
;; package-upgrade-all would install copies without the native module.
;; "nix" isn't a real archive, so package.el never finds an upgrade.
(setq package-pinned-packages '((ghostel . "nix")
                                (evil-ghostel . "nix")))

;; use-package is built in (since 29). With this, every (use-package foo)
;; installs foo if it's missing.
(setq use-package-always-ensure t)

;; Keep Customize's generated code out of this file.
(setq custom-file (locate-user-emacs-file "custom.el"))
(load custom-file 'noerror)

;; init.el and friends are symlinks into ~/.dotfiles (see nix/home.nix).
;; Open the real file so VC/magit see the repo, without asking each time.
(setq vc-follow-symlinks t)

;;;; Environment
(use-package exec-path-from-shell
  :if (memq window-system '(mac ns))   ; only needed for the GUI app
  :config
  (exec-path-from-shell-initialize))

;; Enabled from `after-init-hook', i.e. after every other global mode.
;; Hooks added last run first, so envrc sets up each buffer's environment
;; before other modes (like eglot) look for programs.
(use-package envrc
  :hook (after-init . envrc-global-mode))

;;;; Built-in behaviour
(use-package emacs
  :ensure nil                      ; built in, nothing to install
  :custom
  (ring-bell-function #'ignore)
  (make-backup-files nil)          ; no foo.txt~ files
  (create-lockfiles nil)           ; no .#foo.txt files
  (remote-file-name-inhibit-auto-save t) ; no #foo.txt# auto-saves for TRAMP files
  (use-short-answers t)            ; y/n instead of yes/no
  (tab-always-indent 'complete)    ; TAB indents, or completes if already indented
  (column-number-indicator-zero-based nil) ; columns start at 1, not zero
  (read-process-output-max (* 1024 1024)) ; read 1MB at a time from LSP servers
  (recentf-max-saved-items 200)    ; remember up to 200 recent files
  (help-window-select t)           ; jump into *Help* when it opens
  (global-auto-revert-non-file-buffers t) ; also refresh dired etc.
  (treesit-font-lock-level 4)      ; richest tree-sitter highlighting
  :config
  (global-auto-revert-mode)        ; reload buffers when files change on disk
  (column-number-mode)
  (global-hl-line-mode)            ; highlight the cursor's line
  (which-key-mode)
  ;; Name the SPC groups in which-key's popup instead of "+prefix", and
  ;; give custom commands a short name instead of "my/...".
  ;; SPC triggers evil's leader map, so the typed keys really are "SPC p" etc.
  (which-key-add-key-based-replacements
    "SPC a" "agent"
    "SPC c" "code"                       ; only where eglot is running
    "SPC f" "file"
    "SPC g" "git"
    "SPC o" "org"
    "SPC p" "project"
    "SPC q" "quit"
    "SPC s" "search buffer"              ; project: SPC p s, org: SPC o s
    "SPC t" "terminal"                   ; show/hide; SPC u SPC t: new one
    "SPC w" "window")
  (savehist-mode)                  ; remember minibuffer history
  (recentf-mode)                   ; remember recently opened files
  (save-place-mode)                ; reopen files where you left off
  (electric-pair-mode)             ; auto-close brackets; RET between {} opens a line
  ;; Code folding: hideshow finds the blocks, evil's z keys (za, zc, zo, zM, zR) drive it.
  (add-hook 'prog-mode-hook #'hs-minor-mode)
  ;; Tab toggles a fold (like za), only where hideshow is on. Binding <tab>
  ;; rather than TAB keeps C-i free for evil-jump-forward in the GUI.
  (with-eval-after-load 'hideshow
    (evil-define-key 'normal hs-minor-mode-map (kbd "<tab>") #'evil-toggle-fold))

  ;; Jump into the *eldoc* buffer when it opens (*Help* is handled by
  ;; `help-window-select' above).
  (add-to-list 'display-buffer-alist
    '("\\*eldoc\\*"
      (display-buffer-reuse-window display-buffer-pop-up-window)
      (body-function . select-window))))

;;;; Appearance
(set-face-attribute 'default nil :family "VictorMono NF" :height 160)
(set-face-attribute 'fixed-pitch nil :family "VictorMono NF")

(use-package ef-themes
  :config
  (load-theme 'ef-maris-dark :no-confirm))

(use-package doom-modeline
  :init
  (doom-modeline-mode 1))

;;;; Evil
(use-package evil
  :init
  ;; These must be set BEFORE evil loads, so they go in :init.
  (setq evil-want-keybinding nil      ; leave other modes to evil-collection
        evil-want-C-u-scroll t        ; C-u scrolls up, as in Vim
        evil-want-Y-yank-to-eol t     ; Y behaves like y$
        evil-undo-system 'undo-redo   ; Emacs's own linear undo/redo (C-r)
        ;; Where lines wrap (`visual-line-mode', e.g. the agent viewport),
        ;; j/k/0/$ and line operators like dd act on screen lines, not on
        ;; a whole paragraph that's one long line in the buffer.
        evil-respect-visual-line-mode t)
  :config
  (evil-mode 1)

  ;; SPC u stacks like C-u: SPC u SPC u = C-u C-u. Plain `universal-argument'
  ;; always resets to C-u; only a literal C-u straight after it multiplies.
  (defun my/universal-argument (arg)
    "Like `universal-argument', but repeating it multiplies the argument by 4."
    (interactive "P")
    (if (consp arg)
        (universal-argument-more arg)
      (universal-argument)))

  ;; Leader key: SPC in normal, visual and motion (help buffers etc.) states.
  (evil-set-leader '(normal visual motion) (kbd "SPC"))
  (evil-define-key '(normal visual motion) 'global
    (kbd "<leader>x")  #'execute-extended-command ; SPC x = M-x
    (kbd "<leader>:")  #'eval-expression          ; SPC : = M-: (evaluate Lisp)
    (kbd "<leader>u")  #'my/universal-argument    ; SPC u = C-u (C-u scrolls)
    (kbd "<leader>w")  evil-window-map            ; SPC w = C-w (window commands)
    (kbd "<leader>ff") #'find-file
    (kbd "<leader>fs") #'save-buffer              ; SPC f s = save file
    (kbd "<leader>k")  #'kill-current-buffer      ; SPC k = close this buffer
    (kbd "<leader>`")  #'evil-switch-to-windows-last-buffer ; toggle with previous buffer
    (kbd "<leader>qq") #'save-buffers-kill-emacs  ; SPC q q = quit Emacs
    ;; Restarts keep the old load path, so after a home-manager switch
    ;; that changes Emacs packages, quit (SPC q q) and relaunch instead.
    (kbd "<leader>qr") #'restart-emacs))          ; SPC q r = restart

(use-package project
  :ensure nil                      ; built in, nothing to install
  ;; Unlike the other commands below, it isn't autoloaded upstream, so
  ;; SPC p a would fail until something else had loaded project.el.
  :commands project-remember-projects-under
  :custom
  (project-kill-buffers-display-buffer-list t) ; SPC p k lists what it will close
  ;; SPC p p, pick a project, then one key. Each matches the key you'd
  ;; use inside the project: f = SPC p f, s = SPC p s, m = SPC g g, and a /
  ;; t open an agent / terminal at its root (like SPC a t / SPC t). These
  ;; all honour `project-current-directory-override', which is how they
  ;; know the project you picked without visiting a file there.
  (project-switch-commands
   '((project-find-file "Find file" ?f)
     (my/consult-ripgrep-project "Search" ?s)
     (magit-project-status "Magit" ?m)
     (agent-shell "Agent" ?a)
     (ghostel-project "Terminal" ?t)))
  :init
  (evil-define-key '(normal visual motion) 'global
    (kbd "<leader>pp") #'project-switch-project
    ;; Outside a project, asks which project first (as SPC p s does).
    (kbd "<leader>pf") #'project-find-file        ; open a file in the project
    (kbd "<leader>pk") #'project-kill-buffers     ; close all of the project's buffers
    (kbd "<leader>pc") #'project-compile          ; build/test command at the root
    (kbd "<leader>pD") #'project-dired            ; the root in dired
    ;; Pick a dir; it and any projects directly inside it get added to
    ;; the SPC p p list. SPC u SPC p a searches all the way down. Only
    ;; version-controlled dirs count (git init a plain folder first).
    (kbd "<leader>pa") #'project-remember-projects-under
    (kbd "<leader>pd") #'project-forget-project)) ; drop one from the list

(use-package evil-collection
  :after evil
  :config
  ;; evil-org handles the agenda; drop evil-collection's version so they
  ;; don't fight over the same keymap.
  (setq evil-collection-mode-list (remove 'org-agenda evil-collection-mode-list))
  (evil-collection-init))

(use-package evil-commentary
  :after evil
  :config
  (evil-commentary-mode))

(use-package evil-surround
  :after evil
  :config
  (global-evil-surround-mode))

(use-package expreg
  :bind (("M-o" . expreg-expand)
         ("M-i" . expreg-contract)))

;;;; Minibuffer completion
(use-package vertico
  :init (vertico-mode))

(use-package orderless
  :custom
  (completion-styles '(orderless basic))
  ;; For files, keep partial-completion so ~/.c/em expands to ~/.config/emacs
  (completion-category-overrides '((file (styles partial-completion)))))

(use-package marginalia
  :init (marginalia-mode))

(use-package consult
  :custom
  ;; Show go-to-definition / find-references results in Vertico, with preview.
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref)
  :init
  (evil-define-key '(normal visual motion) 'global
    ;; Buffers, recent files (f SPC to narrow), project items (p SPC) ...
    (kbd "<leader>SPC") #'consult-buffer      ; SPC SPC
    (kbd "<leader>sl")  #'consult-line        ; search lines in this buffer
    (kbd "<leader>si")  #'consult-imenu       ; jump to a function/definition
    (kbd "<leader>ps")  #'my/consult-ripgrep-project ; ripgrep this project
    (kbd "<leader>pb")  #'consult-project-buffer) ; this project's buffers, with preview
  ;; SPC p s: ripgrep from the project root. Outside a project, ask which
  ;; project first, like SPC p f ("... (choose a dir)" in that prompt
  ;; searches any directory).
  (defun my/consult-ripgrep-project ()
    "Search the current project with ripgrep; prompt for a project if none."
    (interactive)
    (consult-ripgrep (project-root (project-current t))))
  ;; SPC a b: pick an agent-shell session (any project, most recent
  ;; first) in consult-buffer's UI, with live preview. A consult "source"
  ;; describes one group of candidates; this one is used only here, not
  ;; added to plain consult-buffer. When viewports are preferred, an item
  ;; opens the session's viewport (if it has one), the same way
  ;; `agent-shell-switch-buffer' does.
  (defconst my/consult-source-agent-shell
    `( :name     "Agent"
       :category buffer
       :face     consult-buffer
       :history  buffer-name-history
       :state    ,#'consult--buffer-state          ; live preview
       :items
       ,(lambda ()
          (mapcar (lambda (shell)
                    (consult--buffer-pair
                     (or (and agent-shell-prefer-viewport-interaction
                              (agent-shell-viewport--buffer
                               :shell-buffer shell :existing-only t))
                         shell)))
                  (agent-shell-buffers))))
    "consult source listing agent-shell sessions.")
  (defun my/consult-agent-shell-buffer ()
    "Switch to an agent-shell session, with preview."
    (interactive)
    (require 'agent-shell)                 ; SPC a b may be the first agent key
    (consult-buffer '(my/consult-source-agent-shell))))

;;;; In-buffer completion
(use-package corfu
  :custom
  (corfu-auto t)          ; pop up on its own, without pressing a key
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 2)   ; after 2 characters
  (corfu-popupinfo-delay '(0.5 . 0.2))
  :init
  (global-corfu-mode)
  (corfu-popupinfo-mode))

;;;; Embark (right-click)
(use-package embark
  :bind ("C-." . embark-act)          ; global: works in the minibuffer and insert state
  :init
  (evil-define-key '(normal visual motion) 'global
    (kbd "C-.") #'embark-act)
  :custom
  ;; Show the action list in Vertico instead of a keymap popup.
  ;; With an empty prompt, single-key bindings (e.g. "G") still fire directly.
  (embark-prompter #'embark-completing-read-prompter)
  ;; Drop the keymap popup (redundant with Vertico); keep target highlighting.
  (embark-indicators '(embark-minimal-indicator
                       embark-highlight-indicator
                       embark-isearch-highlight-indicator))
  :config
  (defun my/google-search (term)
    "Search Google for TERM."
    (interactive "sSearch: ")
    (browse-url (concat "https://www.google.com/search?q="
                        (url-hexify-string term))))
  ;; `general' actions are offered for every target type.
  (keymap-set embark-general-map "G" #'my/google-search))

;; Glue between embark and consult; makes `export' work on search results.
;; :after keeps it (and embark) from loading until both are needed.
(use-package embark-consult
  :after (embark consult))

;; Edit search results, then write the changes back to the files.
;; SPC p s, C-. then E (export) gives a grep buffer of the matches. In it:
;; i starts editing (evil-collection), ZZ or :w applies the edits, ZQ
;; throws them all away. Emacs 31's built-in grep-edit-mode does similar,
;; but changes files as you type and can't cancel.
(use-package wgrep
  :defer t                               ; its autoloads hook it into grep buffers
  :custom
  (wgrep-auto-save-buffer t))            ; save the changed files on ZZ / :w

;;;; Git
(use-package magit
  :init
  ;; In :init so the key exists before magit loads (pressing it loads magit).
  (evil-define-key '(normal visual motion) 'global
    (kbd "<leader>gg") #'magit-status))   ; SPC g g = git status

;; Changed/added/deleted line markers in the fringe.
(use-package diff-hl
  :hook ((after-init . global-diff-hl-mode)
         ;; Refresh the markers after magit commits, stages, etc.
         (magit-pre-refresh . diff-hl-magit-pre-refresh)
         (magit-post-refresh . diff-hl-magit-post-refresh))
  :config
  (diff-hl-flydiff-mode)                 ; update markers as you type, not just on save
  (evil-define-key '(normal visual motion) 'global
    (kbd "]h")         #'diff-hl-next-hunk
    (kbd "[h")         #'diff-hl-previous-hunk
    (kbd "<leader>gr") #'diff-hl-revert-hunk         ; discard the change at point
    (kbd "<leader>gs") #'diff-hl-stage-current-hunk  ; stage just this hunk
    (kbd "<leader>gp") #'diff-hl-show-hunk)          ; popup showing the old text

  ;; Thin bar instead of a full-width block.
  ;; [224] = #b11100000: 3 pixels lit out of the fringe's 8, repeated down the line.
  (define-fringe-bitmap 'my/diff-hl-thin [224] nil nil '(center repeated))
  (setq diff-hl-fringe-bmp-function
        (lambda (type _pos)
          (if (eq type 'delete)
              'diff-hl-bmp-delete     ; keep the small triangle for deleted lines
            'my/diff-hl-thin)))
  ;; The theme colours these faces by background only, but a fringe bitmap's
  ;; lit pixels use the foreground. Move the colour over so only the bar is
  ;; coloured and the rest of the fringe stays the normal background.
  ;; Redone after every theme load (`enable-theme-functions'), so the bars
  ;; follow the new theme. The previous run's overrides would hide the new
  ;; theme's colour, so clear them and recompute the face from the theme
  ;; before reading its background.
  (defun my/diff-hl-thin-faces (&rest _)
    "Colour diff-hl's fringe bars by foreground instead of background."
    (dolist (face '(diff-hl-insert diff-hl-delete diff-hl-change))
      (set-face-attribute face nil :foreground 'unspecified :background 'unspecified)
      (dolist (frame (frame-list)) (face-spec-recalc face frame))
      (set-face-foreground face (face-background face nil t))
      (set-face-background face 'unspecified)))
  (my/diff-hl-thin-faces)
  (add-hook 'enable-theme-functions #'my/diff-hl-thin-faces))

;;;; AI agents
;; agent-shell: chat with coding agents (Claude Code, Codex, Gemini, ...) in
;; a normal Emacs buffer. It talks to each agent over ACP (Agent Client
;; Protocol), so Claude Code needs its ACP adapter on PATH: the
;; claude-agent-acp package in nix/home.nix.
(use-package agent-shell
  ;; Not autoloaded by agent-shell; listing it here makes use-package
  ;; autoload it, so pressing its key loads the package.
  :commands agent-shell-send-region
  :init
  ;; In :init so the keys exist before agent-shell loads (pressing one loads it).
  (evil-define-key '(normal visual motion) 'global
    (kbd "<leader>ab") #'my/consult-agent-shell-buffer        ; switch session (any project), with preview
    ;; Selected region into this project's shell.
    (kbd "<leader>as") #'agent-shell-send-region
    ;; Both built in. SPC a a starts a new agent in this directory's
    ;; project (or here, outside one). SPC a t shows/hides the agent for
    ;; this project, or the most recent one; it errors if there are none.
    (kbd "<leader>aa") #'agent-shell-new-shell
    ;; Like Claude Code's /clear: replace this session with a fresh one.
    ;; Works in the shell and both viewport modes. (Sending a bare `clear'
    ;; only clears the shell buffer's text; the agent keeps its context.)
    (kbd "<leader>ac") #'agent-shell-restart
    (kbd "<leader>at") #'agent-shell-toggle)
  (with-eval-after-load 'project
    ;; SPC p k: also close the viewport buffers. They're plain text
    ;; buffers with no file, so the default rules skip them. (The agent's
    ;; shell buffer is a comint buffer, which the defaults already close.)
    (add-to-list 'project-kill-buffer-conditions
                 '(derived-mode . agent-shell-viewport-view-mode) t)
    (add-to-list 'project-kill-buffer-conditions
                 '(derived-mode . agent-shell-viewport-edit-mode) t))
  :custom
  ;; New agents (SPC a a) go straight to Claude instead of asking which.
  (agent-shell-preferred-agent-config 'claude-code)
  ;; Start prompts blank. By default agent-shell adds the region, error
  ;; or current line from the buffer you were in. SPC a s ignores this.
  (agent-shell-context-sources nil)
  ;; Talk to the agent through the viewport instead of the comint shell:
  ;; a plain text buffer to compose the prompt (edit mode), then a
  ;; read-only page per prompt and response (view mode). SPC a a,
  ;; SPC a t and SPC a s open it. evil-collection's keys: in edit mode,
  ;; normal-state RET, :w or ZZ sends and :q cancels; in view mode, TAB
  ;; or gj/gk move between items, r or gr replies, gy says yes, g1-g9
  ;; picks an option, and go jumps to the underlying shell buffer. Set to
  ;; nil to go back.
  (agent-shell-prefer-viewport-interaction t)
  ;; Resuming a session replays the whole conversation, so [[ / ]] can
  ;; page back through it. (Default `minimal' shows only the title.)
  (agent-shell-session-restore-verbosity 'full)
  ;; One plain-text header line instead of the default SVG image with
  ;; the agent icon (`graphical'); nil hides the header.
  (agent-shell-header-style 'text)
  :config
  ;; This calls an agent-shell function, so it goes in :config (after it
  ;; loads) rather than :custom, which runs before.
  ;; Use the Claude subscription you're logged into with the `claude' CLI,
  ;; not an API key.
  (setq agent-shell-anthropic-authentication
        (agent-shell-anthropic-make-authentication :login t))
  ;; Let Claude drive your real Chrome (logged-in sessions, a real
  ;; browser instead of a bare HTTP fetch, so fewer sites block it) via
  ;; the Claude in Chrome extension. Headless Claude, which is what
  ;; agent-shell runs, only loads it with --chrome. The ACP adapter
  ;; passes `extraArgs' in the session's _meta through as CLI flags
  ;; ("" = a flag with no value). The Claude config is built inside this
  ;; function, so wrap it. This replaces agent-shell's default
  ;; session-meta, so its thinking setting is repeated here; recheck it
  ;; after agent-shell updates (see agent-shell-anthropic.el).
  (advice-add 'agent-shell-anthropic-make-claude-code-config :filter-return
              (lambda (config)
                (setf (map-elt config :session-meta)
                      '((claudeCode
                         . ((options
                             . ((thinking . ((type . "adaptive")
                                             (display . "summarized")))
                                (extraArgs . ((chrome . "")))))))))
                config))
  ;; Proposed-edit diffs take single-key answers (y/n/...), so open them in
  ;; Emacs state; C-z switches back to evil if needed. (In normal state,
  ;; evil-collection offers gy/gn to accept/reject and q to quit.)
  (add-hook 'agent-shell-diff-mode-hook #'evil-emacs-state)
  ;; Chime when the agent finishes a turn, so you can look away while it
  ;; works. agent-shell has no sound option, but each shell emits a
  ;; `turn-complete' event; subscribe to it as every new shell starts.
  ;; afplay is macOS's command-line player, run async so Emacs doesn't
  ;; wait for the sound. Other choices: ls /System/Library/Sounds.
  (defun my/agent-shell-chime (_event)
    "Play a short sound."
    (start-process "agent-shell-chime" nil
                   "afplay" "/System/Library/Sounds/Glass.aiff"))
  (defun my/agent-shell-subscribe-chime ()
    "Chime whenever this shell's agent finishes a turn."
    (agent-shell-subscribe-to :shell-buffer (current-buffer)
                              :event 'turn-complete
                              :on-event #'my/agent-shell-chime))
  (add-hook 'agent-shell-mode-hook #'my/agent-shell-subscribe-chime)
  ;; Viewport view mode: plain r replies, like agent-shell's own non-evil
  ;; binding (evil-collection only offers gr). View mode is read-only, so
  ;; evil's r (replace char) is never useful there.
  ;; Reply buffer: [[ parks the draft and shows the last interaction (same
  ;; as C-o / C-c C-p), so [[ and ]] walk one timeline: in view mode they
  ;; move between interactions, and ]] past the newest returns to the
  ;; draft with point where you left it.
  ;; Reply buffer: start in insert state, ready to type (Esc for normal
  ;; state, where RET / :w sends). The view and edit modes take turns in
  ;; the same buffer, and evil picks a mode's initial state each time it
  ;; switches, so this applies on every reply (r / gr), not just the first.
  (evil-set-initial-state 'agent-shell-viewport-edit-mode 'insert)
  (with-eval-after-load 'agent-shell-viewport
    (evil-define-key 'normal agent-shell-viewport-view-mode-map
      (kbd "r") #'agent-shell-viewport-reply)
    (evil-define-key 'normal agent-shell-viewport-edit-mode-map
      (kbd "[[") #'agent-shell-viewport-compose-peek-last))
  ;; Read the viewport like prose: wrap at word boundaries at 80 columns,
  ;; kept against the left edge, and indent the wrapped lines of a list
  ;; item under its text, not under the bullet. This only changes how the
  ;; text is displayed; no newlines are added to it.
  (defun my/agent-shell-viewport-prose ()
    "Show this viewport buffer as word-wrapped 80-column text."
    (setq-local visual-fill-column-width 80)
    ;; Highlight just the screen line the cursor is on. hl-line's default
    ;; is the whole buffer line, which here is an entire paragraph.
    (setq-local hl-line-range-function
                (lambda ()
                  (cons (save-excursion (vertical-motion 0) (point))
                        (save-excursion (vertical-motion 1) (point)))))
    (visual-line-mode)                 ; wrap at words, no fringe arrows
    (visual-fill-column-mode)          ; ...at 80 columns, not the window edge
    (visual-wrap-prefix-mode))         ; hanging indent for bullets (built in)
  (add-hook 'agent-shell-viewport-view-mode-hook #'my/agent-shell-viewport-prose)
  (add-hook 'agent-shell-viewport-edit-mode-hook #'my/agent-shell-viewport-prose))

;; visual-fill-column: make `visual-line-mode' wrap at `fill-column' (or
;; `visual-fill-column-width') instead of the window edge, by widening
;; the margins. Used by the agent viewport above.
(use-package visual-fill-column
  :defer t)

;;;; Terminal
;; ghostel: terminal on Ghostty's VT engine. Installed by Nix (home.nix),
;; which also builds its native module, so nothing here downloads it.
(use-package ghostel
  :ensure nil                          ; from Nix, not MELPA
  ;; Its commands are autoloaded by the package; don't load it at startup.
  :defer t
  ;; In :init so the keys exist before ghostel loads (pressing one loads it).
  :init
  (defun my/ghostel-home-buffer-p (buffer)
    "Non-nil if BUFFER is a plain (non-project) ghostel terminal."
    (with-current-buffer buffer
      (and (derived-mode-p 'ghostel-mode)
           (assq 'name ghostel-identity)
           (not (assq 'project-root ghostel-identity)))))

  (defun my/ghostel-show-or-create (buffers create)
    "Show the most recently used of BUFFERS, or call CREATE if there are none."
    ;; `buffer-list' is most-recent first.
    (if-let* ((recent (seq-find (lambda (b) (memq b buffers)) (buffer-list))))
        (pop-to-buffer-same-window recent)
      (funcall create)))

  (defun my/ghostel-toggle (&optional new)
    "Show or hide the terminal for where you are.
In any ghostel terminal: hide it (back to the previous buffer).
In a project: show its most recent terminal, creating one at the root.
Elsewhere: show the most recent $HOME terminal, creating one in ~.
SPC u SPC t (prefix argument NEW): always create a new terminal."
    (interactive "P")
    (let ((project (project-current)))
      (cond
       ((and (not new) (derived-mode-p 'ghostel-mode)) (quit-window))
       (project
        (if new
            (ghostel-project t)
          (my/ghostel-show-or-create (ghostel-project-buffer-list)
                                     #'ghostel-project)))
       (t
        (let ((default-directory (expand-file-name "~/")))
          (if new
              (ghostel t)
            (my/ghostel-show-or-create
             (seq-filter #'my/ghostel-home-buffer-p (buffer-list))
             #'ghostel)))))))

  ;; SPC t: terminal for this project (or ~); SPC u SPC t: a new one.
  (evil-define-key '(normal visual motion) 'global
    (kbd "<leader>t") #'my/ghostel-toggle)
  (with-eval-after-load 'project
    ;; SPC p k: also close the project's terminals (the defaults skip them).
    (add-to-list 'project-kill-buffer-conditions '(derived-mode . ghostel-mode) t))
  :custom
  ;; Never download or compile a module itself; Nix provides it.
  (ghostel-module-auto-install nil))

;; Insert state types into the shell; ESC gives normal state with vim
;; motions/edits on the command line (ESC goes to the app inside vim, htop,
;; ...; C-c C-r toggles that).
(use-package evil-ghostel
  :ensure nil                          ; from Nix, not MELPA
  :after (ghostel evil)
  :hook (ghostel-mode . evil-ghostel-mode))

;;;; Emacs Lisp
(use-package elisp-mode
  :ensure nil                          ; built in
  :preface
  (defun my/load-library-for-symbol (sym)
    "Load the library named by the longest prefix of SYM.
E.g. `evil-org-set-key-theme' tries evil-org-set-key-theme,
evil-org-set-key, evil-org-set, then evil-org, which exists."
    (let ((parts (split-string (symbol-name sym) "-")))
      (catch 'done
        (while parts
          (let ((lib (string-join parts "-")))
            (when (locate-library lib)
              (unless (featurep (intern lib))
                (load lib nil t))
              (throw 'done lib)))
          (setq parts (butlast parts))))))
  (defun my/describe-symbol-at-point ()
    "Show the *Help* page for the symbol at point.
If Emacs doesn't know the symbol yet because its package isn't
loaded, load the package first."
    (when-let* ((sym (symbol-at-point)))
      (unless (or (fboundp sym) (boundp sym) (facep sym))
        (my/load-library-for-symbol sym))
      (describe-symbol sym)))
  (defun my/elisp-lookup-setup ()
    "Make evil's K describe the symbol at point."
    (setq-local evil-lookup-func #'my/describe-symbol-at-point))
  :hook (emacs-lisp-mode . my/elisp-lookup-setup))

;;;; Rust
;; Open .rs files in the tree-sitter mode (grammar comes from Nix).
(use-package rust-ts-mode
  :ensure nil
  :mode "\\.rs\\'")

(use-package eglot
  :ensure nil
  :hook (rust-ts-mode . eglot-ensure)    ; start rust-analyzer automatically
  :init
  ;; Make room for the code-action indicator (emoji are 2 columns wide).
  ;; In :init, not :config: eglot only loads partway through opening the
  ;; first Rust file, too late to add to the hook that's already running.
  (defun my/rust-left-margin ()
    "Reserve one margin column for eglot's code-action indicator."
    (setq left-margin-width 1))
  (add-hook 'rust-ts-mode-hook #'my/rust-left-margin)
  :custom
  (eglot-code-action-indications '(eldoc-hint margin))  ; margin instead of fringe
  (eglot-code-action-indicator "\U000F0336")
  (eglot-autoshutdown t)                 ; stop the server when its last buffer closes
  (eglot-events-buffer-config '(:size 0)) ; don't log every message (faster)
  :config
  ;; Settings sent to rust-analyzer: run clippy instead of `cargo check'.
  (setq-default eglot-workspace-configuration
                '(:rust-analyzer (:check (:command "clippy"))))

  ;; Format on save, but only while eglot manages the buffer. This hook
  ;; runs on both start and stop, so remove the save hook on stop;
  ;; otherwise saving fails with "no server" after a crash or shutdown.
  (defun my/eglot-format-on-save ()
    "Format on save only while eglot manages this buffer."
    (if (eglot-managed-p)
        (add-hook 'before-save-hook #'eglot-format-buffer nil t)
      (remove-hook 'before-save-hook #'eglot-format-buffer t)))
  (add-hook 'eglot-managed-mode-hook #'my/eglot-format-on-save)

  ;; Code bindings, active only where eglot is running. Visual state too,
  ;; so SPC c a on a selection offers range actions (extract function, ...).
  (evil-define-key '(normal visual) eglot-mode-map
    (kbd "<leader>ca") #'eglot-code-actions
    (kbd "<leader>cr") #'eglot-rename)
  (evil-define-key 'normal eglot-mode-map
    (kbd "<leader>cd") #'consult-flymake           ; list all diagnostics
    (kbd "<leader>cu") #'xref-find-references      ; usages
    (kbd "K")          #'eldoc-doc-buffer          ; docs for symbol at point
    (kbd "]d")         #'flymake-goto-next-error
    (kbd "[d")         #'flymake-goto-prev-error))

;; Eldoc uses markdown-mode (when installed) to render the Markdown that
;; rust-analyzer sends, so hover docs get headings, code blocks, etc.
(use-package markdown-mode)

;;;; Org
(use-package org
  :ensure nil
  :init
  ;; In :init so the keys exist before Org loads (they're what load it).
  (defun my/org-search ()
    "Search .org files under ~/org/ with ripgrep (consult, live preview)."
    (interactive)
    ;; The let below must be a dynamic binding, which needs consult's
    ;; defcustom loaded first; otherwise it's silently lexical (and ignored).
    (require 'consult)
    ;; Read when consult-ripgrep starts, so a let-binding is enough.
    ;; The default value is one string, and `append' on a string splits it
    ;; into characters, so wrap it in a list first (consult splits strings).
    (let ((consult-ripgrep-args (append (ensure-list consult-ripgrep-args)
                                        '("--glob=*.org"))))
      (consult-ripgrep "~/org/")))
  (defun my/org-find-file ()
    "Find .org files under ~/org/ (recursively) with fd (consult, live preview)."
    (interactive)
    (require 'consult)                    ; see `my/org-search'
    ;; consult-fd reads these args when it starts, so a let-binding is enough.
    (let ((consult-fd-args (append consult-fd-args '("-e org"))))
      (consult-fd "~/org/")))
  (evil-define-key '(normal visual motion) 'global
    (kbd "<leader>oa") #'org-agenda      ; SPC o a = "org agenda"
    (kbd "<leader>oc") #'org-capture     ; SPC o c = "org capture"
    (kbd "<leader>of") #'my/org-find-file ; SPC o f = "org file"
    (kbd "<leader>os") #'my/org-search)  ; SPC o s = "org search"
  :custom
  (org-directory "~/org")
  ;; ~/org/calendars/ holds read-only Google Calendar mirrors, rewritten every
  ;; 30 min by org-cal-sync (nix/org-cal-sync.sh, scheduled in nix/home.nix;
  ;; macOS launchd label org.nix-community.home.org-cal-sync).
  ;; A directory entry pulls in every .org file inside it.
  ;; Everything lives in tasks.org; new captures land under its "Inbox" heading.
  (org-agenda-files '("~/org/tasks.org" "~/org/calendars/"))
  ;; Left of | = still open, right = finished. The letters are the keys in
  ;; the SPC o t menu. WAIT = blocked on someone else.
  (org-todo-keywords '((sequence "TODO(t)" "WAIT(w)" "|" "STOP(s)" "DONE(d)")))
  ;; Colours come from theme faces, so they follow the theme: `warning' is
  ;; yellow/amber, `shadow' is dimmed grey. A colour name like "yellow"
  ;; would not: that's always #ffff00. org-todo/org-done fill in the rest (bold).
  (org-todo-keyword-faces '(("WAIT" :inherit (warning org-todo))
                            ("STOP" :inherit (shadow org-done))))
  (org-log-done 'time)                   ; CLOSED: timestamp when marked DONE
  (org-agenda-use-time-grid nil)         ; no 8:00/10:00/... lines in the agenda
  ;; SPC o a u: open TODOs with no SCHEDULED or DEADLINE, i.e. the ones that
  ;; never show up on the day/week agenda and are easy to forget about.
  ;; todo "" = every not-done state; the skip function drops dated entries.
  (org-agenda-custom-commands
   '(("u" "Unscheduled TODOs"
      todo ""
      ((org-agenda-skip-function
        '(org-agenda-skip-entry-if 'scheduled 'deadline))
       (org-agenda-overriding-header "Unscheduled TODOs")))))
  (org-capture-templates
   '(("t" "Task" entry (file+headline "tasks.org" "Inbox")
      "* TODO %?\nSCHEDULED: %t\n%U")
     ;; Same, plus %a: a link back to where you were when you hit SPC o c.
     ("l" "Task with link" entry (file+headline "tasks.org" "Inbox")
      "* TODO %?\nSCHEDULED: %t\n%U\n%a")))
  ;; Only tasks.org, not org-agenda-files: anything refiled into the calendar
  ;; mirrors would be wiped on the next sync. Level 1 = the sections (Tasks,
  ;; Recurring, ...), level 2 = projects/tasks inside them.
  (org-refile-targets '(("~/org/tasks.org" :maxlevel . 2)))
  ;; One file, so the "tasks.org/" prefix is noise: show "Tasks/Foo" paths.
  (org-refile-use-outline-path t)
  (org-outline-path-complete-in-steps nil)
  ;; Typing a path that doesn't exist yet (e.g. "Tasks/New Project") offers
  ;; to create the missing heading, instead of failing.
  (org-refile-allow-creating-parent-nodes 'confirm)
  ;; Don't offer Inbox itself (or anything under it) as a refile destination.
  (org-refile-target-verify-function
   (lambda () (not (member "Inbox" (org-get-outline-path t)))))
  (org-startup-indented t)        ; turn on org-indent-mode in every Org buffer
  (org-hide-emphasis-markers t)   ; hide the *, /, ~ around emphasis
  (org-return-follows-link t)     ; RET on a link opens it
  ;; org-habit (required in :config): consistency graph for STYLE: habit tasks.
  (org-habit-graph-column 50)     ; start graph past long titles
  (org-habit-show-habits-only-for-today t) ; keep future agenda days uncluttered
  :config
  (require 'org-habit)
  ;; SPC o t: set this headline's TODO state. The (t)/(s)/(d) keys in
  ;; `org-todo-keywords' make `org-todo' show a pick-one menu, not cycle.
  (evil-define-key 'normal org-mode-map
    (kbd "<leader>ot") #'org-todo)
  ;; Date prompt: steer the calendar with C-hjkl. This keymap only
  ;; exists once Org has loaded, hence :config.
  (keymap-set org-read-date-minibuffer-local-map "C-h" #'org-calendar-backward-day)
  (keymap-set org-read-date-minibuffer-local-map "C-l" #'org-calendar-forward-day)
  (keymap-set org-read-date-minibuffer-local-map "C-j" #'org-calendar-forward-week)
  (keymap-set org-read-date-minibuffer-local-map "C-k" #'org-calendar-backward-week)
  (add-hook 'org-agenda-finalize-hook #'my/org-agenda-color-calendars))

;; Make Google Calendar events stand out from tasks in the agenda: each
;; mirror file in ~/org/calendars/ gets its own colour, and all are bold.
;; Keys are the file names (= the "caitlin:" category shown in the agenda);
;; values are ef-themes palette names, so the colours follow the theme.
(defvar my/calendar-colors
  '(("caitlin"  . magenta-cooler)
    ("celtics"  . green-cooler)
    ("holidays" . yellow-warmer))
  "Alist of calendar file base name -> ef-themes palette colour.")

(defun my/org-agenda-color-calendars ()
  "Bold agenda lines from ~/org/calendars/, coloured per `my/calendar-colors'.
Runs from `org-agenda-finalize-hook', i.e. after the agenda is built."
  (let ((cal-dir (expand-file-name "calendars/" org-directory)))
    (save-excursion
      (goto-char (point-min))
      (while (not (eobp))
        ;; Agenda lines carry a marker back to the entry they came from;
        ;; day headers and blank lines don't, so they're skipped.
        (when-let* ((marker (get-text-property (point) 'org-marker))
                    (file (buffer-file-name (marker-buffer marker)))
                    ((string-prefix-p cal-dir file)))
          (let* ((color (alist-get (file-name-base file) my/calendar-colors
                                   nil nil #'equal))
                 ;; Unlisted calendars still get bold, just no colour.
                 (face (if color
                           `(:weight bold :foreground
                             ,(ef-themes-get-color-value color))
                         '(:weight bold))))
            (add-face-text-property (line-beginning-position)
                                    (line-end-position) face)))
        (forward-line 1)))))

;; Vim-style keys for Org (>>/<< on headings, text objects) and the agenda
;; ([[/]] = previous/next week, H/L = move the item's date, see evil-org-agenda.el).
(use-package evil-org
  :after org
  :hook (org-mode . evil-org-mode)
  :config
  (evil-org-set-key-theme '(navigation insert textobjects additional calendar return)))

;; Separate from evil-org above: that one waits for an Org buffer (its
;; :hook defers it), so opening the agenda first would leave it in Emacs
;; state. This runs as soon as org-agenda loads.
(use-package evil-org-agenda
  :ensure nil                          ; ships with evil-org
  :after org-agenda
  :config
  (evil-org-agenda-set-keys)           ; also makes the agenda start in motion state
  ;; Its SPC (show entry) would hide the leader in the agenda.
  (evil-define-key 'motion org-agenda-mode-map (kbd "SPC") nil))

;; Show hidden emphasis/link markup when point is on it.
(use-package org-appear
  :hook (org-mode . org-appear-mode)
  :custom
  (org-appear-autolinks t))       ; also reveal [[link][desc]] markup at point

;; Pretty heading stars; maintained successor to org-bullets.
(use-package org-superstar
  :hook (org-mode . org-superstar-mode))

;; Write Anki cards as Org headings and push them to Anki (M-x
;; anki-editor-push-notes). Talks to the AnkiConnect add-on on
;; localhost:8765, so Anki must be running. It shells out to `curl',
;; which macOS ships at /usr/bin/curl (always on exec-path).
;; Enable per file with M-x anki-editor-mode, or a file-local line:
;;   # -*- eval: (anki-editor-mode) -*-
(use-package anki-editor
  :after org)

(with-eval-after-load 'calendar
  (evil-define-key 'normal calendar-mode-map
    (kbd "RET") #'org-calendar-goto-agenda))   ; RET on a day = open agenda there

;;; init.el ends here
