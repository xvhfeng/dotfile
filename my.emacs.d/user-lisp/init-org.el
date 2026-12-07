;;; init-org.el --- Org notes, tasks, agenda and Babel -*- lexical-binding: t; -*-

(require 'transient)
(eval-when-compile (require 'transient))

(defgroup my-org nil
  "Personal Org workflow."
  :group 'org)

(defcustom my/org-directory (expand-file-name "~/org/")
  "Directory containing notes, tasks, journal and agenda files."
  :type 'directory
  :group 'my-org)

(defconst my/org-runtime-directory (my/runtime-file "org/")
  "Directory for Org caches and persistent runtime state.")

(defun my/org-file (name)
  "Return the absolute Org file path for NAME."
  (expand-file-name name my/org-directory))

(defun my/org-ensure-directories (&rest _)
  "Create Org data and runtime directories when an Org command needs them."
  (make-directory my/org-directory t)
  (make-directory my/org-runtime-directory t))

(defun my/org-open-inbox ()
  "Open the Org inbox file."
  (interactive)
  (my/org-ensure-directories)
  (find-file (my/org-file "inbox.org")))

(defun my/org-require-buffer ()
  "确认当前 Buffer 是 Org 文档。"
  (unless (derived-mode-p 'org-mode)
    (user-error "请先打开 Org 文档")))

(defun my/org-agenda-day ()
  "从今天开始显示单日 Agenda。"
  (interactive)
  (my/org-ensure-directories)
  (org-agenda-list nil (format-time-string "%Y-%m-%d") 'day))
(defun my/org-agenda-week ()
  "从本周一开始显示一周 Agenda。"
  (interactive)
  (my/org-ensure-directories)
  (let ((org-agenda-start-on-weekday 1)
        (org-agenda-start-day nil))
    (org-agenda-list nil (format-time-string "%Y-%m-%d") 'week)))
(defun my/org-agenda-month ()
  "从本月一日开始显示整月 Agenda。"
  (interactive)
  (my/org-ensure-directories)
  (org-agenda-list nil (format-time-string "%Y-%m-01") 'month))

(defun my/org-open-super-agenda (key)
  "用自定义命令 KEY 打开按组显示的 Agenda。"
  (my/org-ensure-directories)
  ;; 只在首次打开分组视图时加载插件；分组规则由自定义命令保存，刷新后仍有效。
  (require 'org-super-agenda)
  (org-super-agenda-mode 1)
  (org-agenda nil key))

(defun my/org-super-agenda-view ()
  "按截止日期和计划时间分组查看日程。"
  (interactive)
  (my/org-open-super-agenda "S"))

(defun my/org-super-todo-view ()
  "按现有 TODO 状态分组查看全部任务。"
  (interactive)
  (my/org-open-super-agenda "U"))

(defun my/org-calendar-agenda ()
  "从月历当前日期打开 Agenda。"
  (interactive)
  (unless (derived-mode-p 'calendar-mode)
    (user-error "请先打开月历并选择日期"))
  (org-calendar-goto-agenda))

(defun my/org-capture-inbox () (interactive) (org-capture nil "i"))
(defun my/org-capture-todo () (interactive) (org-capture nil "t"))
(defun my/org-capture-note () (interactive) (org-capture nil "n"))
(defun my/org-capture-journal () (interactive) (org-capture nil "j"))

(defun my/org-open-document ()
  "打开统一 Org 目录下的文档。"
  (interactive)
  (my/org-ensure-directories)
  (find-file (read-file-name "Org 文档: " my/org-directory)))

(defun my/org-create-document ()
  "在统一目录新建带 HTML/EPUB 元数据的 Org 文档。"
  (interactive)
  (my/org-ensure-directories)
  (make-directory (my/org-file "docs/") t)
  (let* ((directory (my/org-file "docs/"))
         (title (read-string "文档标题: "))
         (file (read-file-name "保存为: " directory nil nil nil
                               (lambda (name)
                                 (or (file-directory-p name)
                                     (string-match-p "\\.org\\'" name))))))
    (when (equal title "") (user-error "文档标题不能为空"))
    (unless (string-suffix-p ".org" file)
      (user-error "文档文件名必须以 .org 结尾"))
    (unless (file-in-directory-p file my/org-directory)
      (user-error "Org 文档必须位于 %s" my/org-directory))
    (when (file-exists-p file) (user-error "文档已存在：%s" file))
    (make-directory (file-name-directory file) t)
    (require 'org-id)
    ;; 已写入专用文档模板，避免全局 auto-insert 再弹窗或插入第二份模板。
    (let ((find-file-hook (remove 'auto-insert find-file-hook)))
      (find-file file))
    (insert (format "#+TITLE: %s\n#+AUTHOR: %s\n#+DATE: %s\n#+UID: urn:uuid:%s\n#+LANGUAGE: zh-CN\n#+LATEX_HEADER: \\usepackage{ctex}\n\n* 概述\n"
                    title user-full-name (format-time-string "%Y-%m-%d")
                    (org-id-uuid)))
    (save-buffer)))

(defun my/org-search-all ()
  "在统一 Org 目录内执行 Org QL 查询。"
  (interactive)
  (my/org-ensure-directories)
  (require 'org-ql-search)
  (let ((org-directory my/org-directory))
    (org-ql-search 'directory (read-string "Org 查询: "))))

(defun my/org-find-heading ()
  "使用 Consult 跳转当前 Org 文档标题。"
  (interactive)
  (my/org-require-buffer)
  (consult-org-heading))

(defun my/org-refresh-appointments ()
  "从 Agenda 文件更新 Emacs 预约提醒。"
  (interactive)
  (my/org-ensure-directories)
  (require 'appt)
  (appt-activate 1)
  (org-agenda-to-appt t))

(defvar my/org-appt-refresh-timer nil
  "Org 文件保存后等待刷新的定时器。")

(defun my/org-schedule-appt-refresh ()
  "保存 Agenda 目录内的 Org 文件后延迟刷新提醒。"
  (when (and buffer-file-name
             (file-in-directory-p buffer-file-name my/org-directory))
    (when (timerp my/org-appt-refresh-timer)
      (cancel-timer my/org-appt-refresh-timer))
    (setq my/org-appt-refresh-timer
          (run-with-idle-timer 2 nil #'my/org-refresh-appointments))))

(defun my/org-setup-appt-save-hook ()
  "仅在 Org Buffer 中跟踪保存事件。"
  (add-hook 'after-save-hook #'my/org-schedule-appt-refresh nil t))

;; 启动完成后在空闲时初始化提醒，避免启动阶段同步扫描 Agenda。
(defun my/org-start-appointments ()
  (run-with-idle-timer 10 nil #'my/org-refresh-appointments))
(add-hook 'emacs-startup-hook #'my/org-start-appointments)

(defun my/org-epub-export ()
  "导出当前 Org 文档为 EPUB。"
  (interactive)
  (my/org-require-buffer)
  (unless (executable-find "zip") (user-error "EPUB 导出需要 zip"))
  (require 'ox-epub)
  (let ((output (org-epub-export-to-epub)))
    (unless (and (stringp output) (file-exists-p output))
      (user-error "EPUB 导出失败：%s" output))
    output))

(defun my/org-epub-without-auto-insert (original &rest arguments)
  "仅在 ox-epub 生成临时文件时跳过自动模板。"
  ;; 同时覆盖工作台和 `C-c C-e' 原生 EPUB 入口。
  (let ((find-file-hook (remove 'auto-insert find-file-hook)))
    (apply original arguments)))

(defun my/org-html-export () (interactive) (my/org-require-buffer)
       (org-html-export-to-html))
(defun my/org-pdf-export ()
  "导出当前 Org 文档为 PDF。"
  (interactive)
  (my/org-require-buffer)
  (unless (or (executable-find "tectonic")
              (executable-find "xelatex") (executable-find "pdflatex"))
    (user-error "PDF 导出需要 TeX 引擎；请查看根目录 readme"))
  ;; Tectonic 首次编译下载的宏包也放在受管 runtimes 内。
  (let ((cache (my/runtime-file "tectonic/")))
    (make-directory cache t)
    (let ((process-environment
           (cons (concat "TECTONIC_CACHE_DIR=" cache) process-environment)))
      (org-latex-export-to-pdf))))

(use-package ox-latex
  :straight nil
  :after org
  :config
  ;; Tectonic 是 XeTeX 引擎，直接生成同名 PDF；仅在已安装时接管 Org PDF。
  (when (executable-find "tectonic")
    (make-directory (my/runtime-file "tectonic/") t)
    (setenv "TECTONIC_CACHE_DIR" (my/runtime-file "tectonic/"))
    (setq org-latex-pdf-process '("tectonic -X compile --keep-logs %f"))))

(defun my/org-insert-clipboard-image ()
  "粘贴剪贴板中的文字、图片或混合图文。"
  (interactive)
  (my/org-require-buffer)
  (require 'init-org-clipboard)
  (my/org-paste-clipboard))

(defun my/org-refresh-inline-images ()
  "刷新当前 Org 文档的内联图片，不重载或修改文档内容。"
  (interactive)
  (my/org-require-buffer)
  (unless (display-graphic-p)
    (user-error "当前终端不支持 Emacs 内联图片显示"))
  ;; 清理图片缓存并重新建立显示，包含带文字说明的图片链接。
  ;; 临时解除缩窄，使整份文档都可刷新，完成后恢复原来的缩窄范围。
  (save-restriction
    (widen)
    (org-display-inline-images t t))
  (message "Org 内联图片已刷新"))

(defun my/org-insert-screenshot ()
  "截图并将图片保存到当前 Org 文档的附件目录。"
  (interactive)
  (my/org-require-buffer)
  (unless buffer-file-name (user-error "请先保存 Org 文件，再截图"))
  (when (file-remote-p buffer-file-name) (user-error "暂不支持远程 Org 文件"))
  (unless (executable-find "screencapture")
    (user-error "截图需要 macOS screencapture"))
  (require 'init-org-clipboard)
  (let ((temporary (make-temp-file "org-screenshot-" nil ".png")))
    (unwind-protect
        (let ((status (process-file "screencapture" nil nil nil "-i" temporary)))
          (unless (and (integerp status) (zerop status))
            (user-error "截图失败"))
          (if (> (file-attribute-size (file-attributes temporary)) 0)
              (my/org-clipboard-insert-image-file temporary)
            (message "已取消截图")))
      (when (file-exists-p temporary) (delete-file temporary)))))

(defun my/org-insert-image-url ()
  "下载剪贴板中的图片地址并插入相对链接。"
  (interactive)
  (my/org-require-buffer)
  (require 'init-org-clipboard)
  (my/org-clipboard-insert-url (string-trim (current-kill 0))))

(use-package org
  :straight nil
  :commands (org-agenda org-capture org-store-link org-switchb)
  :general
  (:keymaps 'org-mode-map
   "C-c C-S-l" '("toggle link display" . org-toggle-link-display)
   "C-<return>" '("insert heading" . org-insert-heading-respect-content)
   "C-S-<return>" '("insert TODO heading" . org-insert-todo-heading-respect-content)
   "C-M-<return>" '("insert subheading" . org-insert-subheading)
   "C-c '" '("edit source block" . org-edit-special)
   "C-c C-," '("insert structure" . org-insert-structure-template)
   "C-c C-t" '("change TODO state" . org-todo)
   "C-c C-q" '("set tags" . org-set-tags-command)
   "C-c C-d" '("set deadline" . org-deadline)
   "C-c C-s" '("schedule" . org-schedule)
   "C-c ." '("insert timestamp" . org-time-stamp)
   "C-c !" '("insert inactive timestamp" . org-time-stamp-inactive)
   "C-c C-o" '("open at point" . org-open-at-point)
   "C-c C-l" '("insert link" . org-insert-link)
   "C-c *" '("toggle heading" . org-ctrl-c-star)
   "C-c -" '("toggle list item" . org-ctrl-c-minus))
  :hook
  ((org-mode . visual-line-mode)
   (org-mode . my/org-setup-appt-save-hook)
   (org-babel-after-execute . org-redisplay-inline-images))
  :custom
  (org-directory my/org-directory)
  (org-default-notes-file (my/org-file "inbox.org"))
  (org-persist-directory (expand-file-name "persist/" my/org-runtime-directory))
  (org-id-locations-file (expand-file-name "id-locations.el" my/org-runtime-directory))
  (org-publish-timestamp-directory
   (expand-file-name "timestamps/" my/org-runtime-directory))
  (org-support-shift-select t)
  (org-auto-align-tags nil)
  (org-log-done 'time)
  (org-log-into-drawer t)
  (org-pretty-entities t)
  (org-ellipsis " … ")
  (org-enforce-todo-dependencies t)
  (org-tags-column 0)
  ;; Keep confirmation enabled because Babel blocks can execute local commands.
  (org-confirm-babel-evaluate t)
  (org-catch-invisible-edits 'show-and-error)
  (org-hide-emphasis-markers t)
  (org-hide-leading-stars t)
  (org-image-actual-width nil)
  (org-special-ctrl-a/e t)
  (org-M-RET-may-split-line nil)
  (org-insert-heading-respect-content t)
  (org-indirect-buffer-display 'current-window)
  (org-fontify-done-headline t)
  (org-fontify-quote-and-verse-blocks t)
  (org-fontify-whole-heading-line t)
  (org-src-tab-acts-natively t)
  (org-src-fontify-natively t)
  (org-startup-indented t)
  (org-startup-with-inline-images t)
  (org-startup-folded 'content)
  (org-use-sub-superscripts '{})
  (org-todo-keywords
   '((sequence
      "TODO(t)" "PROJ(p)" "STRT(s)" "WAIT(w)" "HOLD(h)" "IDEA(i)"
      "|" "DONE(d)" "KILL(k)")))
  (org-babel-load-languages
   '((emacs-lisp . t) (python . t) (shell . t) (perl . t)
     (C . t) (java . t) (js . t) (css . t) (plantuml . t)))
  :config
  (make-directory my/org-runtime-directory t)
  (ora-advice-add 'org-agenda :before #'my/org-ensure-directories)
  (ora-advice-add 'org-capture :before #'my/org-ensure-directories)
  (which-key-add-keymap-based-replacements
    org-mode-map
    "C-c C-x" "Org extras"
    "C-c \"" "Table plots"
    "C-c C-v" "Babel")
  (add-to-list 'org-structure-template-alist '("n" . "note"))
  (add-to-list 'org-tags-exclude-from-inheritance "crypt")
  (dolist (abbrev `(("github" . "https://github.com/%s")
                    ("youtube" . "https://youtube.com/watch?v=%s")
                    ("google" . "https://google.com/search?q=%s")
                    ("wikipedia" . "https://en.wikipedia.org/wiki/%s")
                    ("emacsdir" . ,(expand-file-name "%s" user-emacs-directory))))
    (add-to-list 'org-link-abbrev-alist abbrev)))

(use-package org-agenda
  :straight nil
  :general
  (:keymaps 'org-agenda-mode-map
   "t" '("change TODO state" . org-agenda-todo)
   "r" '("refile" . org-agenda-refile)
   "q" '("set tags" . org-agenda-set-tags)
   "d" '("set deadline" . org-agenda-deadline)
   "s" '("schedule" . org-agenda-schedule)
   "C-SPC" '("preview entry" . org-agenda-show-and-scroll-up))
  :custom
  (org-agenda-files (list my/org-directory))
  (org-agenda-window-setup 'current-window)
  (org-agenda-skip-unavailable-files t)
  (org-agenda-span 10)
  (org-agenda-start-on-weekday nil)
  (org-agenda-start-day "-3d")
  (org-agenda-inhibit-startup t)
  :config
  ;; 自定义视图局部启用分组；普通日、周、月及 TODO 列表沿用原来的显示。
  (add-to-list
   'org-agenda-custom-commands
   '("S" "分组日程"
     ((agenda ""
       ((org-super-agenda-groups
         '((:name "逾期截止" :deadline past)
           (:name "今日截止" :deadline today)
           (:name "定时事项" :time-grid t)
           (:name "今日计划" :scheduled today)
           (:name "逾期计划" :scheduled past)
           (:name "等待或暂停" :todo ("WAIT" "HOLD"))
           (:name "其他事项" :anything t))))))) t)
  (add-to-list
   'org-agenda-custom-commands
   '("U" "分组 TODO"
     ((alltodo ""
       ((org-super-agenda-groups
         '((:name "正在进行" :todo "STRT")
           (:name "项目" :todo "PROJ")
           (:name "待办" :todo "TODO")
           (:name "等待" :todo "WAIT")
           (:name "暂停" :todo "HOLD")
           (:name "想法" :todo "IDEA")
           (:name "其他任务" :anything t))))))) t))

;; 第三方包由 Straight 在启动时安装；首次使用分组视图时才加载并启用模式。
(use-package org-super-agenda
  :straight (:host github :repo "alphapapa/org-super-agenda")
  :commands org-super-agenda-mode)

(use-package org-capture
  :straight nil
  :custom
  (org-capture-templates
   `(("i" "Inbox" entry (file ,(my/org-file "inbox.org"))
      "* %?\n%U\n%a\n")
     ("t" "Todo" entry (file ,(my/org-file "gtd.org"))
      "* TODO %?\n%U\n%a\n")
     ("n" "Note" entry (file ,(my/org-file "notes.org"))
      "* %^{Title} %? :NOTE:\n%U\n%a\n")
     ("j" "Journal" entry
      (file+olp+datetree ,(my/org-file "journal.org"))
      "* %^{Title} %?\n%U\n"))))

(use-package org-src
  :straight nil
  :custom
  (org-src-preserve-indentation t)
  (org-src-lang-modes
   '(("el" . emacs-lisp) ("elisp" . emacs-lisp)
     ("sh" . sh) ("bash" . sh) ("html" . web) ("css" . css)
     ("javascript" . js) ("js" . js) ("typescript" . typescript-ts)
     ("java" . java) ("go" . go-ts) ("rust" . rust-ts)
     ("python" . python) ("c" . c) ("c++" . c++) ("cpp" . c++))))

(use-package org-clock
  :straight nil
  :commands (org-clock-in org-clock-out org-clock-goto org-clock-cancel)
  :custom
  (org-clock-persist-file (expand-file-name "clock-persist.el" my/org-runtime-directory))
  (org-clock-persist 'history)
  (org-clock-in-resume t)
  (org-clock-out-remove-zero-time-clocks t)
  :config
  (org-clock-persistence-insinuate))

(use-package org-crypt
  :straight nil
  :config
  (org-crypt-use-before-save-magic)
  (add-to-list 'org-tags-exclude-from-inheritance "crypt"))

(use-package org-modern
  :hook
  ((org-mode . org-modern-mode)
   (org-agenda-finalize . org-modern-agenda))
  :custom
  (org-modern-table t)
  (org-modern-star 'replace)
  (org-modern-replace-stars "◉⦿⊚⊙∘"))

;; 第三方包统一交给 Straight；首次启动会自动下载并构建。
(use-package org-ql
  :straight (:host github :repo "alphapapa/org-ql")
  :commands org-ql-search
  :custom (org-ql-search-directories-files-recursive t))

(use-package org-appear
  :straight (:host github :repo "awth13/org-appear")
  :hook (org-mode . org-appear-mode))

(use-package org-download
  :straight (:host github :repo "abo-abo/org-download")
  :commands (org-download-clipboard org-download-screenshot org-download-yank)
  :init
  ;; 该变量为 buffer-local；修改默认值让所有 Org 文档共用图片目录。
  (setq-default org-download-image-dir (my/org-file "assets/"))
  :custom
  (org-download-method 'directory)
  (org-download-screenshot-method "screencapture -i %s")
  (org-download-heading-lvl nil))

(use-package ox-epub
  :straight (:host github :repo "ofosos/ox-epub")
  :after ox
  :demand t
  :config
  (unless (advice-member-p #'my/org-epub-without-auto-insert
                           'org-epub-export-to-epub)
    (advice-add 'org-epub-export-to-epub :around
                #'my/org-epub-without-auto-insert)))

;; 下面七组 Transient 与 Which-Key 共用相同命令，不改已有 Org 原生键位。
(transient-define-prefix my/org-agenda-menu ()
  "Org 日程、TODO 与提醒。"
  [["   日程视图"
    ("a" "打开日程" org-agenda)
    ("d" "按日查看" my/org-agenda-day)
    ("w" "按周查看" my/org-agenda-week)
    ("m" "按月查看" my/org-agenda-month)
    ("c" "月历网格" calendar)]
   ["   任务与提醒"
    ("g" "月历所选日期" my/org-calendar-agenda)
    ("t" "全部 TODO" org-todo-list)
    ("s" "分组日程" my/org-super-agenda-view)
    ("u" "分组 TODO" my/org-super-todo-view)
    ("r" "刷新提醒" my/org-refresh-appointments)
    ("DEL" "返回 Org 工作台" transient-quit-one)]])

(transient-define-prefix my/org-capture-menu ()
  "使用现有的 Org Capture 模板。"
  [["   快速记录"
    ("c" "选择捕获模板" org-capture)
    ("i" "收件箱" my/org-capture-inbox)
    ("t" "TODO" my/org-capture-todo)
    ("n" "笔记" my/org-capture-note)
    ("j" "日志" my/org-capture-journal)
    ("DEL" "返回 Org 工作台" transient-quit-one)]])

(transient-define-prefix my/org-structure-menu ()
  "编辑 Org 标题和子树。"
  [["   新增与层级"
    ("n" "新增标题" org-insert-heading-respect-content)
    ("c" "新增子标题" org-insert-subheading)
    ("t" "新增 TODO 标题" org-insert-todo-heading-respect-content)
    ("p" "提升子树层级" org-promote-subtree)
    ("d" "降低子树层级" org-demote-subtree)]
   ["   移动与折叠"
    ("u" "上移子树" org-move-subtree-up)
    ("j" "下移子树" org-move-subtree-down)
    ("f" "折叠当前标题" org-cycle)
    ("e" "全部展开 Org 结构" org-show-all)
    ("v" "切换全文显示" org-shifttab)
    ("a" "归档子树" org-archive-subtree-default)
    ("k" "剪切子树" org-cut-subtree)
    ("DEL" "返回 Org 工作台" transient-quit-one)]])

(transient-define-prefix my/org-document-menu ()
  "打开或导出 Org 文档。"
  [["   文档"
    ("n" "新建 Org 文档" my/org-create-document)
    ("o" "打开 Org 文档" my/org-open-document)
    ("e" "导出菜单" org-export-dispatch)]
   ["   直接导出"
    ("h" "导出 HTML" my/org-html-export)
    ("p" "导出 PDF" my/org-pdf-export)
    ("u" "导出 EPUB" my/org-epub-export)
    ("DEL" "返回 Org 工作台" transient-quit-one)]])

(transient-define-prefix my/org-query-menu ()
  "查找当前文档标题或跨文件查询。"
  [["   查找"
    ("h" "当前文档标题" my/org-find-heading)
    ("q" "跨文件查询" my/org-search-all)
    ("DEL" "返回 Org 工作台" transient-quit-one)]])

(transient-define-prefix my/org-image-menu ()
  "向 Org 文档插入图文，图片保存到文档同名附件目录。"
  [["   图片"
    ("c" "粘贴剪贴板文字与图片" my/org-insert-clipboard-image)
    ("r" "刷新并显示文档图片" my/org-refresh-inline-images)
    ("s" "截图并保存到文档附件目录" my/org-insert-screenshot)
    ("y" "下载剪贴板图片地址并插入" my/org-insert-image-url)
    ("DEL" "返回 Org 工作台" transient-quit-one)]])

(transient-define-prefix my/org-clock-menu ()
  "Org 任务计时。"
  [["   计时"
    ("i" "开始计时" org-clock-in)
    ("o" "结束计时" org-clock-out)
    ("g" "跳转到计时任务" org-clock-goto)
    ("c" "取消计时" org-clock-cancel)
    ("DEL" "返回 Org 工作台" transient-quit-one)]])

(transient-define-prefix my/org-workbench-menu ()
  "完整 Org 工作台。"
  :column-widths '(26 26 26 26)
  [["   日程与记录"
    ("a" "日程与 TODO" my/org-agenda-menu)
    ("c" "快速捕获" my/org-capture-menu)
    ("f" "打开收件箱" my/org-open-inbox)
    ("t" "TODO 列表" org-todo-list)
    ("r" "刷新日程提醒" my/org-refresh-appointments)]
   ["   文档编辑"
    ("s" "标题与结构" my/org-structure-menu)
    ("d" "文档与导出" my/org-document-menu)
    ("b" "切换 Org 缓冲区" org-switchb)
    ("e" "导出菜单" org-export-dispatch)
    ("l" "保存链接" org-store-link)]
   ["   查找与图片"
    ("q" "查找与查询" my/org-query-menu)
    ("i" "插入图片" my/org-image-menu)
    ("h" "当前文档标题" my/org-find-heading)
    ("g" "刷新并显示文档图片" my/org-refresh-inline-images)
    ("p" "截图并插入" my/org-insert-screenshot)
    ("y" "粘贴剪贴板图文" my/org-insert-clipboard-image)]
   ["   时间"
    ("k" "任务计时" my/org-clock-menu)
    ("DEL" "关闭 Org 工作台" transient-quit-one)]])

;; Org 工作台从个人工作台独立出来，保持所有子菜单和 C-c n 命令不变。
(keymap-global-set "H-n" #'my/org-workbench-menu)

(with-eval-after-load 'which-key
  (which-key-add-keymap-based-replacements global-map "H-n" "Org 工作台")
  (which-key-add-keymap-based-replacements
    my-leader-map
    "n" "笔记 / Org"
    "n k" "Org 时钟"
    "n s" "Org 子树"
    "n v" "Org 日程视图与分组"))

(with-eval-after-load 'general
  (my-leader-def
    "n a" '("日程" . org-agenda)
    "n b" '("切换 Org 缓冲区" . org-switchb)
    "n c" '("快速捕获" . org-capture)
    "n e" '("导出" . org-export-dispatch)
    "n f" '("打开收件箱" . my/org-open-inbox)
    "n l" '("保存链接" . org-store-link)
    "n t" '("TODO 列表" . org-todo-list)
    "n d" '("新建 Org 文档" . my/org-create-document)
    "n v d" '("日视图" . my/org-agenda-day)
    "n v w" '("周视图" . my/org-agenda-week)
    "n v m" '("月视图" . my/org-agenda-month)
    "n v c" '("月历网格" . calendar)
    "n v s" '("分组日程" . my/org-super-agenda-view)
    "n v u" '("分组 TODO" . my/org-super-todo-view)
    "n q" '("跨文件 Org 查询" . my/org-search-all)
    "n h" '("当前文档标题" . my/org-find-heading)
    "n g" '("刷新并显示 Org 图片" . my/org-refresh-inline-images)
    "n r" '("刷新日程提醒" . my/org-refresh-appointments)
    "n i" '("粘贴剪贴板文字与图片" . my/org-insert-clipboard-image)
    "n y" '("粘贴剪贴板图文" . my/org-insert-clipboard-image)
    "n p" '("截图并插入" . my/org-insert-screenshot)
    "n k i" '("开始计时" . org-clock-in)
    "n k o" '("结束计时" . org-clock-out)
    "n k g" '("跳转到当前计时" . org-clock-goto)
    "n k c" '("取消计时" . org-clock-cancel)
    "n s k" '("剪切子树" . org-cut-subtree)
    "n s a" '("归档子树" . org-archive-subtree-default)
    "n s n" '("新增标题" . org-insert-heading-respect-content)
    "n s c" '("新增子标题" . org-insert-subheading)
    "n s t" '("新增 TODO 标题" . org-insert-todo-heading-respect-content)
    "n s p" '("提升子树层级" . org-promote-subtree)
    "n s d" '("降低子树层级" . org-demote-subtree)
    "n s u" '("上移子树" . org-move-subtree-up)
    "n s j" '("下移子树" . org-move-subtree-down)
    "n s f" '("折叠当前标题" . org-cycle)
    "n s e" '("全部展开 Org 结构" . org-show-all)
    "n s v" '("切换全文显示" . org-shifttab)))

(provide 'init-org)

;; ==========================================================================
;; 使用说明（全部为注释，不参与加载）
;; ==========================================================================
;; 1. Org 文件默认保存在 ~/org/。可执行：
;;      M-x customize-group RET my-org
;;    修改 `my/org-directory' 后重启 Emacs。
;;
;; 2. 日常工作流：
;;    - H-n           打开独立 Org 工作台；C-d ? 可查看入口帮助。
;;    - C-c n f       打开 inbox.org，直接记录内容。
;;    - C-c n c       快速捕获；i=收件箱，t=任务，n=笔记，j=日志。
;;    - C-c n a       打开 Agenda；选择 t 查看全部 TODO。
;;    - C-c n t       直接显示 TODO 列表。
;;    - C-c n l       在当前页面保存链接，Capture 时可用 %a 引用。
;;
;; 3. Org 文件内常用快捷键：
;;    - TAB / S-TAB   折叠当前标题 / 循环整个文件显示状态。
;;    - C-RET         新建同级标题；C-S-RET 新建 TODO 标题。
;;    - C-M-RET       新建子标题。
;;    - C-c C-t       切换 TODO 状态。
;;    - C-c C-s       设置计划时间；C-c C-d 设置截止时间。
;;    - C-c C-q       设置标签；C-c . 插入活动时间戳。
;;    - C-c C-l       插入链接；C-c C-o 打开光标处链接。
;;    - C-c C-,       插入 src/quote/example 等结构模板。
;;    - C-c '         在独立缓冲区编辑代码块。
;;    - C-c C-c       执行代码块；出于安全考虑会先确认。
;;
;; 4. Agenda 内常用快捷键：
;;    - t             修改 TODO 状态；s 设置计划；d 设置截止日期。
;;    - r             移动条目；q 设置标签；C-SPC 预览条目。
;;    - g             刷新 Agenda；RET 跳转到原始 Org 条目。
;;
;; 5. 计时与归档：
;;    - C-c n k i/o   开始/结束计时；C-c n k g 跳到当前计时任务。
;;    - C-c n s a     归档当前子树；C-c n s k 剪切当前子树。
;;
;; 6. Babel 示例：
;;      #+begin_src python
;;      print("hello")
;;      #+end_src
;;    把光标放在代码块中按 C-c C-c 执行。
;; ==========================================================================
;;; init-org.el ends here
