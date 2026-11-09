;; -*- lexical-binding: t; -*-
;;; LINUX
;;; Counterpart of macos-related.el for the Linux/KDE desktop.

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
    (start-process "seance-here" nil "sh" "-c"
      (concat
       "seance ctl ping >/dev/null 2>&1 || { seance >/dev/null 2>&1 & sleep 1; }
id=$(seance ctl --json new-workspace | sed -n 's/.*\"id\"[^0-9]*\\([0-9][0-9]*\\).*/\\1/p')
if [ -n \"$id\" ]; then
  sleep 0.2
  seance ctl --workspace \"$id\" send \"cd " dir "\"
  seance ctl --workspace \"$id\" send-key enter
  seance ctl select-workspace \"$id\"
fi"))))

(provide 'linux-related)
