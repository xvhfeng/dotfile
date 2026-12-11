;;; init-mc-hydra.el -*- lexical-binding: t; -*-



;;; init-mc-hydra.el -*- lexical-binding: t; -*-

(use-package multiple-cursors
  :ensure t
  :defer t
  :bind (("C-S-<mouse-1>" . mc/add-cursor-on-click))
  :config
  ;; 1. 自定义高亮颜色（黄色系，保证视觉醒目）
  (set-face-attribute 'mc/cursor-face nil
                      :background "#FFD700" :foreground "#000000" :inverse-video nil)
  (set-face-attribute 'mc/cursor-bar-face nil
                      :background "#FFD700" :height 1.0)
  (set-face-attribute 'mc/region-face nil
                      :background "#5C4B00" :foreground "#FFFFFF" :extend t)

  ;; 2. 自定义：任意位置“插钉子”与“激活”函数
  (defun my/mc-drop-cursor-here ()
    "在当前光标位置留下一个假光标，随后你可自由移动主光标去别处。"
    (interactive)
    (mc/create-fake-cursor-at-point)
    (message "已在当前位置放置光标 (移动光标后可再次按 C-c m 放置或激活)"))

  (defun my/mc-activate-cursors ()
    "激活所有已放置的假光标，开始同步编辑。"
    (interactive)
    (mc/maybe-multiple-cursors-mode)
    (message "多光标编辑已激活！")))

(use-package hydra
  :ensure t
  :after multiple-cursors
  :config
  (defhydra hydra-multiple-cursors (:hint nil)
    "
 向下/向上标记^            ^光标微调与手动插钉^      ^批量/区域/函数内^          ^特殊工具与对齐^
----------------------------------------------------------------------------------------------------
 _n_: 下一匹配             _x_: 原地插光标(并退出)   _a_: 全文匹配               _SPC_: 矩形选区锚点
 _w_: 下一词(选词)         _X_: 激活所有已插光标     _W_: 全文全词               _t_: SGML/HTML标签对
 _s_: 下一符号(选符)       _u_: 取消最下光标         _S_: 全文全符号             _0_: 插入递增数字
 _M-w_: 下一全词           _U_: 取消最上光标         _d_: 函数内匹配             _A_: 插入递增字母
 _M-s_: 下一全符号         _j_: 跳过并选下一         _D_: 函数内全词             _o_: 区域字母排序
 _p_: 上一匹配             _k_: 跳过并选上一         _C-d_: 函数内全符号         _R_: 区域顺序反转
 _P_: 上一词(选词)         _m_: 标记栈跳转(pop)      _r_: 区域内搜索             _|_: 指定字符垂直对齐
 _M-p_: 上一符号(选符)     _e_: 方向键扩展模式       _l_: 区域每行               _\\_: 空格垂直对齐
 _C-w_: 上一全词           ^ ^                       _^_: 区域每行行首           _q_: 退出面板
 _C-s_: 上一全符号         ^ ^                       _$_: 区域每行行尾
"
    ;; 1. Mark one more occurrence（向下 / 向上逐个添加）
    ("n"   mc/mark-next-like-this)
    ("w"   mc/mark-next-like-this-word)
    ("s"   mc/mark-next-like-this-symbol)
    ("M-w" mc/mark-next-word-like-this)
    ("M-s" mc/mark-next-symbol-like-this)
    ("p"   mc/mark-previous-like-this)
    ("P"   mc/mark-previous-like-this-word)
    ("M-p" mc/mark-previous-like-this-symbol)
    ("C-w" mc/mark-previous-word-like-this)
    ("C-s" mc/mark-previous-symbol-like-this)

    ;; 2. Juggle & Manual Drop（手动插钉子、微调与导航）
    ("x"   my/mc-drop-cursor-here :exit t) ; 关键：插完必须自动退出面板，方便你自由移动主光标！
    ("X"   my/mc-activate-cursors :exit t) ; 关键：激活所有光标并退出面板，直接开始打字！
    ("u"   mc/unmark-next-like-this)
    ("U"   mc/unmark-previous-like-this)
    ("j"   mc/skip-to-next-like-this)
    ("k"   mc/skip-to-previous-like-this)
    ("m"   mc/mark-pop)
    ("e"   mc/mark-more-like-this-extended :exit t)

    ;; 3. Mark many occurrences（批量标记：全文 / defun / 选区行）
    ("a"   mc/mark-all-like-this :exit t)
    ("W"   mc/mark-all-words-like-this :exit t)
    ("S"   mc/mark-all-symbols-like-this :exit t)
    ("d"   mc/mark-all-like-this-in-defun :exit t)
    ("D"   mc/mark-all-words-like-this-in-defun :exit t)
    ("C-d" mc/mark-all-symbols-like-this-in-defun :exit t)
    ("r"   mc/mark-all-in-region :exit t)
    ("l"   mc/edit-lines :exit t)
    ("^"   mc/edit-beginnings-of-lines :exit t)
    ("$"   mc/edit-ends-of-lines :exit t)

    ;; 4. Special（特殊编辑、排序与对齐）
    ("SPC" set-rectangular-region-anchor :exit t)
    ("t"   mc/mark-sgml-tag-pair :exit t)
    ("0"   mc/insert-numbers :exit t)
    ("A"   mc/insert-letters :exit t)
    ("o"   mc/sort-regions :exit t)
    ("R"   mc/reverse-regions :exit t)
    ("|"   mc/vertical-align :exit t)
    ("\\"  mc/vertical-align-with-space :exit t)

    ;; 退出 Hydra 面板
    ("q"   nil))

  :bind (("C-," . hydra-multiple-cursors/body)))

