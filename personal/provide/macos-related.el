;; -*- lexical-binding: t; -*-
;;; MACOS
(defun macos-terminal-here ()
  (interactive)
  (shell-command "open -a Terminal ."))

(defun macos-finder-here ()
  (interactive)
  (shell-command "open ."))

(defun macos-cmux-here ()
  (interactive)
  (shell-command
   (concat "/Applications/cmux.app/Contents/Resources/bin/cmux "
           (shell-quote-argument (expand-file-name default-directory)))))

(provide 'macos-related)
