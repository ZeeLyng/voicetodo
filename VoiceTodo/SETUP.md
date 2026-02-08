# VoiceTodo — Xcode Setup Guide

## Quick Start (5 minutes)

### 1. Create Xcode Project
1. Open Xcode → File → New → Project
2. Choose **App** (iOS)
3. Settings:
   - Product Name: `VoiceTodo`
   - Team: Your Apple Developer account
   - Organization Identifier: `com.yourname`
   - Interface: **SwiftUI**
   - Language: **Swift**
   - Storage: **Core Data** (check the box — this generates the .xcdatamodeld)
   - Check **Use CloudKit**
4. Save to a temporary location

### 2. Replace Source Files
1. Delete all generated `.swift` files in the Xcode project
2. Copy the entire `VoiceTodo/` folder contents from this repo into the Xcode project's `VoiceTodo/` directory
3. In Xcode, right-click the VoiceTodo group → "Add Files to VoiceTodo" → select all `.swift` files
4. Make sure all files are added to the VoiceTodo target

### 3. Configure Core Data Model
Open `VoiceTodo.xcdatamodeld` and create these entities:

#### TaskItemEntity
| Attribute | Type |
|-----------|------|
| id | UUID |
| title | String |
| notes | Optional String |
| status | String (default: "backlog") |
| progressPercent | Integer 16 |
| priority | String (default: "medium") |
| dueAt | Optional Date |
| remindAt | Optional Date |
| recurrenceRule | Optional String |
| tags | Optional String |
| createdAt | Date |
| updatedAt | Date |
| completedAt | Optional Date |
| isDeleted | Boolean (default: NO) |

Relationships:
- `list` → TaskListEntity (To One, Optional, Nullify)
- `events` → TaskEventEntity (To Many, Optional, Cascade)
- `notifications` → NotificationScheduleEntity (To Many, Optional, Cascade)

**Codegen: Manual/None** (we have our own NSManagedObject subclasses)

#### TaskListEntity
| Attribute | Type |
|-----------|------|
| id | UUID |
| name | String |
| colorHex | Optional String |
| iconName | Optional String |
| sortOrder | Integer 16 (default: 0) |
| createdAt | Date |

Relationships:
- `tasks` → TaskItemEntity (To Many, Optional, Nullify)

**Codegen: Manual/None**

#### TaskEventEntity
| Attribute | Type |
|-----------|------|
| id | UUID |
| eventType | String |
| fieldChanged | Optional String |
| oldValue | Optional String |
| newValue | Optional String |
| voiceTranscript | Optional String |
| timestamp | Date |

Relationships:
- `task` → TaskItemEntity (To One, Optional, Nullify)

**Codegen: Manual/None**

#### NotificationScheduleEntity
| Attribute | Type |
|-----------|------|
| id | UUID |
| notificationIdentifier | String |
| scheduledAt | Date |
| deliveredAt | Optional Date |
| snoozedUntil | Optional Date |
| snoozeCount | Integer 16 (default: 0) |
| statusValue | String (default: "pending") |
| isOverdueEscalation | Boolean (default: NO) |

Relationships:
- `task` → TaskItemEntity (To One, Optional, Nullify)

**Codegen: Manual/None**

### 4. Configure Capabilities
In your target's Signing & Capabilities:
1. Add **iCloud** → check CloudKit → add container `iCloud.com.yourteam.VoiceTodo`
2. Add **Background Modes** → check "Background fetch" and "Remote notifications"
3. Add **Push Notifications**

### 5. Add Info.plist Keys
The `Info.plist` file has the required keys. If Xcode generated its own, merge these:
- `NSMicrophoneUsageDescription`
- `NSSpeechRecognitionUsageDescription`

### 6. Build & Run
1. Select an iPhone simulator (iPhone 15 Pro recommended)
2. Build (⌘B) and run (⌘R)
3. You'll see the onboarding flow first
4. Grant permissions when prompted
5. Tap the mic button and try: "Add buy groceries due tomorrow at 5pm"

## Architecture Overview

```
VoiceTodoApp.swift          ← App entry, dependency injection
├── Models/                 ← Core Data entities + ParsedCommand
├── Stores/                 ← TaskStore (CRUD + queries)
├── Voice/                  ← VoiceManager, CommandParser, DateParser, CommandExecutor
├── Notifications/          ← NotificationManager, NotificationDelegate
├── Views/
│   ├── MainTabView.swift   ← Tab controller
│   ├── Today/              ← Today + overdue view
│   ├── Inbox/              ← Unassigned tasks
│   ├── Lists/              ← Lists + list detail
│   ├── Detail/             ← Task detail + manual add
│   ├── Voice/              ← Voice input sheet + confirmation card
│   ├── Settings/           ← Settings view
│   ├── Onboarding/         ← Welcome flow
│   └── Components/         ← TaskRow, FloatingMicButton, UndoToast
└── Utilities/              ← Haptics
```

## Testing on Device
- Voice recognition **requires a physical device** or Xcode 15+ simulator with mic support
- Notifications can be tested in simulator using `xcrun simctl push`
- CloudKit sync requires a real device with iCloud signed in

## Troubleshooting
- **"No such module"**: Clean build (⌘⇧K) and rebuild
- **Core Data crash**: Ensure all entity codegen is set to Manual/None
- **Mic not working in simulator**: Use a physical device
- **CloudKit errors**: Ensure you're signed into iCloud in Settings
