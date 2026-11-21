;;; treemacs.el --- Treemacs sidebar rooted at Git/home/root -*- lexical-binding: t; -*-

(require 'vc-git)

(declare-function treemacs-add-project-to-workspace "treemacs-interface" (path &optional name))
(declare-function treemacs-workspace->is-empty? "treemacs-workspaces" ())
(declare-function treemacs-start-on-boot "treemacs" (&optional focus-treemacs))
(declare-function treemacs--show-single-project "treemacs-rendering" (path name))

(defvar treemacs--find-user-project-functions)
(defvar treemacs-project-follow-into-home)

(defun my/treemacs-root ()
  "Return the Treemacs root for the current buffer.
Use the current Git repository when inside one, otherwise $HOME when
inside it, otherwise /."
  (unless (minibufferp)
    (let* ((file (expand-file-name (or (buffer-file-name) default-directory)))
           (git-root (ignore-errors (vc-git-root file)))
           (home (expand-file-name "~/")))
      (cond
       (git-root
        (directory-file-name (expand-file-name git-root)))
       ((file-in-directory-p file home)
        (directory-file-name home))
       (t "/")))))

(defun my/treemacs-root-label (root)
  "Return the label to display for ROOT."
  (cond
   ((string= root "/") "/")
   ((string= root (directory-file-name (expand-file-name "~/"))) "~")
   (t (file-name-nondirectory root))))

(defun my/treemacs-root-name (fn path _name)
  "Display PATH using a sensible label instead of its default NAME."
  (funcall fn path (my/treemacs-root-label path)))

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
        treemacs--find-user-project-functions (list #'my/treemacs-root))
  (unless (advice-member-p #'my/treemacs-root-name 'treemacs--show-single-project)
    (advice-add 'treemacs--show-single-project :around #'my/treemacs-root-name))
  (treemacs-follow-mode 1)
  (treemacs-project-follow-mode 1)
  (treemacs-filewatch-mode 1)
  (when (executable-find "git")
    (if (executable-find "python3")
        (treemacs-git-mode 'deferred)
      (treemacs-git-mode 'simple))))

(use-package treemacs-magit
  :after (treemacs magit)
  :ensure t)

(add-hook 'emacs-startup-hook #'my/treemacs-start)

(provide 'personal-treemacs)
;;; treemacs.el ends here
