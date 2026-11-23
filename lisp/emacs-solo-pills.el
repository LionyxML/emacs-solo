;;; emacs-solo-pills.el --- Rounded pill look for the tab bar and mode-line  -*- lexical-binding: t; -*-
;;
;; Author: Rahul Martim Juliato
;; URL: https://github.com/LionyxML/emacs-solo
;; Package-Requires: ((emacs "31.1"))
;; Keywords: faces, convenience
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:
;;
;; `emacs-solo/pills-mode' draws the tab bar and the mode-line groups
;; as rounded pills over bars with no background of their own.
;;
;; Tab bar: the current group as an accent pill, the current tab as a
;; pill with its number and name, other tabs as dim text and
;; CPU/RAM usage and `global-mode-string' (the clock) as a pill on the
;; right.
;;
;; Mode-line: same content as `emacs-solo-mode-line', each group of
;; the selected window wrapped in a pill (see
;; `emacs-solo/mode-line-group').
;;
;; Colors come from the active Modus based theme palette (every
;; emacs-solo theme), falling back to plain faces under other themes.
;; Pill ends are rounded and the group gets its terminal glyph when the
;; Nerd Font glyphs can be displayed, pills are square otherwise.
;;
;; Enabled at startup by `emacs-solo-enable-pills'.

;;; Code:

(use-package emacs-solo-pills
  :ensure nil
  :no-require t
  :defer t
  :init
  (require 'color)
  (require 'time)
  (require 'emacs-solo-icons)

  (deftheme emacs-solo-pills
    "Flat tab bar and mode-line faces under the emacs-solo pills.")

  (defface emacs-solo-pills-accent-face '((t :inherit mode-line))
    "Pill of the current tab group."
    :group 'emacs-solo)
  (defface emacs-solo-pills-surface-face '((t :inherit mode-line))
    "Pill of the current tab, the clock and the mode-line groups."
    :group 'emacs-solo)
  (defface emacs-solo-pills-index-face '((t :inherit mode-line))
    "Number of the current tab and the icons of the active pills."
    :group 'emacs-solo)
  (defface emacs-solo-pills-inactive-face '((t :inherit mode-line-inactive))
    "Mode-line groups of the windows that are not selected."
    :group 'emacs-solo)

  ;;; --- COLORS
  (defun emacs-solo/pills-color (key face attribute)
    "Color KEY of the active Modus palette, else FACE's ATTRIBUTE."
    (or (and (fboundp 'modus-themes-get-current-theme)
             (modus-themes-get-current-theme)
             (let ((color (ignore-errors (modus-themes-get-color-value key))))
               (and (stringp color) color)))
        (face-attribute face attribute nil 'default)))

  (defun emacs-solo/pills-mix (from to amount)
    "Color AMOUNT of the way from FROM to TO, or TO if either is no color."
    (let ((a (ignore-errors (color-name-to-rgb from)))
          (b (ignore-errors (color-name-to-rgb to))))
      (if (and a b)
          (apply #'color-rgb-to-hex (append (color-blend b a amount) '(2)))
        to)))

  (defun emacs-solo/pills-set-faces ()
    "Derive the pill faces from the current theme and put them on top."
    (let* ((bg (emacs-solo/pills-color 'bg-main 'default :background))
           (fg (emacs-solo/pills-color 'fg-main 'default :foreground))
           (dim (emacs-solo/pills-mix bg fg 0.45))
           (border (face-foreground 'vertical-border nil 'default))
           (flat '(:background unspecified :box nil :overline nil :underline nil)))
      (custom-theme-set-faces
       'emacs-solo-pills
       `(mode-line ((t ,@flat)))
       `(mode-line-active ((t ,@flat)))
       `(mode-line-inactive ((t ,@flat)))
       `(tab-bar ((t ,@flat :foreground ,fg)))
       `(tab-bar-tab ((t ,@flat :foreground ,fg)))
       `(tab-bar-tab-inactive ((t ,@flat :foreground ,dim)))
       `(tab-bar-tab-group-current ((t ,@flat)))
       `(tab-bar-tab-group-inactive ((t ,@flat :foreground ,dim)))
       `(emacs-solo-pills-accent-face
         ((t :background ,(emacs-solo/pills-color 'keyword 'font-lock-keyword-face :foreground)
             :foreground ,bg :weight bold)))
       `(emacs-solo-pills-surface-face
         ((t :background ,(emacs-solo/pills-mix bg fg 0.11) :foreground ,fg)))
       `(emacs-solo-pills-index-face
         ((t :foreground ,(emacs-solo/pills-color 'accent-0 'link :foreground) :weight bold)))
       `(window-divider ((t :foreground ,border)))
       `(window-divider-first-pixel ((t :foreground ,border)))
       `(window-divider-last-pixel ((t :foreground ,border)))
       `(emacs-solo-pills-inactive-face
         ((t :background ,(emacs-solo/pills-mix bg fg 0.06) :foreground ,dim))))
      (enable-theme 'emacs-solo-pills)))

  (defun emacs-solo/pills-follow-theme (theme)
    "Re-derive the pill faces when a real THEME other than ours changes.
`user' is skipped: `enable-theme' re-enables it after every theme."
    (unless (memq theme '(user emacs-solo-pills))
      (emacs-solo/pills-set-faces)))

  ;;; --- PILL
  (defun emacs-solo/pills-icon (char fallback &optional face)
    "CHAR and a space with FACE when displayable, FALLBACK otherwise."
    (if (char-displayable-p char)
        (propertize (concat (string char) " ") 'face face)
      fallback))

  (defun emacs-solo/pills-glyph-p (char)
    "Non-nil when CHAR is a Nerd Font (private use) glyph.
Those are drawn wider than their cell and need a space after them."
    (or (<= #xe000 char #xf8ff) (>= char #xf0000)))

  (defun emacs-solo/pill (face text)
    "TEXT as a pill with FACE's background; TEXT keeps its own faces on top."
    (let* ((round (char-displayable-p ?\ue0b6))
           (cap-face (if round `(:foreground ,(face-background face nil t)) face))
           (body (if (and (not (string-empty-p text))
                          (emacs-solo/pills-glyph-p (aref text (1- (length text)))))
                     (concat text " ")
                   (copy-sequence text))))
      (add-face-text-property 0 (length body) face t body)
      (concat (propertize (if round "\ue0b6" " ") 'face cap-face)
              body
              (propertize (if round "\ue0b4" " ") 'face cap-face))))

;;; --- SYSTEM STATS
  ;;
  ;; CPU and RAM usage, sampled by an async job every
  ;; `emacs-solo-pills-sysstat-interval' seconds, the same way as the
  ;; tmux sysstat script: ps on macOS, tick deltas on GNU/Linux and
  ;; FreeBSD (first sample shows no CPU yet).
  (defcustom emacs-solo-pills-sysstat-interval 5
    "Seconds between CPU/RAM samples on the tab bar, nil to hide them."
    :type '(choice (const :tag "Hidden" nil) integer)
    :group 'emacs-solo)

  (defvar emacs-solo--pills-sysstat nil
    "Last sample as (CPU . MEM) percentages, either may be nil.")
  (defvar emacs-solo--pills-ticks nil
    "Previous (TOTAL . IDLE) CPU ticks, for the tick delta.")
  (defvar emacs-solo--pills-sysstat-timer nil)
  (defvar emacs-solo--pills-sysstat-process nil)

  (defun emacs-solo/pills-number (regexp text)
    "First group of REGEXP in TEXT as a number, or 0."
    (if (string-match regexp text)
        (string-to-number (match-string 1 text))
      0))

  (defun emacs-solo/pills-cpu-from-ticks (total idle)
    "CPU usage since the previous TOTAL and IDLE ticks, nil on the first call."
    (let ((prev emacs-solo--pills-ticks))
      (setq emacs-solo--pills-ticks (cons total idle))
      (when-let* ((prev)
                  (dt (- total (car prev)))
                  ((> dt 0)))
        (/ (* 100.0 (- dt (- idle (cdr prev)))) dt))))

  (defun emacs-solo/pills-parse-darwin (text)
    "(CPU . MEM) from ps %cpu lines, a blank line, hw.memsize and vm_stat."
    (pcase-let* ((`(,ps ,vm) (split-string text "\n\n"))
                 (cpu (apply #'+ (mapcar #'string-to-number (split-string ps))))
                 (page (emacs-solo/pills-number "page size of \\([0-9]+\\)" vm))
                 (pages (- (+ (emacs-solo/pills-number "^Anonymous pages: *\\([0-9]+\\)" vm)
                              (emacs-solo/pills-number "^Pages wired down: *\\([0-9]+\\)" vm)
                              (emacs-solo/pills-number "^Pages occupied by compressor: *\\([0-9]+\\)" vm))
                           (emacs-solo/pills-number "^Pages purgeable: *\\([0-9]+\\)" vm))))
      (cons (/ cpu (num-processors))
            (/ (* 100.0 pages page) (string-to-number vm)))))

  (defun emacs-solo/pills-parse-linux (text)
    "(CPU . MEM) from /proc/stat followed by /proc/meminfo."
    (let* ((ticks (mapcar #'string-to-number
                          (seq-take (cdr (split-string (car (split-string text "\n")))) 7)))
           (total (emacs-solo/pills-number "^MemTotal: *\\([0-9]+\\)" text))
           (available (emacs-solo/pills-number "^MemAvailable: *\\([0-9]+\\)" text)))
      (cons (emacs-solo/pills-cpu-from-ticks (apply #'+ ticks) (+ (nth 3 ticks) (nth 4 ticks)))
            (and (> total 0) (/ (* 100.0 (- total available)) total)))))

  (defun emacs-solo/pills-parse-freebsd (text)
    "(CPU . MEM) from kern.cp_time and the active, wire, laundry, page counts."
    (pcase-let* ((`(,cp . ,counts) (split-string text "\n" t))
                 (ticks (mapcar #'string-to-number (split-string cp)))
                 (`(,active ,wire ,laundry ,page) (mapcar #'string-to-number counts)))
      (cons (emacs-solo/pills-cpu-from-ticks (apply #'+ ticks) (nth 4 ticks))
            (/ (* 100.0 (+ active wire laundry)) page))))

  (defconst emacs-solo--pills-sysstat-sources
    '((darwin "ps -A -o %cpu=; echo; sysctl -n hw.memsize; vm_stat"
              emacs-solo/pills-parse-darwin)
      (berkeley-unix "sysctl -n kern.cp_time vm.stats.vm.v_active_count vm.stats.vm.v_wire_count vm.stats.vm.v_laundry_count vm.stats.vm.v_page_count"
                     emacs-solo/pills-parse-freebsd)
      (gnu/linux "cat /proc/stat /proc/meminfo"
                 emacs-solo/pills-parse-linux))
    "Shell command and output parser per `system-type'.")

  (defun emacs-solo/pills-sysstat-sample ()
    "Start one async sample, unless the previous one is still running."
    (when-let* ((source (alist-get system-type emacs-solo--pills-sysstat-sources))
                ((not (process-live-p emacs-solo--pills-sysstat-process))))
      (pcase-let ((`(,command ,parser) source))
        (setq emacs-solo--pills-sysstat-process
              (make-process
               :name "emacs-solo-pills-sysstat"
               :buffer (generate-new-buffer " *emacs-solo-pills-sysstat*")
               :command (list "sh" "-c" command)
               :connection-type 'pipe
               :noquery t
               :sentinel
               (lambda (proc _event)
                 (unless (process-live-p proc)
                   (let ((buffer (process-buffer proc)))
                     (when (zerop (process-exit-status proc))
                       (setq emacs-solo--pills-sysstat
                             (ignore-errors
                               (funcall parser (with-current-buffer buffer (buffer-string)))))
                       (force-mode-line-update t))
                     (kill-buffer buffer)))))))))

  (defun emacs-solo/pills-sysstat-stop ()
    "Stop sampling and forget the last sample."
    (when (timerp emacs-solo--pills-sysstat-timer)
      (cancel-timer emacs-solo--pills-sysstat-timer))
    (setq emacs-solo--pills-sysstat-timer nil
          emacs-solo--pills-sysstat nil
          emacs-solo--pills-ticks nil))

  (defun emacs-solo/pills-sysstat-start ()
    "Sample every `emacs-solo-pills-sysstat-interval' seconds."
    (emacs-solo/pills-sysstat-stop)
    (when emacs-solo-pills-sysstat-interval
      (setq emacs-solo--pills-sysstat-timer
            (run-with-timer 0 emacs-solo-pills-sysstat-interval
                            #'emacs-solo/pills-sysstat-sample))))

  ;;; --- TAB-BAR
  (defun emacs-solo/pills-buffer-label (name)
    "NAME of a special buffer without the earmuffs and in italic, else NAME.
Text properties of NAME are kept."
    (if (string-match "\\`\\*\\(.+\\)\\*\\(<[^>]+>\\)?\\'" name)
        (let ((label (concat (match-string 1 name) (match-string 2 name))))
          (add-face-text-property 0 (length label) 'italic t label)
          label)
      name))

  (defun emacs-solo/pills-tab-label (name)
    "Tab NAME as its buffer icon and `emacs-solo/pills-buffer-label'."
    (let ((buffer (get-buffer name)))
      (concat (let ((icon (if buffer (emacs-solo/buffer-icon buffer) "")))
                (if (string-empty-p icon) "" (concat icon " ")))
              (truncate-string-to-width (emacs-solo/pills-buffer-label name) 13 nil nil "…"))))

  (defun emacs-solo/pills-tab-name (tab i)
    "Tab I as a pill when it is the current TAB, dim text otherwise."
    (let ((label (emacs-solo/pills-tab-label (alist-get 'name tab))))
      (if (eq (car tab) 'current-tab)
          (emacs-solo/pill 'emacs-solo-pills-surface-face
                           (concat (propertize (format "%d " i) 'face 'emacs-solo-pills-index-face)
                                   label))
        (let ((text (format " %d %s " i label)))
          (add-face-text-property 0 (length text) 'tab-bar-tab-inactive t text)
          text))))

  (defun emacs-solo/pills-tab-group (tab _i &optional current-p)
    "Group of TAB as an accent pill when CURRENT-P, hidden otherwise."
    (if (not current-p)
        ""
      (concat (emacs-solo/pill 'emacs-solo-pills-accent-face
                               (concat (emacs-solo/pills-icon ?\uf120 "")
                                       (funcall tab-bar-tab-group-function tab)))
              " ")))

  (defun emacs-solo/pills-tab-bar-start ()
    "Left padding of the tab bar, matching the mode-line edge."
    '((pills-start menu-item "  " ignore)))

  (defun emacs-solo/pills-tab-bar-end ()
    "Right padding of the tab bar, matching the mode-line edge."
    '((pills-end menu-item "  " ignore)))

  (defun emacs-solo/pills-tab-bar-sysstat ()
    "CPU and RAM usage of the last sample, before the clock pill."
    (let* ((stat (lambda (icon fallback value)
                   (when value
                     (concat (emacs-solo/pills-icon icon fallback 'tab-bar-tab-inactive)
                             (format "%d%%" value)))))
           (text (string-join (delq nil (list (funcall stat ?\uf4bc "CPU " (car emacs-solo--pills-sysstat))
                                              (funcall stat ?\U000F035B "MEM " (cdr emacs-solo--pills-sysstat))))
                              "  ")))
      (unless (string-empty-p text)
        `((sysstat menu-item ,(concat text "  ") ignore)))))

  (defun emacs-solo/pills-tab-bar-global ()
    "`global-mode-string' as a pill, replacing `tab-bar-format-global'."
    (let ((text (string-trim (format-mode-line global-mode-string))))
      (unless (string-empty-p text)
        `((global menu-item ,(emacs-solo/pill 'emacs-solo-pills-surface-face
                                              (concat (emacs-solo/pills-icon ?\uf017 "" 'emacs-solo-pills-index-face)
                                                      text))
                  ignore)))))

  ;;; --- MODE
  (defvar emacs-solo--pills-saved nil
    "Values replaced by `emacs-solo/pills-mode', restored when it is off.")

  (define-minor-mode emacs-solo/pills-mode
    "Draw the tab bar and the mode-line groups as rounded pills."
    :global t
    :group 'emacs-solo
    (if emacs-solo/pills-mode
        (progn
          (setq emacs-solo--pills-saved
                (list tab-bar-format
                      tab-bar-tab-name-format-function
                      tab-bar-tab-group-format-function
                      mode-line-misc-info
                      display-time-load-average
                      window-divider-default-places
                      window-divider-default-bottom-width
                      window-divider-default-right-width
                      window-divider-mode))
          (setq tab-bar-format `(emacs-solo/pills-tab-bar-start
                                 ,@(mapcan (lambda (item)
                                             (if (eq item 'tab-bar-format-global)
                                                 (list #'emacs-solo/pills-tab-bar-sysstat
                                                       #'emacs-solo/pills-tab-bar-global)
                                               (list item)))
                                           tab-bar-format)
                                 emacs-solo/pills-tab-bar-end)
                tab-bar-tab-name-format-function #'emacs-solo/pills-tab-name
                tab-bar-tab-group-format-function #'emacs-solo/pills-tab-group
                mode-line-misc-info (copy-tree mode-line-misc-info)
                ;; CPU usage is on the tab bar already
                display-time-load-average nil
                ;; Mode-lines have no background, so windows get 1px
                ;; dividers on both sides; unlike the vertical border,
                ;; they cross the mode-line and meet (graphical frames only)
                window-divider-default-places t
                window-divider-default-bottom-width 1
                window-divider-default-right-width 1)
          (window-divider-mode 1)
          ;; Like `tab-bar-mode' does for `tab-bar-format-global': the
          ;; clock moves to the tab bar, so the mode-line drops it
          (setf (alist-get 'global-mode-string mode-line-misc-info)
                '(("" (:eval (if (and tab-bar-mode
                                      (memq #'emacs-solo/pills-tab-bar-global
                                            tab-bar-format))
                                 "" global-mode-string)))))
          (add-hook 'enable-theme-functions #'emacs-solo/pills-follow-theme)
          (add-hook 'disable-theme-functions #'emacs-solo/pills-follow-theme)
          (emacs-solo/pills-set-faces)
          (emacs-solo/pills-sysstat-start))
      (remove-hook 'enable-theme-functions #'emacs-solo/pills-follow-theme)
      (remove-hook 'disable-theme-functions #'emacs-solo/pills-follow-theme)
      (emacs-solo/pills-sysstat-stop)
      (disable-theme 'emacs-solo-pills)
      (pcase-let ((`(,format ,name ,group ,misc ,load ,places ,bottom ,right ,dividers)
                   emacs-solo--pills-saved))
        (setq tab-bar-format format
              tab-bar-tab-name-format-function name
              tab-bar-tab-group-format-function group
              mode-line-misc-info misc
              display-time-load-average load
              window-divider-default-places places
              window-divider-default-bottom-width bottom
              window-divider-default-right-width right)
        (window-divider-mode (if dividers 1 -1))))
    (when (bound-and-true-p display-time-mode)
      (display-time-update))
    (force-mode-line-update t))

  (when emacs-solo-enable-pills
    (emacs-solo/pills-mode 1)))

(provide 'emacs-solo-pills)
;;; emacs-solo-pills.el ends here
