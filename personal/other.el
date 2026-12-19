;; -*- lexical-binding: t; -*-
(require 'load-library)
(require 'personal-treemacs)

(setq kill-ring-max 300)
(setq undo-limit 104857600) ; 100 megs
(setq undo-strong-limit 157286400) ; 150 megs
(standard-display-ascii ?\t "^I")
(setq-default subword-mode t)
(setq subword-mode t)
(if (fboundp 'subword-mode) (subword-mode t))
(line-number-mode 1)
(column-number-mode 1)
(auto-fill-mode -1)
(setq-default truncate-lines nil)
(setq-default truncate-partial-width-windows nil)
;; magit-section-mode (magit-section.el) forces buffer-local `truncate-lines`
;; to t in every Magit buffer, overriding the global nil above, so diff and
;; revision lines get cut off at the window edge instead of wrapping.  The
;; mode hook runs after the mode body, so undo it there.  This hook fires
;; for all Magit buffers (status/log/diff/revision).
(add-hook 'magit-section-mode-hook (lambda () (setq truncate-lines nil)))
(setq-default indent-tabs-mode nil)
(setq-default tab-always-indent t)
(global-display-line-numbers-mode 1)
(scroll-bar-mode -1)
(horizontal-scroll-bar-mode -1)
(setq-default standard-indent 2)
(setq-default tab-width standard-indent)
(setq lisp-indent-offset standard-indent)
(setq initial-major-mode 'emacs-lisp-mode)
(setq prelude-whitespace nil)

(require 'dired-x)
(defun dired-mouse-find-alternate-file (event)
  "In dired, visit the file or directory you click on instead of the dired buffer."
  (interactive "e")
  (let (file)
    (save-excursion
      (set-buffer (window-buffer (posn-window (event-end event))))
      (save-excursion
        (goto-char (posn-point (event-end event)))
        (setq file (dired-get-filename nil t))))
    (select-window (posn-window (event-end event)))
    (find-alternate-file (file-name-sans-versions file t))))
(define-key dired-mode-map [mouse-2] 'dired-mouse-find-alternate-file)

(require 'mrb-org-mode)
(setq org-log-done t)

(require 'git-diff-till-branch)

(setq prelude-clean-whitespace-on-save nil)

(load-library 'string-inflection)

;;; make left alt be free alt - not emacs meta key
(when (eq system-type 'darwin)
  (setq ns-alternate-modifier nil)
  (setq ns-right-alternate-modifier 'meta))

(add-to-list 'auto-mode-alist '("\\.pac\\'" . javascript-mode))

(add-to-list 'default-frame-alist '(fullscreen . maximized))
(set-frame-parameter nil 'fullscreen 'maximized)

(load-library 'reverse-im)
(reverse-im-activate '("russian-computer" "ukrainian-computer"))

(setq-default dired-dnd-protocol-alist nil)
(when (eq system-type 'darwin)
  (require 'xcode-assertion-failure))

(require 'swagger-parse)

(setq-default python-shell-interpreter "python3")
(setq-default python-shell-completion-native-enable nil)
(setq-default python-eldoc-get-doc nil)

(load-library 'vlf)
(load-library 'vlf-setup)

(setq dired-listing-switches "-lat") ; dired sort by date as default

(defun boxxo ()
  "Open boxxo's home directory in Dired over TRAMP.

boxxo is the SSH alias for the headless mini-PC (see `~/.ssh/config');
TRAMP shells out to the real ssh, so the alias supplies host, user, and
identity file.  The first connect is slow while TRAMP stages its helper on
the box; later opens reuse the connection."
  (interactive)
  (dired "/ssh:boxxo:/home/boxxo/"))

;; TRAMP's `sudo' method is local-only on its own: it runs `sudo' on the local
;; host and never opens a remote connection (see the `sudo' entry in
;; `tramp-methods').  Routing root@<host> through ssh with this proxy alist is
;; what lets /sudo:<host>:<path> elevate on a remote machine -- TRAMP ssh's to
;; <host> (via ~/.ssh/config) and sudo's to root there.  `sudo' below relies
;; on it; TRAMP canonicalises /sudo:<host>: to /sudo:root@<host>:.
;;
;; The first entry exempts the *local* host: without it the general rule would
;; also catch root@<local>, turning local sudo into a (failing) ssh hop to the
;; local machine.  A nil PROXY means "no hop", so local sudo runs sudo locally.
;; Rules are matched in order and the first match wins, so the local exemption
;; must come before the general root rule.
(setq-default tramp-default-proxies-alist
              `((,(regexp-quote (system-name)) nil nil)
                (nil "\\`root\\'" "/ssh:%h:")))

(defun sudo ()
  "Re-open the current file or Dired directory with root (sudo) privileges.

The buffer's file -- or, in Dired, the directory it lists -- is re-opened
through TRAMP's `sudo' method, i.e. edited as root.

A local path becomes /sudo::<path>.  A remote (TRAMP) path becomes
/sudo:<host>:<path>, which depends on `tramp-default-proxies-alist' (set above)
routing root@<host> through ssh; without that proxy TRAMP rejects remote hosts
for the sudo method.  The target is expanded to an absolute path first, so a
remote `~' resolves to the ssh user's home rather than -- via the root
connection -- to root's home."
  (interactive)
  (require 'tramp)
  (let ((target (cond
                 ((derived-mode-p 'dired-mode) default-directory)
                 ((buffer-file-name) (buffer-file-name))
                 (t (user-error "Buffer does not visit a file or directory")))))
    ;; Expand to an absolute path first: a remote `~' must resolve to the ssh
    ;; user's home (e.g. /home/boxxo).  The sudo connection runs as root, so an
    ;; unexpanded `~' left in the sudo path would be expanded by TRAMP as root's
    ;; home (/root) instead.
    (setq target (expand-file-name target))
    (let ((sudo-path
           (if (file-remote-p target)
               (let* ((d (tramp-dissect-file-name target t))
                      (host (tramp-file-name-host d))
                      (ln (tramp-file-name-localname d)))
                 (format "/sudo:%s:%s" host ln))
             (format "/sudo::%s" target))))
      (if (file-directory-p target)
          (dired sudo-path)
        (find-file sudo-path)))))

;;; auto-complete: repair ac-source-abbrev, which Emacs 31 broke.
;;
;; WHEN: 2026-11-09, found while wiring up the Cmd->s- prefix
;; (nixos_config/emacs_plans.md) and looking for a usable completion key.
;; H-i (auto-complete) appeared to do nothing; *Messages* was flooded with
;;   append: Wrong type argument: sequencep, #<obarray n=1>
;;   Error running timer `ac-update-greedy' / `ac-show-menu'
;;
;; WHY: abbrev tables are obarrays, and Emacs 31 changed `vconcat' to reject
;; obarrays (it now signals sequencep). auto-complete's ac-source-abbrev
;; builds its candidates with
;;   (vconcat local-abbrev-table global-abbrev-table)
;; so that source signals every time AC computes candidates, which aborts the
;; whole update pass -- hence no popup at all, not just no abbrevs.
;; Reproduced per-source with `ac-candidates-1': only abbrev failed.
;;
;; INTENT: keep abbrev completion instead of dropping ac-source-abbrev from
;; ac-sources, by collecting names with `mapatoms', which still accepts
;; obarrays. This is a local workaround for an upstream bug: delete it once
;; auto-complete stops using vconcat on abbrev tables.
(defun my-ac-abbrev-candidates ()
  "All abbrev names from the local and global abbrev tables."
  (let ((names '()))
    (dolist (table (list local-abbrev-table global-abbrev-table))
      (mapatoms (lambda (sym) (push (symbol-name sym) names)) table))
    (delete-dups names)))

(eval-after-load 'auto-complete
  '(setf (alist-get 'candidates ac-source-abbrev)
         (quote my-ac-abbrev-candidates)))
