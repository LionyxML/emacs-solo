;;; emacs-solo-mode-line.el --- Custom mode-line format and configuration  -*- lexical-binding: t; -*-
;;
;; Author: Rahul Martim Juliato
;; URL: https://github.com/LionyxML/emacs-solo
;; Package-Requires: ((emacs "31.1"))
;; Keywords: faces, convenience
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:
;;
;; Customizes the mode-line format with a compact layout including
;; shortened VC branch names, project info, and hidden minor modes.

;;; Code:

(use-package emacs-solo-mode-line
  :ensure nil
  :no-require t
  :defer t
  :init
  (defun emacs-solo/mode-line-glyph-p (char)
    "Non-nil when CHAR is displayable and mode-line icons are enabled."
    (and (memq 'mode-line emacs-solo-icon-modules)
         (char-displayable-p char)))

  ;; Shorten big branches names
  (defun emacs-solo/shorten-vc-mode (vc)
    "Shorten VC string to at most 20 characters.
Replacing `Git-' with a branch symbol."
    (let* ((vc (replace-regexp-in-string "^ Git[:-]"
                                         (if (emacs-solo/mode-line-glyph-p ?) "  " "Git: ")
                                         vc))) ;; Options:   ᚠ ⎇
      (if (> (length vc) 20)
          (concat (substring vc 0 20)
                  (if (char-displayable-p ?…) "…" "..."))
        vc)))

  (defun emacs-solo/mode-line-icon (icon face)
    "ICON and a space with FACE, when displayable and mode-line icons are on."
    (if (and icon
             (not (string-empty-p icon))
             (emacs-solo/mode-line-glyph-p (string-to-char icon)))
        (propertize (concat icon " ") 'face face)
      ""))

  (defun emacs-solo/mode-line-escape (string)
    "STRING with `%' doubled, keeping its text properties (faces, keymaps)."
    (replace-regexp-in-string "%" (lambda (match) (concat match match)) string t t))

  (defun emacs-solo/mode-line-group (side separator icon construct)
    "CONSTRUCT after SEPARATOR, or as a pill led by ICON under `emacs-solo/pills-mode'.
Pills are one space apart and spaced away from the mode-line edge on
SIDE (`left' or `right'); those of unselected windows are dimmed."
    (if (bound-and-true-p emacs-solo/pills-mode)
        (let ((text (string-trim (format-mode-line construct)))
              (active (mode-line-window-selected-p)))
          (if (string-empty-p text)
              ""
            (let ((pill (emacs-solo/pill (if active 'emacs-solo-pills-surface-face 'emacs-solo-pills-inactive-face)
                                         (concat (emacs-solo/mode-line-icon
                                                  icon (if active 'emacs-solo-pills-index-face 'emacs-solo-pills-inactive-face))
                                                 text))))
              (emacs-solo/mode-line-escape (if (eq side 'left) (concat pill " ") (concat " " pill))))))
      (list separator construct)))

  (defun emacs-solo/mode-line-edge ()
    "Left edge spaces; under `emacs-solo/pills-mode' they are raised up and
down, padding the mode-line above and below the pills."
    (if (bound-and-true-p emacs-solo/pills-mode)
        (concat (propertize " " 'display '(raise 0.1))
                (propertize " " 'display '(raise -0.1)))
      "  "))

  (defun emacs-solo/mode-line-buffer-identification ()
    "`mode-line-buffer-identification', named like the tabs under `emacs-solo/pills-mode'."
    (if (bound-and-true-p emacs-solo/pills-mode)
        (emacs-solo/mode-line-escape
         (emacs-solo/pills-buffer-label
          (string-trim (format-mode-line mode-line-buffer-identification))))
      mode-line-buffer-identification))

  (defun emacs-solo/mode-line-misc-info ()
    "`mode-line-misc-info', without Eglot's entry under `emacs-solo/pills-mode'.
Eglot gets its own pill there, see `emacs-solo/mode-line-eglot'."
    (if (bound-and-true-p emacs-solo/pills-mode)
        (seq-remove (lambda (entry) (eq (car-safe entry) 'eglot--managed-mode))
                    mode-line-misc-info)
      mode-line-misc-info))

  (defun emacs-solo/mode-line-eglot ()
    "Eglot glyph followed by its error, pending requests and progress.
The glyph keeps `eglot-mode-line-menu' properties, so it opens Eglot's menu."
    (emacs-solo/mode-line-escape
     (string-join (seq-remove #'string-empty-p
                              (cons (if (emacs-solo/mode-line-glyph-p ?\uf1e6)
                                        (apply #'propertize "\uf1e6"
                                               (text-properties-at 0 eglot-mode-line-menu))
                                      eglot-mode-line-menu)
                                    (mapcar #'format-mode-line
                                            '(eglot-mode-line-error
                                              eglot-mode-line-pending-requests
                                              eglot-mode-line-progress))))
                  " ")))

  ;; Formats mode-line, each group becomes a pill under `emacs-solo/pills-mode'
  (setq-default mode-line-format
                '("%e"
                  (:eval (emacs-solo/mode-line-edge))
                  (:eval (emacs-solo/mode-line-group
                          'left "" "\uf1de"
                          '(""
                            (emacs-solo/pills-mode
                             ""
                             (:propertize
                              (:eval (if (emacs-solo/mode-line-glyph-p ?λ) "λ  " "   "))
                              face font-lock-keyword-face))
                            mode-line-mule-info mode-line-client mode-line-modified mode-line-remote)))
                  (:eval (emacs-solo/mode-line-group
                          'left "" (emacs-solo/buffer-icon (current-buffer))
                          '("" mode-line-frame-identification
                            (:eval (emacs-solo/mode-line-buffer-identification)))))
                  (:eval (emacs-solo/mode-line-group 'left "   " "\uf124" 'mode-line-position))
                  mode-line-format-right-align
                  (:eval (emacs-solo/mode-line-group
                          'right "  " "\uf401" '(project-mode-line project-mode-line-format)))
                  (:eval (emacs-solo/mode-line-group
                          'right "  " nil '(vc-mode (:eval (emacs-solo/shorten-vc-mode vc-mode)))))
                  (:eval (emacs-solo/mode-line-group 'right "  " "\ueac4" 'mode-line-modes))
                  (:eval (emacs-solo/mode-line-group
                          'right "" nil '(:eval (emacs-solo/mode-line-misc-info))))
                  (:eval (emacs-solo/mode-line-group
                          'right "" nil '(emacs-solo/pills-mode
                                          (eglot--managed-mode (:eval (emacs-solo/mode-line-eglot))))))
                  "  ")
                project-mode-line t
                mode-line-buffer-identification '(" %b")
                mode-line-position-column-line-format '(" %l:%c"))

  (setq mode-line-modes-delimiters '("" . ""))

  (setq mode-line-collapse-minor-modes
        '(abbrev-mode
          auto-revert-mode
          eldoc-mode
          flyspell-mode
          smooth-scroll-mode
          outline-minor-mode
          completion-preview-mode
          which-key-mode))

  (defvar emacs-solo-hidden-minor-modes mode-line-collapse-minor-modes)

  (defun emacs-solo/purge-minor-modes ()
    (interactive)
    (dolist (x emacs-solo-hidden-minor-modes nil)
      (let ((trg (cdr (assoc x minor-mode-alist))))
        (when trg
          (setcar trg "")))))

  (add-hook 'after-change-major-mode-hook 'emacs-solo/purge-minor-modes))

(provide 'emacs-solo-mode-line)
;;; emacs-solo-mode-line.el ends here
