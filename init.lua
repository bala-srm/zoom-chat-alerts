-- Zoom Chat Precision Notifier - Enhanced False Alarm Prevention
-- Built for Balaji, August 2025 ⚙️🎯💬

hs.application.enableSpotlightForNameSearches(true)

local alertSound = hs.sound.getByName("Submarine")
local lastActualMessages = {}
local chatWatcherTimer = nil
local lastMessageCount = 0
local lastDetectionTime = 0
local debounceTimer = nil

-- 🎯 Simple message detection with basic filtering
function isActualPostedMessage(text, role)
    if not text or text == "" or type(text) ~= "string" then 
        return false 
    end
    
    text = tostring(text)
    
    -- Filter out timestamps and UI elements
    if string.match(text, "^%d+:%d+ [AP]M$") then return false end
    if text == "Everyone" or text == "New chat" or text == "Meeting chat" or text == "You" then return false end
    if string.match(text, "Who can see your messages") or string.match(text, "Message everyone") then return false end
    if string.match(text, "Zoom Meeting") or string.match(text, "Balaji Sundararaman") then return false end
    
    -- Accept substantial text content
    if string.len(text) >= 2 and not string.match(text, "^[%d:%s%p]*$") then
        print("✅ ACCEPTED message: " .. text)
        return true
    end
    
    return false
end

-- 🧠 Extract only actual posted messages from all detected text
function getActualChatMessages(allLines, allRoles)
    local actualMessages = {}
    
    -- First pass: collect all text for context analysis
    local allTexts = {}
    for i, line in ipairs(allLines) do
        table.insert(allTexts, line)
    end
    
    -- Second pass: filter for actual posted messages
    for i, line in ipairs(allLines) do
        local role = "AXStaticText" -- Default role
        if allRoles and allRoles[i] then
            role = allRoles[i]
        end
        
        if isActualPostedMessage(line, role) then
            local cleaned = line:gsub("^%s*(.-)%s*$", "%1") -- trim whitespace
            if cleaned ~= "" then
                table.insert(actualMessages, cleaned)
            end
        end
    end
    
    return actualMessages
end

-- 🔍 Compare actual message content with debounce
function hasNewActualMessages(currentMessages)
    -- Check if we have any new messages by content comparison
    for _, currentMsg in ipairs(currentMessages) do
        local isNew = true
        for _, lastMsg in ipairs(lastActualMessages) do
            if currentMsg == lastMsg then
                isNew = false
                break
            end
        end
        if isNew then
            print("🆕 POTENTIAL NEW MESSAGE: " .. currentMsg)
            
            -- Cancel existing debounce timer
            if debounceTimer then
                debounceTimer:stop()
            end
            
            -- Start new debounce timer - wait 3 seconds before alerting
            debounceTimer = hs.timer.doAfter(3, function()
                print("🔔 DEBOUNCE COMPLETE - PLAYING ALERT FOR: " .. currentMsg)
                if alertSound then
                    alertSound:play()
                end
                debounceTimer = nil
            end)
            
            return false -- Don't alert immediately
        end
    end
    
    return false
end

-- 🔍 Comprehensive diagnostic function to find Zoom processes and windows
function diagnoseZoomWindows()
    -- First, let's check what Zoom-related processes are running
    local processScript = [[
        tell application "System Events"
            set allProcesses to name of every process
            set zoomProcesses to {}
            repeat with processName in allProcesses
                if processName contains "zoom" or processName contains "Zoom" or processName is "zoom.us" then
                    copy processName to end of zoomProcesses
                end if
            end repeat
            -- Also try common Zoom process names directly
            set commonZoomNames to {"zoom.us", "Zoom", "zoom", "ZoomOpener"}
            repeat with zoomName in commonZoomNames
                try
                    tell process zoomName
                        set processExists to true
                    end tell
                    if zoomProcesses does not contain zoomName then
                        copy zoomName to end of zoomProcesses
                    end if
                on error
                    -- Process doesn't exist, continue
                end try
            end repeat
            return my listToString(zoomProcesses)
        end tell
        
        on listToString(lst)
            set AppleScript's text item delimiters to "|||"
            set result to lst as string
            set AppleScript's text item delimiters to ""
            return result
        end
    ]]
    
    local ok, result = hs.osascript.applescript(processScript)
    if ok and result and result ~= "" then
        print("🔍 Found Zoom-related processes:")
        local processes = {}
        for line in result:gmatch("[^|||]+") do
            local clean = line:gsub("^%s*(.-)%s*$", "%1")
            if clean ~= "" then 
                print("  " .. clean)
                table.insert(processes, clean)
            end
        end
        
        -- Now try to get windows from each Zoom process
        for _, processName in ipairs(processes) do
            print("🔍 Checking windows for process: " .. processName)
            local windowScript = [[
                tell application "System Events"
                    try
                        tell process "]] .. processName .. [["
                            set allWindows to windows
                            set windowInfo to {}
                            repeat with w in allWindows
                                try
                                    set windowName to name of w
                                    set windowRole to role of w
                                    copy ("Window: " & windowName & " (Role: " & windowRole & ")") to end of windowInfo
                                end try
                            end repeat
                            return my listToString(windowInfo)
                        end tell
                    on error errMsg
                        return "Error: " & errMsg
                    end try
                end tell
                
                on listToString(lst)
                    set AppleScript's text item delimiters to "|||"
                    set result to lst as string
                    set AppleScript's text item delimiters to ""
                    return result
                end
            ]]
            
            local windowOk, windowResult = hs.osascript.applescript(windowScript)
            if windowOk and windowResult and windowResult ~= "" and not windowResult:match("Error:") then
                print("  ✅ Windows found:")
                for line in windowResult:gmatch("[^|||]+") do
                    local clean = line:gsub("^%s*(.-)%s*$", "%1")
                    if clean ~= "" then 
                        print("    " .. clean)
                    end
                end
            else
                print("  ❌ No windows or error: " .. tostring(windowResult))
            end
        end
        
        return processes
    else
        print("❌ No Zoom processes found")
        return nil
    end
