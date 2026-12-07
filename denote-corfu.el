;;; denote-corfu.el --- Denote title completion -*- lexical-binding: t; -*-
;; Version: 0.1.2
;; Package-Requires: ((emacs "29.1") (denote "3.0"))
;; SPDX-License-Identifier: GPL-3.0-or-later
;;; Commentary:
;; This package adds a native completion-at-point function (CAPF) for
;; Denote notes and attachments.  It gathers candidates from the default
;; Denote directory, ranks title and filename-keyword matches, and inserts
;; identifier-based links using Denote's formatter.  Corfu is an optional
;; frontend; the completion function does not depend on it.
;;
;; See the Info manual or README.org for setup and user options.
;;; Code:
(require 'cl-lib)
(require 'subr-x)
(require 'denote)
(defgroup denote-corfu nil
  "Complete Denote files and insert identifier-based links."
  :group 'denote)

(defcustom denote-corfu-minimum-length 3
  "Minimum number of word characters that trigger live completion.
Explicit triggers in `denote-corfu-triggers' are unaffected."
  :type 'integer)

(defcustom denote-corfu-triggers
  '((note . "[[") (graphic . "[!") (document . "[&"))
  "Text that starts explicit completion for each target kind.
The keys `note', `graphic', and `document' determine which target
files are offered.  The trigger text is replaced by the inserted link."
  :type '(alist :key-type symbol :value-type string))

(defcustom denote-corfu-live t
  "Whether typing a word can offer note completion automatically.
Set this to nil to use only the explicit completion triggers."
  :type 'boolean)

(defcustom denote-corfu-use-denote-data nil
  "Whether to try the optional metadata provider for note titles.
This currently requires a function in `denote-corfu-data-provider';
there is no built-in denote-data adapter."
  :type 'boolean)

(defcustom denote-corfu-data-provider nil
  "Optional function called with a file path to return a title.
The function should return a string or nil.  A nil result falls back
to Denote front matter and then the filename title."
  :type '(choice (const nil) function))

(defcustom denote-corfu-cache-seconds 15
  "Seconds before cached file lists and titles are read again.
Use `denote-corfu-refresh' to clear both caches immediately."
  :type 'number)

;; Keep directory listings and titles separate: the file list changes on
;; creation or deletion, while a title can change without a rename.
(defvar denote-corfu--cache (make-hash-table :test 'equal)
  "Cache of Denote file lists keyed by directory.")
(defvar denote-corfu--title-cache (make-hash-table :test 'equal)
  "Cache of display titles keyed by absolute file name.")

;;; Candidate discovery and metadata

(defun denote-corfu-refresh ()
  "Clear cached Denote file lists and display titles.
Call this after external changes if completion should see them before
`denote-corfu-cache-seconds' elapses."
  (interactive)
  (clrhash denote-corfu--cache)
  (clrhash denote-corfu--title-cache))
(defun denote-corfu--directory (dir)
  "Return DIR as an expanded directory name with a trailing slash."
  (file-name-as-directory (expand-file-name dir)))

(defun denote-corfu--directories ()
  "Return the default Denote directory as a one-element list.
The 0.1.x series intentionally does not search other silos."
  (list (denote-corfu--directory denote-directory)))

(defun denote-corfu--data-p (_dir)
  "Return non-nil when optional metadata lookup is enabled.
_DIR is reserved for per-directory settings in a future release."
  denote-corfu-use-denote-data)

(defun denote-corfu--files (dir)
  "Return Denote files in DIR, using a short-lived cached listing.
The listing is refreshed after `denote-corfu-cache-seconds' or when
`denote-corfu-refresh' is called."
  (let ((entry (gethash dir denote-corfu--cache)))
    (if (and entry (< (- (float-time) (car entry)) denote-corfu-cache-seconds)) (cdr entry)
      (let ((files (when (file-directory-p dir)
                     (let ((denote-directory dir)) (denote-directory-files)))))
        (puthash dir (cons (float-time) files) denote-corfu--cache) files))))
(defun denote-corfu--kind (file)
  "Classify FILE as a note, graphic, or document by extension.
This classifies a target file, independently of the source buffer's
major mode or extension."
  (let ((ext (downcase (or (file-name-extension file) ""))))
    (cond ((member ext '("org" "md" "markdown" "txt")) 'note)
          ((member ext '("png" "jpg" "jpeg" "gif" "svg" "webp" "tiff" "bmp")) 'graphic)
          (t 'document))))
(defun denote-corfu--title (file dir)
  "Return a display title for FILE in DIR, using the title cache.
Prefer the optional provider, then Denote front matter, then a readable
Denote filename title.  Attachments without those titles use their
filename base."
  (let ((entry (gethash file denote-corfu--title-cache)))
    (if (and entry (< (- (float-time) (car entry)) denote-corfu-cache-seconds))
        (cdr entry)
      (let ((title
             (or (when (and (denote-corfu--data-p dir) denote-corfu-data-provider)
                   (funcall denote-corfu-data-provider file))
                 (when-let* ((file-type (denote-filetype-heuristics file)))
                   (denote-retrieve-title-value file file-type))
                 (when-let* ((name (denote-retrieve-filename-title file)))
                   (replace-regexp-in-string "-" " " name))
                 (file-name-base file))))
        (puthash file (cons (float-time) title) denote-corfu--title-cache)
        title))))

;;; Completion context and ranking

(defun denote-corfu--context ()
  "Return the completion context at point, or nil.
The result is (BEG END KIND PREFIX).  Explicit triggers take priority
over live word completion, and the rightmost trigger on the current
line wins.  PREFIX is the explicit trigger text, or an empty string
for live completion."
  (let ((end (point)) (case-fold-search nil))
    (or (save-excursion
          (let ((line (line-beginning-position)) found)
            (dolist (trigger denote-corfu-triggers)
              (goto-char end)
              (when (re-search-backward (concat (regexp-quote (cdr trigger)) "[^][\n]*\\=") line t)
                (let ((start (point)))
                  (when (or (null found) (> start (car found)))
                    (setq found (list start end (car trigger) (cdr trigger))))))) found))
        (when denote-corfu-live
          (save-excursion
            (skip-syntax-backward "w_")
            (when (>= (- end (point)) denote-corfu-minimum-length)
              (list (point) end 'note "")))))))
(defun denote-corfu--source-type ()
  "Return the current source file's Denote type, or nil.
The file must exist on disk.  Modified buffers remain eligible, while
new unsaved files and extensions unsupported by Denote do not."
  (when (and buffer-file-name (file-exists-p buffer-file-name))
    (denote-file-type buffer-file-name)))

(defun denote-corfu--keywords (file)
  "Return FILE's Denote filename keywords as a list of strings.
Keyword matching does not require denote-data or front matter."
  (let ((keywords (denote-retrieve-filename-keywords file)))
    (if (stringp keywords) (split-string keywords "_" t) keywords)))

(defun denote-corfu--rank (query title keywords)
  "Return the match priority for QUERY against TITLE and KEYWORDS.
The result is 1 for exact title, 2 for title prefix, 3 for exact
keyword, 4 for partial keyword, or 5 for partial title.  Return nil
when nothing matches.  Matching ignores case; an empty QUERY gets 5."
  (let ((q (downcase query)) (title (downcase title))
        (tags (mapcar #'downcase keywords)))
    (cond ((string-empty-p q) 5)
          ((equal q title) 1)
          ((string-prefix-p q title) 2)
          ((member q tags) 3)
          ((cl-some (lambda (tag) (string-search q tag)) tags) 4)
          ((string-search q title) 5))))

;;; Link insertion and CAPF

(defun denote-corfu--link (file title kind)
  "Format an identifier link to FILE with TITLE for target KIND.
Use Denote's link format for the current source file.  Graphics use
an identifier-only Org link or a Markdown image link.  Return nil
when the source buffer is ineligible."
  (when-let* ((source-type (denote-corfu--source-type)))
    (if (and (eq kind 'graphic)
             (memq source-type '(markdown-yaml markdown-toml)))
        (concat "!" (denote-format-link file title source-type nil))
      (denote-format-link file title source-type (eq kind 'graphic)))))
(defun denote-corfu-capf ()
  "Offer ranked Denote files at point and insert a link on acceptance.
Return a CAPF result (BEG END TABLE . PROPERTIES), or nil if the
source file or text at point is ineligible.  The completion table
contains all matching targets, including keyword-only matches.
Annotations show each target's extension and filename keywords."
  (when (denote-corfu--source-type)
    (when-let* ((ctx (denote-corfu--context)))
      (pcase-let ((`(,beg ,end ,kind ,prefix) ctx))
        (let ((entries (make-hash-table :test 'equal)) candidates
              (query (string-trim (buffer-substring-no-properties (+ beg (length prefix)) end))))
          ;; Store metadata separately from candidate strings so ranking,
          ;; annotations, and link insertion use the same target record.
          (dolist (dir (denote-corfu--directories))
            (dolist (file (denote-corfu--files dir))
              (when (and (eq kind (denote-corfu--kind file))
                         (denote-retrieve-filename-identifier file))
                (let* ((title (denote-corfu--title file dir))
                       (tags (denote-corfu--keywords file))
                       (rank (denote-corfu--rank query title tags))
                       (candidate (concat prefix title " · " (denote-retrieve-filename-identifier file))))
                  (when (and rank (not (gethash candidate entries)))
                    (puthash candidate (list file title tags rank) entries)
                    (push candidate candidates))))))
          ;; A completion frontend may sort candidates itself.  Advertise
          ;; identity sorting below so the five-tier order survives.
          (setq candidates
                (sort candidates (lambda (a b)
                  (let ((ra (nth 3 (gethash a entries))) (rb (nth 3 (gethash b entries))))
                    (if (= ra rb) (string-lessp (downcase a) (downcase b)) (< ra rb))))))
          (when candidates
            (let ((start (copy-marker beg)))
              (list beg end
                    (lambda (str pred action)
                      (if (eq action 'metadata)
                          '(metadata (display-sort-function . identity) (cycle-sort-function . identity))
                        ;; Match against the captured query, including keyword-only hits.
                        (cond ((eq action t) (all-completions "" candidates pred))
                              ((eq action 'lambda) (test-completion str candidates pred))
                              (t (if (member str candidates) t str)))))
                    :exclusive 'no
                    :annotation-function
                    (lambda (candidate)
                      (let ((entry (gethash candidate entries)))
                        (format "  [%s] %s" (file-name-extension (car entry))
                                (string-join (nth 2 entry) ", "))))
                    ;; Replace the full query, including any explicit
                    ;; trigger, only after completion is accepted.
                    :exit-function
                    (lambda (candidate status)
                      (when (memq status '(finished exact))
                        (when-let* ((entry (gethash candidate entries))
                                    (link (denote-corfu--link (car entry) (cadr entry) kind)))
                          (delete-region start (point)) (insert link))))))))))))
;;;###autoload
(define-minor-mode denote-corfu-mode
  "Toggle Denote completion at point in the current buffer.
When enabled, add `denote-corfu-capf' to the buffer-local completion
functions.  The CAPF checks file eligibility each time, so saving a
new file or changing its filename needs no mode restart."
  :lighter " DCo"
  (if denote-corfu-mode
      (progn
        (when denote-corfu-use-denote-data
          (unless (require 'denote-data nil t)
            (display-warning 'denote-corfu "denote-data unavailable; using filenames")))
        (add-hook 'completion-at-point-functions #'denote-corfu-capf nil t))
    (remove-hook 'completion-at-point-functions #'denote-corfu-capf t)))
;; A late-loaded optional integration can change title lookup results.
(with-eval-after-load 'denote-data (denote-corfu-refresh))
(provide 'denote-corfu)
;;; denote-corfu.el ends here
