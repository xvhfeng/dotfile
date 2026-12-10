;;; init-mc-hydra.el -*- lexical-binding: t; -*-

(use-package multiple-cursors
  :ensure t
  :defer t
  :bind (;; 鼠标点击直接添加光标（鼠标事件无法作为 Hydra 键盘菜单项，直接全局绑定）
         ("C-S-<mouse-1>" . mc/add-cursor-on-click)))

(use-package hydra
  :ensure t
  :after multiple-cursors
  :config
  (defhydra hydra-multiple-cursors (:hint nil)
    "
 向下/向上标记^            ^光标微调与跳转^          ^批量/区域/函数内^          ^特殊工具与对齐^
----------------------------------------------------------------------------------------------------
 _n_: 下一匹配             _u_: 取消最下光标         _a_: 全文匹配               _SPC_: 矩形选区锚点
 _w_: 下一词(选词)         _U_: 取消最上光标         _W_: 全文全词               _t_: SGML/HTML标签对
 _s_: 下一符号(选符)       _j_: 跳过并选下一         _S_: 全文全符号             _0_: 插入递增数字
 _M-w_: 下一全词           _k_: 跳过并选上一         _d_: 函数内匹配             _A_: 插入递增字母
 _M-s_: 下一全符号         _m_: 标记栈跳转(pop)      _D_: 函数内全词             _o_: 区域字母排序
 _p_: 上一匹配             _e_: 方向键扩展模式       _C-d_: 函数内全符号         _R_: 区域顺序反转
 _P_: 上一词(选词)         ^ ^                       _r_: 区域内搜索             _|_: 指定字符垂直对齐
 _M-p_: 上一符号(选符)     ^ ^                       _l_: 区域每行               _\\_: 空格垂直对齐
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

    ;; 2. Juggle around with the current cursors（微调、跳过与导航）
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
