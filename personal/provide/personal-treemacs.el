;;; personal-treemacs.el --- Treemacs sidebar rooted at Git/home/root -*- lexical-binding: t; -*-

(require 'vc-git)

(declare-function treemacs-add-project-to-workspace "treemacs-interface" (path &optional name))
(declare-function treemacs-workspace->is-empty? "treemacs-workspaces" ())
(declare-function treemacs-start-on-boot "treemacs" (&optional focus-treemacs))
(declare-function treemacs--show-single-project "treemacs-rendering" (path name))

(defvar treemacs--find-user-project-functions)
(defvar treemacs-project-follow-into-home)

(defvar my/treemacs-manual-root nil)
(defvar my/treemacs-manual-root-buffer nil)

(defun my/treemacs-window-p (window)
  "Return non-nil when WINDOW shows a Treemacs buffer."
  (with-current-buffer (window-buffer window)
    (bound-and-true-p treemacs--in-this-buffer)))

(defun my/treemacs--window< (a b)
  "Return non-nil when window A is spatially before window B."
  (let ((a-edges (window-edges a))
        (b-edges (window-edges b)))
    (or (< (nth 0 a-edges) (nth 0 b-edges))
        (and (= (nth 0 a-edges) (nth 0 b-edges))
             (< (nth 1 a-edges) (nth 1 b-edges))))))

(defun my/treemacs--editor-windows ()
  "Return the non-Treemacs windows in a stable spatial order."
  (sort (seq-remove #'my/treemacs-window-p
                    (window-list nil 'no-minibuffer))
        #'my/treemacs--window<))

(defun my/treemacs--anchor-buffer ()
  "Return the buffer of the most recently used non-Treemacs window."
  (let ((window (or (get-mru-window (selected-frame) nil :not-selected)
                    (car (my/treemacs--editor-windows)))))
    (and window (window-buffer window))))

(defun my/treemacs-root-for-path (path)
  "Return the Treemacs root for PATH.
Use the current Git repository when inside one, otherwise $HOME when
inside it, otherwise /.  Remote (TRAMP) paths return nil: Treemacs must
never root, render, or filewatch a remote directory, because that drives
synchronous TRAMP traffic (vc-git-root, directory listings, file-watchers)
that wedges Emacs.  Returning nil makes project-follow and the startup
seeder skip the buffer entirely (they treat a nil root as \"no project\")."
  (when (and path (not (file-remote-p path)))
    (let* ((file (expand-file-name path))
           (git-root (ignore-errors (vc-git-root file)))
           (home (expand-file-name "~/")))
      (cond
       (git-root
        (directory-file-name (expand-file-name git-root)))
       ((file-in-directory-p file home)
        (directory-file-name home))
       (t "/")))))

(defun my/treemacs-root ()
  "Return the Treemacs root for the current buffer."
  (unless (minibufferp)
    (if (and my/treemacs-manual-root
             (eq (current-buffer) my/treemacs-manual-root-buffer))
        my/treemacs-manual-root
      (setq my/treemacs-manual-root nil
            my/treemacs-manual-root-buffer nil)
      (my/treemacs-root-for-path
       (or (buffer-file-name) default-directory)))))

(defun my/treemacs-root-label (root)
  "Return the label to display for ROOT."
  (if (string= root "/")
      "/"
    (file-name-nondirectory root)))

(defun my/treemacs-root-name (fn path _name)
  "Display PATH using a sensible label instead of its default NAME."
  (funcall fn path (my/treemacs-root-label path))
  (my/treemacs--update-header)
  (my/treemacs--expand-root))

(defun my/treemacs--current-root ()
  "Return the current Treemacs project root, if any."
  (when-let* ((project (car (treemacs-workspace->projects
                             (treemacs-current-workspace)))))
    (treemacs-project->path project)))

(defun my/treemacs--current-root-parent ()
  "Return the parent directory of the current Treemacs root, if any."
  (when-let* ((root (my/treemacs--current-root)))
    (unless (string= root "/")
      (directory-file-name (file-name-directory (directory-file-name root))))))

(defun my/treemacs--update-header ()
  "Show the parent of the current root in the Treemacs header."
  (when-let* ((buffer (treemacs-get-local-buffer)))
    (with-current-buffer buffer
      (setq header-line-format
            (when (my/treemacs--current-root-parent)
              treemacs-user-header-line-format)))))

(defun my/treemacs--expand-root ()
  "Ensure the current project root node is expanded."
  (when-let* ((buffer (treemacs-get-local-buffer)))
    (with-current-buffer buffer
      (when-let* ((project (car (treemacs-workspace->projects
                                 (treemacs-current-workspace))))
                  (position (treemacs-project->position project)))
        (save-excursion
          (goto-char position)
          (unless (treemacs-is-node-expanded? position)
            (treemacs--expand-root-node position)))))))

(defun my/treemacs-path-header ()
  "Return a clickable header showing the parent of the current root."
  (when-let* ((parent (my/treemacs--current-root-parent)))
    (let ((map (make-sparse-keymap)))
      (define-key map [header-line mouse-1]
        (lambda (event)
          (interactive "e")
          (select-window (posn-window (event-start event)))
          (my/treemacs-root-up)))
      (propertize (concat " " parent " ")
                  'face 'treemacs-directory-face
                  'mouse-face 'highlight
                  'help-echo "Go to parent directory"
                  'local-map map))))

(defun my/treemacs-root-up (&optional _)
  "Move to the root resolved from the parent of the current root.
Keep the previous root visible and expanded."
  (interactive)
  (when-let* ((project (car (treemacs-workspace->projects
                             (treemacs-current-workspace))))
              (old-root (treemacs-project->path project)))
    (unless (string= old-root "/")
      (let* ((parent (directory-file-name (file-name-directory old-root)))
             (new-root (my/treemacs-root-for-path parent)))
        (unless (string= old-root new-root)
          (setq my/treemacs-manual-root new-root
                my/treemacs-manual-root-buffer (my/treemacs--anchor-buffer))
          (treemacs-do-remove-project-from-workspace
           project :ignore-last-project-restriction)
          (treemacs--reset-dom)
          (treemacs-do-add-project-to-workspace
           new-root (my/treemacs-root-label new-root))
          (my/treemacs--expand-root)
          (when (treemacs-goto-file-node old-root)
            (when-let* ((button (treemacs-current-button)))
              (when (eq 'dir-node-closed (treemacs-button-get button :state))
                (treemacs-toggle-node))))
          (my/treemacs--update-header))))))

(defun my/treemacs-select-window (n)
  "Select window N, with Treemacs always being window 1."
  (interactive "p")
  (if (= n 1)
      (progn
        (require 'treemacs)
        (unless (treemacs-get-local-window)
          (treemacs-select-window))
        (when-let* ((window (treemacs-get-local-window)))
          (select-window window)))
    (let ((window (nth (- n 2) (my/treemacs--editor-windows))))
      (if window
          (select-window window)
        (user-error "No window %d" n)))))

(defun my/treemacs-mouse-horizontal-split (event)
  "Open the node clicked in EVENT in a horizontal split."
  (interactive "e")
  (let ((posn (event-start event)))
    (select-window (posn-window posn))
    (goto-char (posn-point posn))
    (when (region-active-p)
      (keyboard-quit))
    (treemacs-visit-node-horizontal-split))
  (treemacs--evade-image))

(defun my/treemacs-switch-to-buffer-advice (fn buffer &optional norecord force-same-window)
  "Run FN in the main editor window when switching from Treemacs."
  (if (bound-and-true-p treemacs--in-this-buffer)
      (let ((window (or (get-mru-window (selected-frame) nil :not-selected)
                        (car (my/treemacs--editor-windows)))))
        (if window
            (progn
              (select-window window)
              (funcall fn buffer norecord force-same-window))
          (funcall fn buffer norecord force-same-window)))
    (funcall fn buffer norecord force-same-window)))

(unless (advice-member-p #'my/treemacs-switch-to-buffer-advice 'switch-to-buffer)
  (advice-add 'switch-to-buffer :around #'my/treemacs-switch-to-buffer-advice))

(defun my/treemacs-silence-processes ()
  "Make Treemacs child processes not block Emacs exit."
  (dolist (process (process-list))
    (when (ignore-errors (string-prefix-p "Treemacs " (process-name process)))
      (set-process-query-on-exit-flag process nil))))

(defun my/treemacs-no-query-on-exit (fn &rest args)
  "Create a process and disable exit queries for Treemacs processes."
  (let ((process (apply fn args)))
    (when (and process
               (ignore-errors (string-prefix-p "Treemacs " (process-name process))))
      (set-process-query-on-exit-flag process nil))
    process))

(unless (advice-member-p #'my/treemacs-no-query-on-exit 'make-process)
  (advice-add 'make-process :around #'my/treemacs-no-query-on-exit))
(unless (advice-member-p #'my/treemacs-no-query-on-exit 'start-process)
  (advice-add 'start-process :around #'my/treemacs-no-query-on-exit))

(defun my/treemacs-kill-processes ()
  "Kill any remaining Treemacs child processes."
  (dolist (process (process-list))
    (when (ignore-errors (string-prefix-p "Treemacs " (process-name process)))
      (ignore-errors (delete-process process)))))

(my/treemacs-silence-processes)
(add-hook 'kill-emacs-hook #'my/treemacs-kill-processes)

(defun my/treemacs-disable-line-numbers ()
  "Disable line numbers in the Treemacs buffer."
  (display-line-numbers-mode -1)
  (setq-local display-line-numbers nil)
  (setq-local which-func-mode nil))

(defun my/treemacs-start ()
  "Start Treemacs, seeding an empty workspace with the current root."
  (require 'treemacs)
  (unless (treemacs-get-local-window)
    (when (treemacs-workspace->is-empty?)
      (when-let* ((root (my/treemacs-root)))
        (treemacs-add-project-to-workspace root (my/treemacs-root-label root))))
    (treemacs-start-on-boot)
    (my/treemacs--expand-root)
    (my/treemacs--update-header)))

(use-package treemacs
  :ensure t
  :defer t
  :config
  (setq treemacs-position 'left
        treemacs-width 35
        treemacs-display-in-side-window t
        treemacs-no-delete-other-windows t
        treemacs-is-never-other-window t
        treemacs-project-follow-into-home t
        treemacs-expand-after-init nil
        treemacs-user-header-line-format
        '("%e" (:eval (my/treemacs-path-header)))
        treemacs--find-user-project-functions (list #'my/treemacs-root))
  (unless (advice-member-p #'my/treemacs-root-name 'treemacs--show-single-project)
    (advice-add 'treemacs--show-single-project :around #'my/treemacs-root-name))
  (add-hook 'treemacs-mode-hook #'my/treemacs-disable-line-numbers)
  (add-hook 'treemacs-post-buffer-init-hook #'my/treemacs--update-header)
  (add-hook 'treemacs-post-buffer-init-hook #'my/treemacs--expand-root)
  (treemacs-follow-mode 1)
  (treemacs-project-follow-mode 1)
  (treemacs-filewatch-mode 1)
  (when (executable-find "git")
    (treemacs-git-mode 'simple))
  (treemacs-run-in-every-buffer
   (setq header-line-format treemacs-user-header-line-format)))

(use-package treemacs-magit
  :after (treemacs magit)
  :ensure t)

(defun my/treemacs-start-on-client-frame ()
  "Start Treemacs in a frame created or reused by emacsclient.
Wait until the client has finished switching to its buffers, so the
Treemacs side window does not get reused for a file opened by the client."
  (let ((frame (selected-frame)))
    (run-at-time
     0 nil
     (lambda ()
       (when (frame-live-p frame)
         (with-selected-frame frame
           (my/treemacs-start)))))))

(if (daemonp)
    (add-hook 'server-after-make-frame-hook
              #'my/treemacs-start-on-client-frame)
  (add-hook 'emacs-startup-hook #'my/treemacs-start))

(provide 'personal-treemacs)
;;; personal-treemacs.el ends here
