;;; init-org-clipboard.el --- Cross-platform Org clipboard -*- lexical-binding: t; -*-

(require 'json)
(require 'subr-x)
(require 'org)

(defconst my/org-clipboard--script
  (expand-file-name "scripts/org_clipboard.py" user-emacs-directory)
  "Clipboard reader shipped with this configuration.")

(defun my/org-clipboard--read ()
  "Read clipboard and return its JSON representation."
  (unless (executable-find "python3")
    (user-error "需要 python3；安装命令见 my.emacs.d/readme"))
  (let ((errors (make-temp-file "org-clipboard-errors-")))
    (unwind-protect
        (with-temp-buffer
          (let ((status (process-file "python3" nil (list t errors) nil
                                      my/org-clipboard--script)))
            (unless (equal status 0)
              (user-error "%s" (string-trim
                                 (with-temp-buffer
                                   (insert-file-contents errors)
                                   (buffer-string)))))
            (goto-char (point-min))
            (json-parse-buffer :object-type 'alist :array-type 'list
                               :null-object nil :false-object nil)))
      (delete-file errors))))

(defun my/org-clipboard--extension (data)
  "Determine image extension from unibyte DATA, or signal an error."
  (cond
   ((string-prefix-p (unibyte-string 137 80 78 71 13 10 26 10) data) "png")
   ((string-prefix-p (unibyte-string 255 216 255) data) "jpg")
   ((or (string-prefix-p "GIF87a" data) (string-prefix-p "GIF89a" data)) "gif")
   ((or (string-prefix-p (unibyte-string 73 73 42 0) data)
        (string-prefix-p (unibyte-string 77 77 0 42) data)) "tiff")
   ((and (>= (length data) 12) (string-prefix-p "RIFF" data)
         (equal (substring data 8 12) "WEBP")) "webp")
   (t (user-error "剪贴板包含不支持的图片格式"))))

(defun my/org-clipboard--insert-parts (parts)
  "Insert ordered text and image PARTS transactionally."
  (unless buffer-file-name (user-error "请先保存 Org 文件，再粘贴图文"))
  (when (file-remote-p buffer-file-name)
    (user-error "暂不支持向远程 Org 文件粘贴图片"))
  (let* ((directory (file-name-directory buffer-file-name))
         (name (concat (file-name-base buffer-file-name) "-assess"))
         (assets (expand-file-name name directory))
         (created nil)
         (success nil)
         (segments nil))
    ;; Decode and validate all images before changing the buffer or writing files.
    (dolist (part parts)
      (let ((type (alist-get 'type part)) (value (alist-get 'value part)))
        (cond
         ((equal type "text") (push (cons 'text value) segments))
         ((equal type "image")
          (let* ((data (base64-decode-string value))
                 (extension (my/org-clipboard--extension data)))
            (push (list 'image data extension) segments)))
         (t (user-error "未知剪贴板内容类型：%s" type)))))
    (unwind-protect
        (progn
          (atomic-change-group
            (dolist (segment (nreverse segments))
              (if (eq (car segment) 'text)
                  (insert (cdr segment))
                (make-directory assets t)
                (let* ((temporary (make-temp-file (expand-file-name "image-" assets)))
                       (file (concat temporary "." (nth 2 segment)))
                       (coding-system-for-write 'no-conversion))
                  (push temporary created)
                  (write-region (nth 1 segment) nil temporary nil 'silent)
                  (rename-file temporary file nil)
                  (push file created)
                  (insert (org-link-make-string
                           (concat "file:" (org-link-escape
                                            (file-relative-name file directory)))))))))
          (setq success t))
      (unless success
        (dolist (file created)
          (when (file-exists-p file) (delete-file file)))))
    (when (fboundp 'org-redisplay-inline-images)
      (org-redisplay-inline-images))))

(defun my/org-paste-clipboard ()
  "Paste text, images, or ordered rich content in the current Org buffer."
  (interactive)
  (unless (derived-mode-p 'org-mode) (user-error "请先打开 Org 文档"))
  (let* ((result (my/org-clipboard--read))
         (kind (alist-get 'kind result)))
    (pcase kind
      ("text" (call-interactively #'yank))
      ("parts" (my/org-clipboard--insert-parts (alist-get 'parts result)))
      (_ (user-error "无法识别剪贴板内容")))))

(provide 'init-org-clipboard)
;;; init-org-clipboard.el ends here
