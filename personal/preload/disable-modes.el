;; -*- lexical-binding: t; -*-
(defmacro kill-with-fire (&rest worthless-modes)
  (if worthless-modes
    `(progn (advice-add #',(car worthless-modes) :before-until (lambda (&rest args) t))
       (kill-with-fire ,@(cdr worthless-modes)))))

;; Not smart. Buggy as hell. Don't allow me to delete parens.
(kill-with-fire smartparens-mode smartparens-strict-mode)
;; Plz shutup I know what I'm doing.
(kill-with-fire guru-mode guru-global-mode)
;; Buggy, breaks buffers with ease
;; 2026-11-09: un-killed again to see whether it is still a problem on Emacs 31.1
;; (kill-with-fire global-undo-tree-mode undo-tree-mode)
;; Plz no, I want my arrow navigation
(kill-with-fire windmove-default-keybindings)
;; Don't let the welcome screen steal focus on startup; render it in the
;; background so it's still available via M-x prelude-welcome.
(setq prelude-welcome-screen nil)
(add-hook 'emacs-startup-hook
  (lambda ()
    (unless (prelude-welcome--file-args-p)
      (ignore (prelude-welcome--render)))))
