;;; emacs-solo-icons-ibuffer.el --- File type icons for ibuffer  -*- lexical-binding: t; -*-
;;
;; Author: Rahul Martim Juliato
;; URL: https://github.com/LionyxML/emacs-solo
;; Package-Requires: ((emacs "31.1"))
;; Keywords: faces, convenience
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:
;;
;; Adds a custom icon column to ibuffer that shows file type or
;; mode-based icons for each buffer.

;;; Code:

(use-package emacs-solo-icons-ibuffer
  :if (memq 'ibuffer emacs-solo-icon-modules)
  :ensure nil
  :no-require t
  :defer t
  :init
  (define-ibuffer-column icon
    (:name " ")
    (emacs-solo/buffer-icon buffer))

  ;; Update ibuffer formats
  (setq ibuffer-formats
        '((mark modified read-only locked " "
                (icon 2 2 :left) " "
                (name 30 30 :left :elide) " "
                (size 9 -1 :right) " "
                (mode 16 16 :left :elide) " "
                filename-and-process))))

(provide 'emacs-solo-icons-ibuffer)
;;; emacs-solo-icons-ibuffer.el ends here
