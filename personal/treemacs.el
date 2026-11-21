;;; treemacs.el --- Treemacs sidebar rooted at Git/home/root -*- lexical-binding: t; -*-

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

(defun my/treemacs-root ()
  "Return the Treemacs root for the current buffer.
Use the current Git repository when inside one, otherwise $HOME when
inside it, otherwise /."
  (unless (minibufferp)
    (if (and my/treemacs-manual-root
             (eq (current-buffer) my/treemacs-manual-root-buffer))
        my/treemacs-manual-root
      (setq my/treemacs-manual-root nil
            my/treemacs-manual-root-buffer nil)
      (let* ((file (expand-file-name (or (buffer-file-name) default-directory)))
             (git-root (ignore-errors (vc-git-root file)))
             (home (expand-file-name "~/")))
        (cond
         (git-root
          (directory-file-name (expand-file-name git-root)))
         ((file-in-directory-p file home)
          (directory-file-name home))
         (t "/"))))))

(defun my/treemacs-root-label (root)
  "Return the label to display for ROOT."
  (cond
   ((string= root "/") "/")
   ((string= root (directory-file-name (expand-file-name "~/"))) "~")
   (t (file-name-nondirectory root))))

(defun my/treemacs-root-name (fn path _name)
  "Display PATH using a sensible label instead of its default NAME."
  (funcall fn path (my/treemacs-root-label path))
  (my/treemacs--update-header))

(defun my/treemacs--above-root-p ()
  "Return non-nil when the Treemacs root is not /."
  (when-let* ((project (car (treemacs-workspace->projects
                             (treemacs-current-workspace))))
              (root (treemacs-project->path project)))
    (not (string= root "/"))))

(defun my/treemacs--update-header ()
  "Show the `..' header only when there is a parent directory."
  (when-let* ((buffer (treemacs-get-local-buffer)))
    (with-current-buffer buffer
      (setq header-line-format
            (when (my/treemacs--above-root-p)
              treemacs-user-header-line-format)))))

(defun my/treemacs-dotdot-header ()
  "Return a clickable `..' header for Treemacs when not at /."
  (when (my/treemacs--above-root-p)
    (let ((map (make-sparse-keymap)))
      (define-key map [header-line mouse-1]
        (lambda (event)
          (interactive "e")
          (select-window (posn-window (event-start event)))
          (my/treemacs-root-up)))
      (propertize " .. "
                  'face 'treemacs-directory-face
                  'mouse-face 'highlight
                  'help-echo "Go to parent directory"
                  'local-map map))))

(defun my/treemacs-root-up (&optional _)
  "Move the Treemacs root one directory up."
  (interactive)
  (when-let* ((project (car (treemacs-workspace->projects
                             (treemacs-current-workspace))))
              (old-root (treemacs-project->path project)))
    (unless (string= old-root "/")
      (let ((new-root (directory-file-name (file-name-directory old-root)))
            (anchor (my/treemacs--anchor-buffer)))
        (setq my/treemacs-manual-root new-root
              my/treemacs-manual-root-buffer anchor)
        (goto-char (treemacs-project->position project))
        (treemacs-root-up)
        (my/treemacs--update-header)))))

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

(defun my/treemacs--make-window-selector (n)
  "Return a command that selects Treemacs window number N."
  (lambda ()
    (interactive)
    (my/treemacs-select-window n)))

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

(defun my/treemacs-disable-line-numbers ()
  "Disable line numbers in the Treemacs buffer."
  (display-line-numbers-mode -1)
  (setq-local display-line-numbers nil))

(defun my/treemacs-start ()
  "Start Treemacs, seeding an empty workspace with the current root."
  (require 'treemacs)
  (when (treemacs-workspace->is-empty?)
    (when-let* ((root (my/treemacs-root)))
      (treemacs-add-project-to-workspace root (my/treemacs-root-label root))))
  (treemacs-start-on-boot))

(use-package treemacs
  :ensure t
  :defer t
  :bind (("s-e" . treemacs-select-window))
  :config
  (setq treemacs-position 'left
        treemacs-width 35
        treemacs-display-in-side-window t
        treemacs-no-delete-other-windows t
        treemacs-is-never-other-window t
        treemacs-project-follow-into-home t
        treemacs-user-header-line-format
        '("%e" (:eval (my/treemacs-dotdot-header)))
        treemacs--find-user-project-functions (list #'my/treemacs-root))
  (unless (advice-member-p #'my/treemacs-root-name 'treemacs--show-single-project)
    (advice-add 'treemacs--show-single-project :around #'my/treemacs-root-name))
  (add-hook 'treemacs-mode-hook #'my/treemacs-disable-line-numbers)
  (add-hook 'treemacs-post-buffer-init-hook #'my/treemacs--update-header)
  (define-key treemacs-mode-map [mouse-1] #'treemacs-single-click-expand-action)
  (define-key treemacs-mode-map [M-mouse-1] #'my/treemacs-mouse-horizontal-split)
  (define-key treemacs-mode-map (kbd "M-H") #'my/treemacs-root-up)
  (treemacs-follow-mode 1)
  (treemacs-project-follow-mode 1)
  (treemacs-filewatch-mode 1)
  (when (executable-find "git")
    (if (executable-find "python3")
        (treemacs-git-mode 'deferred)
      (treemacs-git-mode 'simple)))
  (treemacs-run-in-every-buffer
   (setq header-line-format treemacs-user-header-line-format)))

(use-package treemacs-magit
  :after (treemacs magit)
  :ensure t)

(dolist (n (number-sequence 1 9))
  (global-set-key (kbd (format "s-%d" n))
                  (my/treemacs--make-window-selector n)))

(add-hook 'emacs-startup-hook #'my/treemacs-start)

(provide 'personal-treemacs)
;;; treemacs.el ends here