end

-- 🔄 Enhanced approach using both Hammerspoon and AppleScript
function getRelevantChatLines()
    -- First try Hammerspoon approach
    local zoomApp = hs.application.find("zoom.us")
    if not zoomApp then
        print("❌ Zoom application not found via Hammerspoon")
        return {}, "Zoom not found"
    end
    
    print("✅ Found Zoom application via Hammerspoon")
    local windows = zoomApp:allWindows()
    print("🔍 Found " .. #windows .. " Zoom windows")
    
    for i, window in ipairs(windows) do
        local title = window:title()
        print("  Window " .. i .. ": " .. (title or "[No Title]"))
        
        -- Look for chat-related windows
        if title and (title:lower():find("chat") or title:lower():find("meeting")) then
            print("🎯 Found potential chat window: " .. title)
            
            -- Try to get window content using accessibility
            local axApp = hs.axuielement.applicationElement(zoomApp)
            if axApp then
                local axWindows = axApp:attributeValue("AXWindows")
                if axWindows then
                    for _, axWindow in ipairs(axWindows) do
                        local windowTitle = axWindow:attributeValue("AXTitle")
                        if windowTitle and windowTitle == title then
                            print("🔍 Examining accessibility elements for: " .. title)
                            
                            -- Enhanced recursive function to get ALL text elements
                            local function getAllTextElements(element, depth)
                                depth = depth or 0
                                if depth > 15 then return {} end -- Increased depth limit
                                
                                local textElements = {}
                                local role = element:attributeValue("AXRole")
                                local value = element:attributeValue("AXValue")
                                
                                -- Capture all text elements for detection
                                if value and value ~= "" then
                                    table.insert(textElements, {value = value, role = role})
                                end
                                
                                -- Recursively check children
                                local children = element:attributeValue("AXChildren")
                                if children then
                                    for _, child in ipairs(children) do
                                        local childElements = getAllTextElements(child, depth + 1)
                                        for _, childElement in ipairs(childElements) do
                                            table.insert(textElements, childElement)
                                        end
                                    end
                                end
                                
                                return textElements
                            end
                            
                            local textElements = getAllTextElements(axWindow)
                            
                            if textElements and #textElements > 0 then
                                print("📝 Found " .. #textElements .. " text elements")
                                local messages = {}
                                local roles = {}
                                for _, textElement in ipairs(textElements) do
                                    local value = textElement.value
                                    local role = textElement.role
                                    print("🔍 Raw element: " .. value .. " (Role: " .. (role or "unknown") .. ")")
                                    table.insert(messages, value)
                                    table.insert(roles, role)
                                end
                                return messages, nil, roles
                            else
                                print("❌ No text elements found in window")
                            end
                        end
                    end
                end
            end
        end
    end
    
    -- Fallback to AppleScript if Hammerspoon approach fails
    print("🔄 Falling back to AppleScript approach...")
    return getRelevantChatLinesAppleScript()
end

-- 📜 Fallback: Enhanced AppleScript to extract chat messages with multiple approaches
function getRelevantChatLinesAppleScript()
    -- Try multiple approaches to get chat content
    local approaches = {
        -- Approach 1: Look for chat window and get all text elements
        [[
            tell application "System Events"
                try
                    tell process "zoom.us"
                        set chatWindows to (windows whose name contains "Chat")
                        if (count of chatWindows) > 0 then
                            set chatWindow to item 1 of chatWindows
                            set allElements to entire contents of chatWindow
                            set messageLines to {}
                            repeat with elem in allElements
                                try
                                    if role of elem is "AXStaticText" then
                                        set val to (value of elem) as string
                                        if val is not "" and val does not contain "Meeting chat" and val does not contain "Zoom Meeting" and val does not contain "Chat" then
                                            copy val to end of messageLines
                                        end if
                                    end if
                                end try
                            end repeat
                            return my listToString(messageLines)
                        end if
                    end tell
                end try
                return "No chat window found"
            end tell
            
            on listToString(lst)
                set AppleScript's text item delimiters to "|||"
                set result to lst as string
                set AppleScript's text item delimiters to ""
                return result
            end
        ]],
        -- Approach 2: Look for scroll areas which often contain chat content
        [[
            tell application "System Events"
                try
                    tell process "zoom.us"
                        set chatWindows to (windows whose name contains "Chat")
                        if (count of chatWindows) > 0 then
                            set chatWindow to item 1 of chatWindows
                            set scrollAreas to scroll areas of chatWindow
                            set messageLines to {}
                            repeat with scrollArea in scrollAreas
                                set textElements to (UI elements of scrollArea whose role is "AXStaticText")
                                repeat with elem in textElements
                                    try
                                        set val to (value of elem) as string
                                        if val is not "" then
                                            copy val to end of messageLines
                                        end if
                                    end try
                                end repeat
                            end repeat
                            return my listToString(messageLines)
                        end if
                    end tell
                end try
                return "No scroll areas found"
            end tell
            
            on listToString(lst)
                set AppleScript's text item delimiters to "|||"
                set result to lst as string
                set AppleScript's text item delimiters to ""
                return result
            end
        ]]
    }
    
    for i, script in ipairs(approaches) do
        print("🔍 Trying chat extraction approach " .. i)
        local ok, result = hs.osascript.applescript(script)
        if ok and result and result ~= "" and not result:match("No.*found") then
            print("✅ Approach " .. i .. " succeeded")
            -- Split the returned string on our custom delimiter
            local lines = {}
            for line in result:gmatch("[^|||]+") do
                local clean = line:gsub("^%s*(.-)%s*$", "%1")
                if clean ~= "" and not clean:match("^%s*$") then 
                    table.insert(lines, clean) 
                end
            end
            return lines, nil
        else
            print("❌ Approach " .. i .. " failed: " .. tostring(result))
        end
    end
    
    return {}, "All approaches failed"
end

-- 🚦 Enhanced start/stop logic with false alarm prevention
function startChatWatcher()
    if chatWatcherTimer then return end
    print("🟢 Zoom chat watcher started with enhanced filtering.")

    chatWatcherTimer = hs.timer.doEvery(2, function()
        local lines, err, roles = getRelevantChatLines()
        
        if err then return end
        if #lines == 0 then return end
        
        local actualMessages = getActualChatMessages(lines, roles)
        
        -- Just check for new messages - debounce handled in hasNewActualMessages
        hasNewActualMessages(actualMessages)
        
        lastActualMessages = actualMessages
    end)
end

function stopChatWatcher()
    if chatWatcherTimer then
        chatWatcherTimer:stop()
        chatWatcherTimer = nil
        lastActualMessages = {}
        lastMessageCount = 0
        print("🛑 Zoom chat watcher stopped.")
    end
end

-- 👀 App lifecycle binding with debug output
zoomWatcher = hs.application.watcher.new(function(appName, eventType)
    print("🔍 App event detected: " .. appName .. " - " .. tostring(eventType))
    if appName == "zoom.us" then
        print("✅ Zoom detected!")
        if eventType == hs.application.watcher.launched then
            print("🚀 Zoom launched, starting chat watcher in 3 seconds...")
            hs.timer.doAfter(3, startChatWatcher)
        elseif eventType == hs.application.watcher.terminated then
            print("❌ Zoom terminated, stopping chat watcher...")
            stopChatWatcher()
        end
    end
end)

zoomWatcher:start()
print("🎯 Zoom watcher started, waiting for Zoom app events...")

-- 🧪 Manual test function - call this to test detection
function testChatDetection()
    print("🧪 MANUAL TEST: Checking chat detection...")
    local lines, err, roles = getRelevantChatLines()
    
    if err then
        print("❌ Test failed - Error: " .. tostring(err))
        return
    end
    
    print("🔍 Test found " .. #lines .. " total lines:")
    for i, line in ipairs(lines) do
        local role = roles and roles[i] or "unknown"
        print("  " .. i .. ": [" .. role .. "] " .. line)
    end
    
    local actualMessages = getActualChatMessages(lines, roles)
    print("💬 Test extracted " .. #actualMessages .. " actual messages:")
    for i, msg in ipairs(actualMessages) do
        print("  " .. i .. ": " .. msg)
    end
    
    print("📊 Current tracking: " .. #lastActualMessages .. " previous messages")
    
    -- Test the comparison logic
    if hasNewActualMessages(actualMessages) then
        print("🔔 TEST RESULT: Would trigger alert!")
    else
        print("✅ TEST RESULT: No alert would trigger")
    end
end

-- Check if Zoom is already running
local zoomApp = hs.application.find("zoom.us")
if zoomApp then
    print("📱 Zoom is already running, starting chat watcher...")
    startChatWatcher()
    print("🧪 To manually test detection, run: testChatDetection()")
else
    print("⏳ Zoom not currently running, waiting for launch...")
end
