# Zoom Chat Alert System

A Hammerspoon-based system that provides audio notifications for new Zoom chat messages with precision filtering to avoid false alerts.

## Features

- 🔔 Audio alerts for new chat messages in Zoom meetings
- 🎯 Debounce timer prevents alerts while typing (3-second delay)
- 🚫 Filters out system notifications, timestamps, and UI elements
- 📱 Auto-starts when Zoom launches, stops when Zoom quits
- 🔊 Uses "Submarine" sound for notifications

## Setup

1. **Install Hammerspoon**: Download from [hammerspoon.org](https://www.hammerspoon.org/)

2. **Replace Hammerspoon config**: 
   ```bash
   cp init.lua ~/.hammerspoon/init.lua
   ```

3. **Reload Hammerspoon**: Click Hammerspoon menu bar icon → "Reload Config"

4. **Grant Accessibility Permissions**: 
   - System Preferences → Security & Privacy → Privacy → Accessibility
   - Add Hammerspoon and grant permissions

## How It Works

- Monitors Zoom chat windows using macOS Accessibility API
- Detects new text content every 2 seconds
- When new messages appear, starts 3-second debounce timer
- Timer resets if more changes occur (while typing)
- Alert plays only after 3 seconds of no changes (message posted)

## Manual Testing

Open Hammerspoon console and run:
```lua
testChatDetection()
```

## Troubleshooting

- Ensure Zoom is running and chat window is open
- Check Hammerspoon console for debug output
- Verify accessibility permissions are granted
- Test with `diagnoseZoomWindows()` function

## Technical Details

- **Language**: Lua (Hammerspoon)
- **Detection Method**: Accessibility API + AppleScript fallback
- **Polling Interval**: 2 seconds
- **Debounce Delay**: 3 seconds
- **Sound**: macOS "Submarine" system sound

## Author

Built for Balaji Sundararaman, August 2025
