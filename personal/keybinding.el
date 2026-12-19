;; -*- lexical-binding: t; -*-
(require 'load-library)

(when (eq system-type 'darwin)
  (setq mac-right-command-modifier 'hyper))

;; C-<escape> acts as if ESC ESC ESC were typed, which is bound to
;; `keyboard-escape-quit' -- a cancel/escape key that leaves the plain ESC
;; prefix alone (terminal Emacs needs ESC for Meta).  Terminals typically send
;; the same byte as ESC for Ctrl+Esc, so this is effectively a GUI binding.
(define-key key-translation-map (kbd "C-<escape>") (kbd "ESC ESC ESC"))

(defun dired-here ()
  (interactive)
  (dired "."))
(global-set-key [H-return] 'dired-here)
(global-set-key (kbd "H-q") 'query-replace)
(global-set-key (kbd "H-r") 'replace-string)
(global-set-key (kbd "H-C-q") 'query-replace-regexp)
(global-set-key (kbd "H-C-r") 'replace-regexp)

(load-library 'cmnuminc)
(global-set-key [?\H-=] 'cm-calc-eval-line)
(global-set-key [?\H-\M-=] 'cm-calc-eval)
(global-set-key [?\H-+] 'cm-number-inc)
(global-set-key [?\H--] 'cm-number-dec)
(global-set-key (kbd "H-<kp-add>") 'cm-number-inc)
(global-set-key (kbd "H-<kp-subtract>") 'cm-number-dec)

(load-library 'insert-with-replacement)
(global-set-key (kbd "H-y") 'insert-with-replacement)
(global-set-key (kbd "H-M-y") 'insert-with-replacement-set-template)

(load-library 'try-keys)
(global-set-key [H-f1] 'try-keys)

(load-library 'toggle-spacing)
(global-set-key (kbd "C-z") 'toggle-spacing)

(load-library 'comment-toggle)
(global-set-key (kbd "H-/") 'comment-toggle)

(load-library 'full-indent)
(global-set-key (kbd "H-, H-,") 'full-indent)

(when (eq system-type 'darwin)
  (load-library 'macos-related)
  (global-set-key [M-return] 'macos-finder-here)
  (global-set-key [H-M-return] 'macos-cmux-here)   ; cmd+option+enter -> cmux current folder
  (global-set-key [H-S-return] 'macos-terminal-here)) ; cmd+shift+enter -> Terminal here

(when (eq system-type 'gnu/linux)
  (load-library 'linux-related)
  (global-set-key [M-return] 'linux-filemanager-here)
  (global-set-key [H-M-return] 'linux-seance-here)
  (global-set-key [H-S-return] 'linux-terminal-here))

(when (eq system-type 'gnu/linux)
  ;; Cmd as a Super prefix, per application, with no XKB option involved.
  ;;
  ;; xremap's emacs blocks (matched on WM_CLASS "emacs", so this is Emacs
  ;; only) do two things:
  ;;   modmap: Super_L -- the physical Cmd key -- becomes F13, and Cmd keeps
  ;;           acting as a virtual modifier for the keymap below.
  ;;   keymap: every F13-<key> is rewritten to the two-event sequence
  ;;           [F14 <key>]. F14 is evdev KEY_F14 (184), which reaches X as
  ;;           keycode 192, i.e. the keysym XF86Launch5; <key> arrives as a
  ;;           separate event right after it.
  ;;
  ;; Binding <XF86Launch5> in function-key-map to event-apply-super-modifier
  ;; -- the command behind C-x @ s -- makes Emacs read that next event and
  ;; apply Super to it, so Cmd+X lands as a native s-X. tab and grave are
  ;; missing from the xremap keymap because keyd consumes them upstream;
  ;; Cmd+space is left alone as the run dialog; arrows fall through to
  ;; xremap's generic block.
  ;; xremap keeps the other modifiers on BOTH events of the sequence, so
  ;; Cmd+Alt+X arrives as M-<XF86Launch5> followed by M-<key>. Binding only
  ;; the bare <XF86Launch5> makes every Cmd+modifier chord die with
  ;; "M-<XF86Launch5> is undefined", so bind each modifier variant; the
  ;; Super applied to the second event keeps the rest of the chord intact
  ;; (Cmd+Alt+X -> M-s-X, Ctrl+Cmd+X -> C-s-x, and so on).
  (dolist (prefix '("" "M-" "S-" "C-" "M-S-" "M-C-" "C-S-" "M-C-S-"))
    (define-key function-key-map (kbd (concat prefix "<XF86Launch5>"))
      'event-apply-super-modifier))

  ;; Prelude's s- chords are Mac muscle-memory leftovers from before this
  ;; prefix existed. Drop the ones that aren't useful here, keeping
  ;; s-p (projectile) and s-m (magit).
  (dolist (key (list "s-w" "s-y" "s-," "s-."))
    (global-unset-key (kbd key)))
  (eval-after-load 'prelude-core
    '(dolist (key (list "s-/" "s-j" "s-k" "s-o" "s-r"))
       (define-key prelude-mode-map (kbd key) nil)))

  ;; With those gone the s- space is ours, so fill it with the Cmd chords
  ;; the fingers already expect from macOS.
  (dolist (binding
           '(("s-a" . mark-whole-buffer)         ; Select All
             ("s-c" . kill-ring-save)            ; Copy
             ("s-v" . yank)                      ; Paste
             ("s-x" . kill-region)               ; Cut
             ("s-z" . my-undo)                   ; Undo
             ("s-Z" . my-redo)                   ; Redo, Cmd+Shift+Z
             ("s-M-z" . undo-tree-visualize)
             ("s-s" . save-buffer)               ; Save
             ("s-o" . find-file)                 ; Open
             ("s-w" . kill-this-buffer)          ; Close
             ("s-t" . tab-new)                   ; New Tab (Emacs 31 tabs)
             ("s-f" . isearch-forward)           ; Find
             ("s-g" . isearch-repeat-forward)    ; Find Next
             ("s-G" . isearch-repeat-backward)   ; Find Previous
             ("s-M-f" . query-replace-regexp)))  ; Replace
    (global-set-key (kbd (car binding)) (cdr binding))))

;; All undo/redo goes through the undo-tree chain; mixing it with the native
;; chain is what leaves an undo-tree-canary in buffer-undo-list and breaks
;; undo for the whole buffer.
;;
;; Two placement traps:
;; - the remaps go in undo-tree-map, never in global-map:
;;   `turn-on-undo-tree-mode' refuses any buffer where [remap undo] is bound,
;;   so a global remap silently switches undo-tree off everywhere.
;; - global-undo-tree-mode uses that same heuristic, so it also skips buffers
;;   that merely rebind C-/. my-undo-tree-enable turns it on regardless,
;;   except in undo-tree-incompatible-major-modes (term-mode).
(defun my-undo-tree-enable ()
  "Force undo-tree-mode on in this buffer, unless it is incompatible."
  (unless (or (minibufferp)
              (memq major-mode undo-tree-incompatible-major-modes))
    (undo-tree-mode 1)))

(defun my-undo ()
  "Undo through the tree, or natively in buffers without one."
  (interactive)
  (call-interactively (if undo-tree-mode 'undo-tree-undo 'undo)))

(defun my-redo ()
  "Redo through the tree, or natively in buffers without one."
  (interactive)
  (call-interactively (if undo-tree-mode 'undo-tree-redo 'undo-redo)))

(eval-after-load 'undo-tree
  '(progn
     (define-key undo-tree-map [remap undo-redo] 'undo-tree-redo)
     (define-key undo-tree-map [remap undo-only] 'undo-tree-undo)
     (add-hook 'after-change-major-mode-hook 'my-undo-tree-enable)
     (dolist (buf (buffer-list))
       (with-current-buffer buf (my-undo-tree-enable)))))

(load-library 'company)
(load-library 'auto-complete)
(load-library 'fuzzy)
(global-set-key [C-tab] 'company-complete)
(define-key company-active-map [C-tab] 'company-search-candidates)
(global-set-key (kbd "H-i") 'auto-complete)
(global-set-key (kbd "H-M-i") 'complete-symbol)
(global-set-key (kbd "H-<tab>") 'hippie-expand)

(load-library 'close-open-paren)
(global-set-key (kbd "H-[") 'close-open-paren-left)
(global-set-key (kbd "H-]") 'close-open-paren-right)

(load-library 'windmove)
(global-set-key (kbd "H-<left>")  'windmove-left)
(global-set-key (kbd "H-<right>") 'windmove-right)
(global-set-key (kbd "H-<up>")    'windmove-up)
(global-set-key (kbd "H-<down>")  'windmove-down)

(load-library 'projectile)
(global-set-key (kbd "H-, t") 'projectile-toggle-between-implementation-and-test)

(load-library 'open-todo)
(define-key org-mode-map (kbd "C-c <backspace>") 'org-push-task-to-done)

(load-library 'add-quote)
(global-set-key (kbd "H-, >") 'add-quote)
(global-set-key (kbd "H-, <") 'remove-indent-level)

;; move to custom config files quicker
(global-set-key (kbd "H-p") (lambda () (interactive) (find-file "~/.emacs.d/personal/")))

(load-library 'ido-preview)
(add-hook 'ido-setup-hook
  (lambda ()
    (define-key ido-completion-map (kbd "C-M-p") (lookup-key ido-completion-map (kbd "C-p")))
    (define-key ido-completion-map (kbd "C-M-n") (lookup-key ido-completion-map (kbd "C-n"))) ; currently, this makes nothing. Maybe they'll make C-n key lately.
    (define-key ido-completion-map (kbd "C-p") 'ido-preview-backward)
    (define-key ido-completion-map (kbd "C-n") 'ido-preview-forward)))

(load-library 'dired)
(define-key dired-mode-map (kbd "<S-return>") 'dired-maybe-insert-subdir)
(load-library 'crux)
(define-key global-map (kbd "<S-return>") 'crux-smart-open-line)
(define-key prelude-mode-map (kbd "<S-return>") nil)

(load-library 'flutter)
(load-library 'dart-mode)
(defun flutter-define-key (key fn)
  (define-key dart-mode-map key fn)
  (define-key flutter-mode-map key fn))
(flutter-define-key (kbd "H-b") 'flutter-run-or-hot-reload)
(flutter-define-key (kbd "H-M-b") 'flutter-run)

(load-library 'save-position)
(save-position-define-key global-map (kbd "H-M-1") (kbd "H-1") save-position-1)
(save-position-define-key global-map (kbd "H-M-2") (kbd "H-2") save-position-2)
(save-position-define-key global-map (kbd "H-M-3") (kbd "H-3") save-position-3)
(save-position-define-key global-map (kbd "H-M-4") (kbd "H-4") save-position-4)
(save-position-define-key global-map (kbd "H-M-5") (kbd "H-5") save-position-5)
(save-position-define-key global-map (kbd "H-M-6") (kbd "H-6") save-position-6)
(save-position-define-key global-map (kbd "H-M-7") (kbd "H-7") save-position-7)
(save-position-define-key global-map (kbd "H-M-8") (kbd "H-8") save-position-8)
(save-position-define-key global-map (kbd "H-M-9") (kbd "H-9") save-position-9)
(define-key global-map (kbd "H-0") 'save-position-move-to-prev)
(define-key global-map (kbd "H-M-0") 'save-position-toggle-prev)

(load-library 'smex)
(global-set-key (kbd "M-x") 'smex)
(global-set-key (kbd "M-X") 'smex-major-mode-commands)
;; This is your old M-x.
(global-set-key (kbd "C-c C-c M-x") 'execute-extended-command)

(global-set-key (kbd "C-<f3>") 'kmacro-bind-to-key)
(global-set-key (kbd "C-<f4>") (lookup-key global-map (kbd "C-x C-k")))
(global-set-key (kbd "H-, m m") 'kmacro-end-or-call-macro)
(global-set-key (kbd "H-, m s") 'kmacro-start-macro-or-insert-counter)
(global-set-key (kbd "H-, m k") (lookup-key global-map (kbd "C-x C-k")))

(load-library 'json-pretty-print)
(global-set-key (kbd "H-, j") 'json-pretty-print)
(global-set-key (kbd "H-, H-j") 'json-pretty-print-buffer)

(load-library 'ag)
(global-set-key (kbd "H-, s") 'ag)
(global-set-key (kbd "H-, S") 'rgrep)

;; don't quit me.
(global-unset-key (kbd "s-q"))

(load-library 'paste-into-temp-buffer)
(global-set-key (kbd "H-b") 'paste-into-temp-buffer)

(global-set-key (kbd "H-, C") (lambda () (interactive) (delete-other-windows) (split-window-right)))
(global-set-key (kbd "H-, c") 'compare-windows)

(require 'unix-time-converter)
(global-set-key (kbd "H-, u") 'unix-time-at-point)

(require 'ollama)
(global-set-key (kbd "H-o") 'ollama-prompt-region)

(defun my-rebind-smerge-map ()
  (let ((my-smerge-prefix-map (make-sparse-keymap)))
    ;; Bind the new prefix to `my-smerge-prefix-map`
    (define-key smerge-mode-map (kbd "H-m") my-smerge-prefix-map)

    ;; Iterate over `smerge-basic-map` and rebind keys under the new prefix
    (map-keymap
      (lambda (key command)
        (define-key my-smerge-prefix-map (vector key) command))
      smerge-basic-map)))

(eval-after-load 'smerge-mode
  '(my-rebind-smerge-map))

(global-set-key (kbd "H-, i c") 'string-inflection-lower-camelcase)
(global-set-key (kbd "H-, i C") 'string-inflection-camelcase)
(global-set-key (kbd "H-, i s") 'string-inflection-underscore)
(global-set-key (kbd "H-, i S") 'string-inflection-upcase)
(global-set-key (kbd "H-, i u") 'string-inflection-underscore)
(global-set-key (kbd "H-, i U") 'string-inflection-upcase)
(global-set-key (kbd "H-, i l") 'string-inflection-lisp)

;; remove mwheel font zoom up/down
(setq mouse-wheel-scroll-amount '(1 ((shift) . hscroll) ((meta) . nil)))
(global-set-key (kbd "C-<wheel-down>") 'mwheel-scroll)
(global-set-key (kbd "C-<wheel-up>") 'mwheel-scroll)

(global-set-key (kbd "s-e") #'treemacs-select-window)

(defun my/treemacs--make-window-selector (n)
  "Return a command that selects Treemacs window number N."
  (lambda ()
    (interactive)
    (my/treemacs-select-window n)))

(dolist (n (number-sequence 1 9))
  (global-set-key (kbd (format "s-%d" n))
                  (my/treemacs--make-window-selector n)))

(with-eval-after-load 'treemacs
  (define-key treemacs-mode-map [mouse-1] #'treemacs-single-click-expand-action)
  (define-key treemacs-mode-map [H-mouse-1] #'my/treemacs-mouse-horizontal-split)
  (define-key treemacs-mode-map (kbd "^") #'my/treemacs-root-up))

;; --- Sticky modifiers: apply s- / H- to only the NEXT keypress -------------
;;
;; A terminal has no Hyper or Super key, so the H- and s- bindings in this
;; file are unreachable in `emacs -nw'.  These commands are the workaround:
;; press the leader, then a key, and that key is re-dispatched as its
;; s-/H- equivalent.  The modifier is applied by
;; OR-ing its bit-flag into the key event and pushing the result onto
;; `unread-command-events' (a global list the command loop drains before the
;; keyboard), so Emacs runs it through normal key dispatch: existing bindings
;; fire and nothing is permanently rebound.  The effect is spent on that one
;; keypress.

(defconst my--super-modifier-bit #x800000
  "Bit-flag for the Super modifier in an Emacs key event.
A modified key event is its base character OR-ed with this flag, so s-a is
the integer for a with this bit set.")

(defconst my--hyper-modifier-bit #x1000000
  "Bit-flag for the Hyper modifier in an Emacs key event.
A modified key event is its base character OR-ed with this flag, so H-a is
the integer for a with this bit set.")

(defun my--sticky-key-name (event)
  "Return a printable name for EVENT, or a question mark if it has none.
EVENT is a raw key event from `read-event'; only a plain character event
(one carrying no modifier bit-flags) gets a name."
  (if (< event #x110000) (char-to-string event) "?"))

(defun my--sticky-modifier (bit modifier-name)
  "Read the next key and re-send it with the given modifier applied.
Run this, then a key: that key is re-dispatched as its MODIFIER-prefixed
equivalent so existing bindings fire.  BIT is the modifier's bit-flag (see
`my--super-modifier-bit' and `my--hyper-modifier-bit'); MODIFIER-NAME is
its short name, used in the prompt and messages.  If the key has no matching
binding, or is not a plain character, it is passed through unchanged so the
leader never swallows input."
  (let ((event (read-event (format "Sticky-%s -- next key: " modifier-name))))
    (cond
     ((null event)
      (message "Sticky-%s cancelled" modifier-name))
     ((not (integerp event))
      ;; Function keys, arrows and mouse events arrive as symbols or vectors;
      ;; they have no meaningful s-/H- form, so pass them straight through.
      (push event unread-command-events)
      (message "Sticky-%s: that key passed through unchanged" modifier-name))
     (t
      (let ((modified (logior event bit)))
        (if (key-binding (vector modified))
            (progn
              (push modified unread-command-events)
              (message "%s-%s" modifier-name (my--sticky-key-name event)))
          (push event unread-command-events)
          (message "No %s-%s binding; sent that key through unchanged"
                   modifier-name (my--sticky-key-name event))))))))

(defun my/sticky-super ()
  "Apply Super to the next keypress only.
Run this, then a key, and Emacs re-dispatches that key as its s- equivalent
so any s- binding for it fires.  This is how the s- keys (the s-1..s-9
window selectors, s-e for Treemacs, ...) are reached in a terminal, which
has no Super modifier.  Bound to M-[."
  (interactive)
  (my--sticky-modifier my--super-modifier-bit "s"))

(defun my/sticky-hyper ()
  "Apply Hyper to the next keypress only.
Run this, then a key, and Emacs re-dispatches that key as its H- equivalent
so any H- binding for it fires.  This is how the H- keys are reached in a
terminal, which has no native Hyper modifier.  Bound to M-]."
  (interactive)
  (my--sticky-modifier my--hyper-modifier-bit "H"))

(global-set-key (kbd "M-[") #'my/sticky-super)
(global-set-key (kbd "M-]") #'my/sticky-hyper)