(custom-set-faces
 '(mc/cursor-face ((t (:background "#FFD700" :foreground "#000000" :inverse-video nil))))
 '(mc/cursor-bar-face ((t (:background "#FFD700"))))
 '(mc/region-face ((t (:background "#5C4B00" :foreground "#FFFFFF" :extend t)))))


;; 多光标期间覆盖 Which-Key 对删除键的截获。
(defvar my/mc-edit-key-override-map
  (let ((map (make-sparse-keymap)))
    ;; BS / Backspace / DEL：向前删除
    (define-key map (kbd "DEL") #'backward-delete-char-untabify)
    (define-key map [backspace] #'backward-delete-char-untabify)

    ;; Delete：向后删除
    (define-key map [delete] #'delete-char)

    ;; TAB：对每个光标执行缩进/补全命令
    (define-key map (kbd "TAB") #'indent-for-tab-command)
    (define-key map (kbd "<tab>") #'indent-for-tab-command)
    map)
  "Keymap used while Multiple Cursors is active.")

(defun my/mc-install-edit-key-overrides ()
  "Let editing keys win over Which-Key while Multiple Cursors is active."
  (setq-local minor-mode-overriding-map-alist
              (cons (cons 'my/which-key-backspace-mode
                          my/mc-edit-key-override-map)
                    (assq-delete-all
                     'my/which-key-backspace-mode
                     (copy-sequence minor-mode-overriding-map-alist)))))

(defun my/mc-remove-edit-key-overrides ()
  "Restore the normal Which-Key deletion bindings."
  (setq-local minor-mode-overriding-map-alist
              (assq-delete-all
               'my/which-key-backspace-mode
               minor-mode-overriding-map-alist)))

(defun my/mc-restore-tab-broadcast-policy (&rest _)
  "Ensure TAB is replayed at every Multiple Cursors position."
  ;; `.mc-lists.el' currently saves TAB as “run once”; remove that policy.
  (setq mc/cmds-to-run-once
        (delq 'indent-for-tab-command mc/cmds-to-run-once))

  ;; TAB must run at every real/fake cursor.
  (add-to-list 'mc/cmds-to-run-for-all
               'indent-for-tab-command))

(with-eval-after-load 'multiple-cursors-core
  ;; Apply immediately and again after `.mc-lists.el' is lazily loaded.
  (my/mc-restore-tab-broadcast-policy)
  (advice-add #'mc/load-lists :after
              #'my/mc-restore-tab-broadcast-policy)

  ;; Only override Which-Key inside active Multiple Cursors buffers.
  (add-hook 'multiple-cursors-mode-enabled-hook
            #'my/mc-install-edit-key-overrides)
  (add-hook 'multiple-cursors-mode-disabled-hook
            #'my/mc-remove-edit-key-overrides))




(provide 'init-multiple-cursors)
