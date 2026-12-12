-- ==========================================
-- Hammerspoon 桌面空间鼠标快捷键配置（最终整合版）
-- 特性：
--   1. 使用物理按键编号(button)判断，避免 Ctrl+左键 被系统翻译为右键
--   2. 同时拦截 Down 和 Up 事件，支持一直按住 Ctrl 连续点击切屏
--   3. 使用系统已启用的 Ctrl+Fn+方向键切换空间
-- ==========================================

-- 如果已有旧的监听实例，先停止以防重复触发
if spaceMouseTap then
	spaceMouseTap:stop()
end

-- hs.spaces.gotoSpace() 在当前 macOS 上无法从 Dock 读取 Mission Control
-- 的辅助功能树；系统的空间快捷键需要 Fn 标志，因此显式发送 Ctrl+Fn+方向键。
local function switchSpace(direction)
	hs.eventtap.keyStroke({ "ctrl", "fn" }, direction, 0)
end

-- 辅助函数：打开 Mission Control 并立即展开顶部桌面预览条
local function openMissionControlWithPreview()
	hs.spaces.toggleMissionControl()

	local screen = hs.mouse.getCurrentScreen()
	if not screen then
		return
	end
	local screenFrame = screen:fullFrame()

	-- 延迟 0.25 秒等待动画开始，随后将鼠标移至屏幕顶部中央触发缩略图展开
	hs.timer.doAfter(0.25, function()
		hs.mouse.absolutePosition({
			x = screenFrame.x + screenFrame.w / 2,
			y = screenFrame.y + 5,
		})
	end)
end

-- 监听左键、右键及其他鼠标键的按下与松开事件（设为全局变量防止垃圾回收）
spaceMouseTap = hs.eventtap.new({
	hs.eventtap.event.types.leftMouseDown,
	hs.eventtap.event.types.leftMouseUp,
	hs.eventtap.event.types.rightMouseDown,
	hs.eventtap.event.types.rightMouseUp,
	hs.eventtap.event.types.otherMouseDown,
	hs.eventtap.event.types.otherMouseUp,
}, function(event)
	local flags = event:getFlags()
	local eventType = event:getType()
	local button = event:getProperty(hs.eventtap.event.properties.mouseEventButtonNumber)

	local onlyCtrl = flags.ctrl and not flags.alt and not flags.cmd and not flags.shift
	local onlyAlt = flags.alt and not flags.ctrl and not flags.cmd and not flags.shift

	-- 无关修饰键直接放行
	if not onlyCtrl and not onlyAlt then
		return false
	end

	local isDown = (
		eventType == hs.eventtap.event.types.leftMouseDown
		or eventType == hs.eventtap.event.types.rightMouseDown
		or eventType == hs.eventtap.event.types.otherMouseDown
	)

	-- 1. Ctrl + 鼠标左键/右键：切换桌面空间
	if onlyCtrl then
		if button == 0 then
			if isDown then
				hs.timer.doAfter(0, function()
					switchSpace("left")
				end)
			end
			return true -- Down 和 Up 全部拦截，避免触发右键菜单
		elseif button == 1 then
			if isDown then
				hs.timer.doAfter(0, function()
					switchSpace("right")
				end)
			end
			return true
		end

	-- 2. Alt (Option) + 鼠标左键：打开 Mission Control 并展开桌面预览
	elseif onlyAlt then
		if button == 0 then
			if isDown then
				hs.timer.doAfter(0, openMissionControlWithPreview)
			end
			return true
		end
	end

	return false
end)

spaceMouseTap:start()

hs.alert.show("Hammerspoon 空间鼠标配置已加载")

