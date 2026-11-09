;; -*- lexical-binding: t; -*-
;;; LINUX
;;; Counterpart of macos-related.el for the Linux/KDE desktop.

(defvar linux-related--dir
  (file-name-directory (or load-file-name buffer-file-name))
  "Directory of this file, used to locate bundled scripts.")

(defun linux-raise-seance-window ()
  "Give the Seance window keyboard focus at the window-manager level.
KWin's plain D-Bus interface has no activate method on Plasma 6, so we
run a tiny KWin scripting-console script that sets activeWindow."
  (interactive)
  (let ((script (expand-file-name "raise-seance.js" linux-related--dir))
        (name (format "emacs-raise-seance-%d" (random 100000000))))
    (start-process "kwin-raise-seance" nil "sh" "-c"
      (format (concat
               "qdbus org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript '%s' %s >/dev/null; "
               "qdbus org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null; "
               "qdbus org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript %s >/dev/null")
              script name name))))

(defun linux-filemanager-here ()
  (interactive)
  (start-process "dolphin" nil "dolphin" (expand-file-name default-directory)))

(defun linux-terminal-here ()
  (interactive)
  (start-process "konsole" nil "konsole"
                 "--workdir" (expand-file-name default-directory)))

(defun linux-seance-here ()
  "Create a seance workspace cd'd into the current directory.
Starts a seance instance first if none is running."
  (interactive)
  (let ((dir (shell-quote-argument (expand-file-name default-directory))))
    (let ((proc (start-process "seance-here" nil "sh" "-c"
                (concat
                 "seance ctl ping >/dev/null 2>&1 || { seance >/dev/null 2>&1 & sleep 1; }
id=$(seance ctl --json new-workspace | sed -n 's/.*\"id\"[^0-9]*\\([0-9][0-9]*\\).*/\\1/p')
if [ -n \"$id\" ]; then
  sleep 0.2
  seance ctl --workspace \"$id\" send \"cd " dir "\"
  seance ctl --workspace \"$id\" send-key enter
  seance ctl select-workspace \"$id\"
fi"))))
      (set-process-sentinel proc
        (lambda (_p _e) (ignore-errors (linux-raise-seance-window)))))))

(provide 'linux-related)
