# VoiceTodo — iPhone Voice-Controlled To-Do App
## Complete PRD + Technical Design + Implementation Plan

**Version:** 1.0 MVP
**Date:** 2026-02-07
**Target:** iOS 17+ / iPhone only
**Language:** Swift 5.9+ / SwiftUI

---

## Assumptions & Defaults

- Target: English only for MVP. Locale-aware date parsing.
- No backend server for MVP (Option A: on-device + iCloud).
- Minimum iOS 17 (leverages latest Speech APIs, interactive widgets).
- Single-user model; multi-user collaboration is out of scope.
- No Apple Watch or iPad build in MVP.
- All voice processing uses Apple Speech framework (no audio leaves device).
- NLU uses deterministic rule-based parser + NSDataDetector for dates; LLM fallback spec provided but not required for MVP.
- Default timezone: device timezone. Travel-aware via `TimeZone.current` at scheduling time.
- Quiet hours default: 10pm–7am, respects iOS Focus modes.

---

# 1. PRD — Product Requirements Document

## 1.1 Product Vision

A to-do app where you speak naturally to create, update, query, and complete tasks. The app confirms understanding, tracks progress through defined states, and sends smart notifications—all without a backend server.

## 1.2 User Stories

| ID | Story | Priority |
|----|-------|----------|
| US-01 | As a user, I can tap a mic button and say "Add buy groceries to my personal list due Saturday" and the app creates the task. | P0 |
| US-02 | As a user, I see a confirmation card showing what the app understood, with an "Edit" button to correct mistakes. | P0 |
| US-03 | As a user, I can view tasks grouped by Today (due today + overdue), Inbox, and Lists/Projects. | P0 |
| US-04 | As a user, I can say "Mark buy groceries done" and the task moves to Done status. | P0 |
| US-05 | As a user, I receive a local notification at the reminder time with actions: Mark Done, Snooze 15min, Open. | P0 |
| US-06 | As a user, I can say "Snooze groceries 30 minutes" from the app or notification. | P0 |
| US-07 | As a user, I can say "Show me overdue tasks" and see a filtered list. | P0 |
| US-08 | As a user, I can change task priority, due date, list, notes, or status by voice. | P0 |
| US-09 | As a user, I can undo my last voice action within 10 seconds via an undo toast. | P1 |
| US-10 | As a user, I can set recurring tasks (daily, weekly, custom). | P1 |
| US-11 | As a user, my tasks sync across my iPhones via iCloud/CloudKit. | P1 |
| US-12 | As a user, I can create and manage custom lists (Work, Home, Personal, etc.). | P0 |
| US-13 | As a user, I can set a task to In Progress or Blocked status. | P0 |
| US-14 | As a user, I can optionally set percent-complete on a task. | P2 |
| US-15 | As a user, when my voice command is ambiguous the app asks a clarifying question. | P0 |
| US-16 | As a user, I can delete a task by voice or swipe. | P0 |
| US-17 | As a user, notifications respect my quiet hours and Focus mode. | P1 |
| US-18 | As a user, the app is fully accessible via VoiceOver. | P0 |

## 1.3 Acceptance Criteria (Key Flows)

### AC-01: Voice Task Creation
```
GIVEN the user taps the mic button
WHEN they say "Remind me to send payroll report tomorrow at 7pm, high priority, work list"
THEN the app displays a confirmation card:
  - Title: "Send payroll report"
  - Due: tomorrow at 7:00 PM
  - Reminder: 30 min before (default)
  - Priority: High
  - List: Work
  - Status: Backlog
AND the user can tap "Confirm" or "Edit"
AND on Confirm, the task is persisted to Core Data
AND a local notification is scheduled for the remind_at time
```

### AC-02: Notification Actions
```
GIVEN a reminder notification fires
WHEN the user long-presses the notification
THEN they see three actions: "Mark Done", "Snooze 15 min", "Open"
AND "Mark Done" sets status=done and cancels further reminders
AND "Snooze 15 min" reschedules the notification +15 minutes
AND "Open" launches the app to the task detail view
```

### AC-03: Ambiguity Resolution
```
GIVEN the user says "Remind me Friday"
WHEN no time is specified
THEN the app asks "What time on Friday?" via a voice/text prompt
AND waits for the user's response before creating the task
```

### AC-04: Disambiguation
```
GIVEN the user says "Mark report done"
WHEN multiple tasks contain "report" in the title
THEN the app shows a numbered list of matching tasks
AND the user can tap or say the number to select one
```

---

# 2. Technical Design

## 2.1 Architecture Decision: Option A (On-Device + iCloud)

**Chosen: Option A** for the following reasons:

| Factor | Option A (On-device) | Option B (Backend) |
|--------|---------------------|-------------------|
| Privacy | All data on-device/iCloud. No third-party servers. | Requires server trust + GDPR compliance. |
| Latency | Instant local operations. | Network-dependent for every action. |
| Cost | $0 infrastructure (Apple's free CloudKit tier: 1GB). | Server hosting from day 1. |
| Offline | Fully functional offline. | Degraded without connectivity. |
| Complexity | Lower; single codebase. | API + database + auth + deployment. |
| Notifications | Local notifications, no APNs server needed. | Requires APNs + server-side scheduling. |
| Cross-device | CloudKit handles sync transparently. | Custom sync logic. |

**What changes for Option B (future):**
- Replace Core Data with a REST/GraphQL API backed by PostgreSQL.
- Replace local notifications with server-triggered APNs push.
- Move NLU parsing to a server (enables LLM-based parsing without on-device model).
- Add JWT auth, rate limiting, analytics pipeline.
- iOS client becomes a thin view layer with URLSession/async networking.

## 2.2 Architecture Diagram

```
┌─────────────────────────────────────────────────┐
│                  SwiftUI Views                   │
│  TodayView │ InboxView │ ListsView │ DetailView │
│                  VoiceInputView                  │
└──────────────────┬──────────────────────────────┘
                   │
         ┌─────────┴─────────┐
         │   VoiceManager    │ ← Apple Speech Framework
         │  (STT + session)  │   AVAudioSession
         └─────────┬─────────┘
                   │ transcript (String)
         ┌─────────┴─────────┐
         │  CommandParser     │ ← Rule-based NLU
         │  (Intent+Entity)  │   NSDataDetector, NLTagger
         └─────────┬─────────┘
                   │ ParsedCommand
         ┌─────────┴─────────┐
         │  CommandExecutor   │ ← Orchestrates CRUD + notifications
         └────┬─────────┬────┘
              │         │
    ┌─────────┴──┐  ┌───┴──────────────┐
    │ TaskStore   │  │ NotificationMgr  │
    │ (Core Data) │  │ (UNUserNotif.)   │
    │ + CloudKit  │  └──────────────────┘
    └─────────────┘
```

## 2.3 Data Flow: Voice → Task Creation

```
1. User taps mic → VoiceManager starts AVAudioSession + SFSpeechRecognizer
2. Real-time partial transcripts displayed in VoiceInputView
3. User releases mic (or silence detected) → final transcript
4. CommandParser.parse(transcript) → ParsedCommand
5. If needs_clarification: show clarifying question UI, wait, re-parse
6. If confidence < 0.5: show "I didn't understand, please try again"
7. If confidence ≥ 0.5: show ConfirmationCard with parsed fields
8. User taps Confirm → CommandExecutor.execute(command)
9. CommandExecutor:
   a. TaskStore.createTask(fields) → persists to Core Data
   b. NotificationManager.schedule(task) → creates UNNotificationRequest
   c. TaskEventStore.log(event) → audit trail for undo
10. Undo toast shown for 10 seconds
11. CloudKit sync triggers automatically via NSPersistentCloudKitContainer
```

---

# 3. Data Model

## 3.1 Core Data Entities

### TaskItem
```swift
@Entity
class TaskItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var notes: String?
    var status: String          // "backlog", "in_progress", "blocked", "done"
    var progressPercent: Int16?  // 0-100, optional
    var priority: String        // "low", "medium", "high", "urgent"
    var dueAt: Date?
    var remindAt: Date?
    var recurrenceRule: String?  // "daily", "weekly:mon,wed,fri", "monthly:15", etc.
    var tags: String?           // comma-separated for simplicity
    var createdAt: Date
    var updatedAt: Date
    var completedAt: Date?
    var isDeleted: Bool         // soft delete for undo

    @Relationship var list: TaskList?
    @Relationship(inverse: \TaskEvent.task) var events: [TaskEvent]
    @Relationship(inverse: \NotificationSchedule.task) var notifications: [NotificationSchedule]
}
```

### TaskList
```swift
@Entity
class TaskList {
    @Attribute(.unique) var id: UUID
    var name: String            // "Work", "Home", "Personal"
    var colorHex: String?       // e.g. "#FF5733"
    var iconName: String?       // SF Symbol name
    var sortOrder: Int16
    var createdAt: Date

    @Relationship(inverse: \TaskItem.list) var tasks: [TaskItem]
}
```

### TaskEvent (Audit Log)
```swift
@Entity
class TaskEvent {
    @Attribute(.unique) var id: UUID
    var eventType: String       // "created", "updated", "status_changed", "deleted", "restored"
    var fieldChanged: String?   // "title", "status", "dueAt", etc.
    var oldValue: String?       // serialized previous value
    var newValue: String?       // serialized new value
    var timestamp: Date
    var voiceTranscript: String? // original utterance that caused this

    @Relationship var task: TaskItem?
}
```

### NotificationSchedule
```swift
@Entity
class NotificationSchedule {
    @Attribute(.unique) var id: UUID
    var notificationIdentifier: String  // UNNotificationRequest identifier
    var scheduledAt: Date               // when it should fire
    var deliveredAt: Date?              // when it actually fired
    var snoozedUntil: Date?             // if snoozed
    var snoozeCount: Int16
    var status: String                  // "pending", "delivered", "snoozed", "canceled"
    var isOverdueEscalation: Bool       // true if this is a daily nag

    @Relationship var task: TaskItem?
}
```

## 3.2 Equivalent SQL (for reference / Option B)

```sql
CREATE TABLE task_list (
    id          TEXT PRIMARY KEY,
    name        TEXT NOT NULL,
    color_hex   TEXT,
    icon_name   TEXT,
    sort_order  INTEGER DEFAULT 0,
    created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE task_item (
    id               TEXT PRIMARY KEY,
    title            TEXT NOT NULL,
    notes            TEXT,
    status           TEXT NOT NULL DEFAULT 'backlog'
                     CHECK(status IN ('backlog','in_progress','blocked','done')),
    progress_percent INTEGER CHECK(progress_percent BETWEEN 0 AND 100),
    priority         TEXT NOT NULL DEFAULT 'medium'
                     CHECK(priority IN ('low','medium','high','urgent')),
    list_id          TEXT REFERENCES task_list(id),
    due_at           TIMESTAMP,
    remind_at        TIMESTAMP,
    recurrence_rule  TEXT,
    tags             TEXT,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    completed_at     TIMESTAMP,
    is_deleted       BOOLEAN DEFAULT FALSE
);

CREATE TABLE task_event (
    id               TEXT PRIMARY KEY,
    task_id          TEXT REFERENCES task_item(id),
    event_type       TEXT NOT NULL,
    field_changed    TEXT,
    old_value        TEXT,
    new_value        TEXT,
    voice_transcript TEXT,
    timestamp        TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE notification_schedule (
    id                      TEXT PRIMARY KEY,
    task_id                 TEXT REFERENCES task_item(id),
    notification_identifier TEXT NOT NULL,
    scheduled_at            TIMESTAMP NOT NULL,
    delivered_at            TIMESTAMP,
    snoozed_until           TIMESTAMP,
    snooze_count            INTEGER DEFAULT 0,
    status                  TEXT DEFAULT 'pending'
                            CHECK(status IN ('pending','delivered','snoozed','canceled')),
    is_overdue_escalation   BOOLEAN DEFAULT FALSE
);

CREATE INDEX idx_task_status ON task_item(status);
CREATE INDEX idx_task_due ON task_item(due_at);
CREATE INDEX idx_task_list ON task_item(list_id);
CREATE INDEX idx_notif_scheduled ON notification_schedule(scheduled_at);
```

---

# 4. NLU / Parsing Specification

## 4.1 Intent Taxonomy

| Intent | Description | Required Entities | Optional Entities |
|--------|-------------|-------------------|-------------------|
| `create_task` | Create a new task | title | due_at, remind_at, priority, list, recurrence, notes, tags |
| `update_task` | Modify existing task fields | target_title (or task_id) + at least one field | any field |
| `change_status` | Move task to new status | target_title, new_status | progress_percent |
| `query_tasks` | Retrieve/display tasks | query_filter | sort, limit |
| `delete_task` | Soft-delete a task | target_title | — |
| `undo` | Revert last action | — | — |
| `snooze` | Snooze a reminder | target_title | snooze_duration |

## 4.2 Entity Extraction Rules

### Title Extraction
- Everything after intent trigger words that isn't a recognized entity.
- Trigger phrases: "add", "create", "remind me to", "new task", "I need to", "don't forget to"
- The title is the noun-phrase/verb-phrase between the trigger and the first recognized entity keyword.

### Date/Time Parsing (NSDataDetector + custom rules)
```
"tomorrow"          → next calendar day, default 9:00 AM
"tomorrow at 7pm"   → next calendar day, 19:00
"Friday"            → next occurring Friday, 9:00 AM
"next Monday"       → Monday of next week, 9:00 AM
"in 2 hours"        → now + 2 hours
"January 15th"      → 2026-01-15 (or 2027 if past), 9:00 AM
"end of day"        → today 17:00
"tonight"           → today 20:00
"this weekend"      → Saturday 9:00 AM
```

### Priority Keywords
```
"urgent" / "asap" / "critical"     → urgent
"high" / "important" / "high pri"  → high
"medium" / "normal"                → medium (default)
"low" / "low priority" / "minor"   → low
```

### List/Project Keywords
```
"work list" / "for work" / "work project"       → Work
"home list" / "for home" / "home project"        → Home
"personal" / "personal list"                     → Personal
"<list_name> list" / "in <list_name>"            → fuzzy-match against existing lists
```

### Status Keywords
```
"done" / "complete" / "finished" / "completed"   → done
"in progress" / "started" / "working on"         → in_progress
"blocked" / "stuck" / "waiting"                  → blocked
"backlog" / "not started" / "to do"              → backlog
```

### Recurrence Keywords
```
"every day" / "daily"                            → daily
"every week" / "weekly"                          → weekly
"every Monday" / "every mon"                     → weekly:mon
"every weekday"                                  → weekly:mon,tue,wed,thu,fri
"every month" / "monthly"                        → monthly
"every month on the 15th"                        → monthly:15
```

## 4.3 — 25 Example Utterances with Parsed JSON

### 1. Simple create
**Input:** "Add buy groceries"
```json
{
  "intent": "create_task",
  "title": "Buy groceries",
  "due_at": null,
  "remind_at": null,
  "list": null,
  "priority": "medium",
  "status": "backlog",
  "recurrence": null,
  "confidence": 0.95,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 2. Create with due date
**Input:** "Remind me to send payroll report tomorrow at 7pm"
```json
{
  "intent": "create_task",
  "title": "Send payroll report",
  "due_at": "2026-02-08T19:00:00-08:00",
  "remind_at": "2026-02-08T18:30:00-08:00",
  "list": null,
  "priority": "medium",
  "status": "backlog",
  "recurrence": null,
  "confidence": 0.92,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 3. Create with all fields
**Input:** "Create a high priority task call dentist for Monday at 2pm in my personal list"
```json
{
  "intent": "create_task",
  "title": "Call dentist",
  "due_at": "2026-02-09T14:00:00-08:00",
  "remind_at": "2026-02-09T13:30:00-08:00",
  "list": "Personal",
  "priority": "high",
  "status": "backlog",
  "recurrence": null,
  "confidence": 0.90,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 4. Create recurring
**Input:** "Add take vitamins every morning"
```json
{
  "intent": "create_task",
  "title": "Take vitamins",
  "due_at": "2026-02-08T09:00:00-08:00",
  "remind_at": "2026-02-08T09:00:00-08:00",
  "list": null,
  "priority": "medium",
  "status": "backlog",
  "recurrence": "daily",
  "confidence": 0.88,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 5. Create with relative time
**Input:** "Remind me in 2 hours to pick up dry cleaning"
```json
{
  "intent": "create_task",
  "title": "Pick up dry cleaning",
  "due_at": "2026-02-07T17:30:00-08:00",
  "remind_at": "2026-02-07T17:30:00-08:00",
  "list": null,
  "priority": "medium",
  "status": "backlog",
  "recurrence": null,
  "confidence": 0.93,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 6. Ambiguous — missing time
**Input:** "Remind me Friday to submit expense report"
```json
{
  "intent": "create_task",
  "title": "Submit expense report",
  "due_at": "2026-02-13T09:00:00-08:00",
  "remind_at": null,
  "list": null,
  "priority": "medium",
  "status": "backlog",
  "recurrence": null,
  "confidence": 0.70,
  "needs_clarification": true,
  "clarifying_question": "What time on Friday should I remind you?"
}
```

### 7. Create with notes
**Input:** "Add task review PR notes check the authentication module for work"
```json
{
  "intent": "create_task",
  "title": "Review PR",
  "due_at": null,
  "remind_at": null,
  "list": "Work",
  "priority": "medium",
  "status": "backlog",
  "notes": "Check the authentication module",
  "recurrence": null,
  "confidence": 0.72,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 8. Create urgent
**Input:** "Urgent add fix production bug ASAP for work"
```json
{
  "intent": "create_task",
  "title": "Fix production bug",
  "due_at": null,
  "remind_at": null,
  "list": "Work",
  "priority": "urgent",
  "status": "backlog",
  "recurrence": null,
  "confidence": 0.91,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 9. Mark done
**Input:** "Mark buy groceries done"
```json
{
  "intent": "change_status",
  "target_title": "Buy groceries",
  "new_status": "done",
  "confidence": 0.94,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 10. Mark in progress
**Input:** "I'm working on the expense report"
```json
{
  "intent": "change_status",
  "target_title": "Expense report",
  "new_status": "in_progress",
  "confidence": 0.82,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 11. Mark blocked
**Input:** "The design review is blocked"
```json
{
  "intent": "change_status",
  "target_title": "Design review",
  "new_status": "blocked",
  "confidence": 0.88,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 12. Update due date
**Input:** "Move dentist appointment to next Wednesday at 3pm"
```json
{
  "intent": "update_task",
  "target_title": "Dentist appointment",
  "due_at": "2026-02-11T15:00:00-08:00",
  "remind_at": "2026-02-11T14:30:00-08:00",
  "confidence": 0.89,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 13. Update priority
**Input:** "Set expense report to high priority"
```json
{
  "intent": "update_task",
  "target_title": "Expense report",
  "priority": "high",
  "confidence": 0.93,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 14. Update list
**Input:** "Move groceries to home list"
```json
{
  "intent": "update_task",
  "target_title": "Groceries",
  "list": "Home",
  "confidence": 0.91,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 15. Query today
**Input:** "What's on my list today"
```json
{
  "intent": "query_tasks",
  "query_filter": "today",
  "confidence": 0.96,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 16. Query overdue
**Input:** "Show me overdue tasks"
```json
{
  "intent": "query_tasks",
  "query_filter": "overdue",
  "confidence": 0.97,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 17. Query by list
**Input:** "What do I have for work this week"
```json
{
  "intent": "query_tasks",
  "query_filter": "this_week",
  "list": "Work",
  "confidence": 0.90,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 18. Query by priority
**Input:** "Show urgent tasks"
```json
{
  "intent": "query_tasks",
  "query_filter": "all",
  "priority": "urgent",
  "confidence": 0.94,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 19. Delete task
**Input:** "Delete the vitamins task"
```json
{
  "intent": "delete_task",
  "target_title": "Vitamins",
  "confidence": 0.90,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 20. Undo
**Input:** "Undo that"
```json
{
  "intent": "undo",
  "confidence": 0.98,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 21. Snooze by voice
**Input:** "Snooze groceries 30 minutes"
```json
{
  "intent": "snooze",
  "target_title": "Groceries",
  "snooze_duration_minutes": 30,
  "confidence": 0.92,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 22. Disambiguation needed
**Input:** "Mark report done"
```json
{
  "intent": "change_status",
  "target_title": "report",
  "new_status": "done",
  "confidence": 0.60,
  "needs_clarification": true,
  "clarifying_question": "I found 3 tasks with 'report': 1) Expense report, 2) Payroll report, 3) Design report. Which one?"
}
```

### 23. Create with weekend due
**Input:** "I need to clean the garage this weekend"
```json
{
  "intent": "create_task",
  "title": "Clean the garage",
  "due_at": "2026-02-07T09:00:00-08:00",
  "remind_at": "2026-02-07T08:30:00-08:00",
  "list": null,
  "priority": "medium",
  "status": "backlog",
  "recurrence": null,
  "confidence": 0.85,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 24. Create weekly recurring
**Input:** "Add team standup every weekday at 9:15am for work"
```json
{
  "intent": "create_task",
  "title": "Team standup",
  "due_at": "2026-02-09T09:15:00-08:00",
  "remind_at": "2026-02-09T09:00:00-08:00",
  "list": "Work",
  "priority": "medium",
  "status": "backlog",
  "recurrence": "weekly:mon,tue,wed,thu,fri",
  "confidence": 0.91,
  "needs_clarification": false,
  "clarifying_question": null
}
```

### 25. Update with percent
**Input:** "Set project proposal to 75 percent done"
```json
{
  "intent": "update_task",
  "target_title": "Project proposal",
  "progress_percent": 75,
  "new_status": "in_progress",
  "confidence": 0.87,
  "needs_clarification": false,
  "clarifying_question": null
}
```

## 4.4 Parser Implementation Strategy

### Deterministic Pipeline (MVP)

```swift
struct CommandParser {
    // Pipeline stages run in order:
    // 1. Normalize: lowercase, trim, expand contractions
    // 2. Detect intent via keyword matching
    // 3. Extract entities via NSDataDetector (dates) + regex (priority, list, status)
    // 4. Extract title as remainder after removing recognized entities
    // 5. Compute confidence based on matched entities / expected entities
    // 6. Check ambiguity rules

    func parse(_ transcript: String) -> ParsedCommand {
        let normalized = normalize(transcript)
        let intent = detectIntent(normalized)
        let dates = extractDates(normalized)      // NSDataDetector
        let priority = extractPriority(normalized) // regex
        let list = extractList(normalized)          // fuzzy match
        let status = extractStatus(normalized)      // keyword map
        let recurrence = extractRecurrence(normalized) // regex
        let title = extractTitle(normalized, removing: [dates, priority, list, status, recurrence])
        let confidence = computeConfidence(intent, title, dates)
        let clarification = checkClarification(intent, dates, title)
        return ParsedCommand(...)
    }
}
```

### Date Parsing Detail

```swift
func extractDates(_ text: String) -> [DateEntity] {
    // Layer 1: NSDataDetector for absolute dates
    let detector = try! NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
    let matches = detector.matches(in: text, range: NSRange(text.startIndex..., in: text))

    // Layer 2: Custom regex for relative dates NSDataDetector misses
    let relativePatterns = [
        "in (\\d+) (minutes?|hours?|days?|weeks?)": { /* compute from now */ },
        "end of day": { /* today 17:00 */ },
        "tonight": { /* today 20:00 */ },
        "this weekend": { /* next Saturday 9:00 */ },
    ]

    // Layer 3: Default time assignment
    // If date found but no time → default 9:00 AM
    // remind_at defaults to 30 minutes before due_at
}
```

### LLM Fallback (Phase 2, Optional)

If the deterministic parser confidence is below 0.5, send the transcript to an on-device or server LLM.

**Prompt format:**
```
You are a task parser. Convert the user's voice command into a structured JSON command.

Available intents: create_task, update_task, change_status, query_tasks, delete_task, undo, snooze

User said: "{transcript}"
Current date/time: {iso8601_now}
Existing lists: {list_names}
Existing task titles: {recent_titles}

Return ONLY valid JSON matching this schema:
{
  "intent": string,
  "title": string | null,
  "target_title": string | null,
  "due_at": ISO8601 | null,
  "remind_at": ISO8601 | null,
  "priority": "low"|"medium"|"high"|"urgent" | null,
  "list": string | null,
  "new_status": string | null,
  "recurrence": string | null,
  "confidence": float,
  "needs_clarification": boolean,
  "clarifying_question": string | null
}
```

**Privacy rules:**
- Never send raw audio to any server.
- Only send the text transcript.
- For on-device: use Core ML model if available (Apple Intelligence in iOS 18.4+).
- Validate LLM output against the same schema; reject malformed JSON and fall back to deterministic result.

---

# 5. Notification Rulebook

## 5.1 Scheduling Rules

| Event | Action |
|-------|--------|
| Task created with `remind_at` | Schedule `UNNotificationRequest` with `UNCalendarNotificationTrigger` at `remind_at`. Store in `NotificationSchedule`. |
| Task created with `due_at` but no `remind_at` | Auto-set `remind_at = due_at - 30 minutes`. Schedule notification. |
| Task created with neither | No notification scheduled. |
| `remind_at` updated | Cancel old `UNNotificationRequest` (by identifier). Schedule new one. Update `NotificationSchedule`. |
| `due_at` updated | If `remind_at` was auto-generated (= `due_at - 30min`), recalculate and reschedule. If manually set, leave as-is. |
| Task deleted | Cancel all pending notifications for this task. Set `NotificationSchedule.status = "canceled"`. |
| Task marked done | Cancel all pending notifications. Set status to `"canceled"`. |
| Task marked done (recurring) | Cancel current notification. Create next occurrence task. Schedule new notification. |

## 5.2 Notification Content

```swift
let content = UNMutableNotificationContent()
content.title = "Reminder"
content.body = task.title  // e.g. "Send payroll report"
content.sound = .default
content.categoryIdentifier = "TASK_REMINDER"
content.userInfo = ["taskId": task.id.uuidString]
content.interruptionLevel = task.priority == "urgent" ? .timeSensitive : .active
```

### Notification Actions

```swift
let doneAction = UNNotificationAction(identifier: "MARK_DONE", title: "Mark Done",
                                       options: .destructive)
let snoozeAction = UNNotificationAction(identifier: "SNOOZE_15", title: "Snooze 15 min",
                                         options: [])
let openAction = UNNotificationAction(identifier: "OPEN_TASK", title: "Open",
                                       options: .foreground)
let category = UNNotificationCategory(identifier: "TASK_REMINDER",
                                       actions: [doneAction, snoozeAction, openAction],
                                       intentIdentifiers: [])
UNUserNotificationCenter.current().setNotificationCategories([category])
```

## 5.3 Snooze Logic

| Source | Duration | Implementation |
|--------|----------|---------------|
| Notification action button | 15 min (fixed) | Cancel current, schedule `now + 15min` |
| Voice command "Snooze X minutes" | X minutes | Cancel current, schedule `now + X` |
| Voice command "Snooze until 3pm" | Until specific time | Cancel current, schedule at time |
| Default snooze (no duration) | 15 min | Cancel current, schedule `now + 15min` |

**Snooze cap:** Max 5 snoozes per task. After 5, notification says "This task has been snoozed 5 times. Consider completing or rescheduling it."

## 5.4 Overdue Escalation (Optional, P1)

```
IF task.status != "done"
AND task.due_at < now
AND overdue_escalation_enabled (user setting, default: true)
THEN:
  - Schedule daily notification at 9:00 AM: "Overdue: {task.title} (was due {relative_date})"
  - Continue until task is marked done or deleted
  - Max 7 days of escalation, then stop and mark notification as "expired"
```

## 5.5 Quiet Hours / Focus Mode

```swift
// Check Focus mode before scheduling time-sensitive notifications
func shouldDeliverNow() -> Bool {
    // iOS handles Focus mode suppression automatically via interruption levels.
    // We set .timeSensitive only for urgent tasks (breaks through Focus).
    // All other notifications use .active (respects Focus).
    // No custom quiet hours logic needed — iOS Focus handles it.
    // HOWEVER, for custom quiet hours (user pref):
    if userPreferences.quietHoursEnabled {
        let now = Calendar.current.dateComponents([.hour], from: Date())
        let hour = now.hour!
        if hour >= userPreferences.quietStart || hour < userPreferences.quietEnd {
            // Reschedule to quietEnd time
            return false
        }
    }
    return true
}
```

Default quiet hours: 22:00–07:00. User-configurable in Settings.

## 5.6 Timezone Travel Handling

```
- All dates stored as UTC in Core Data.
- Display uses TimeZone.current (auto-updates on travel).
- UNCalendarNotificationTrigger uses DateComponents which are calendar-relative.
- Strategy: Store remind_at as absolute UTC. When scheduling:
  1. Convert UTC remind_at → local DateComponents using TimeZone.current
  2. If user travels, existing scheduled notifications fire at the ORIGINAL absolute time
     (which is the correct behavior — a 3pm ET reminder should fire at 3pm ET regardless
     of where the phone is now).
  3. For recurring tasks: regenerate next occurrence using current timezone.
- Edge case: If user creates "tomorrow 9am" while in NYC, flies to LA overnight,
  the notification fires at 6am LA time (9am ET). This is correct for absolute reminders.
  If user wants local-time-relative, they should reschedule.
```

## 5.7 Edge Cases

| Edge Case | Handling |
|-----------|----------|
| Due date changed after reminder scheduled | Cancel old notification, schedule new one based on new due_at. |
| Recurring task completed | Spawn next occurrence with new due_at/remind_at. Schedule new notification. Mark current as done. |
| Duplicate reminders (same task, same time) | Deduplicate by notification identifier = `"task-{taskId}-remind"`. Scheduling overwrites previous. |
| remind_at in the past (e.g., voice: "remind me 5 minutes ago") | Set remind_at = now + 1 minute. Show warning: "That time has passed. I'll remind you in 1 minute." |
| 64 notification limit (iOS caps pending local notifications) | Track count. If approaching limit, prioritize by: urgent > high > due soonest. Warn user in Settings. |
| DST spring-forward (2am→3am, 2:30am doesn't exist) | `Calendar.current` handles this. If scheduled time doesn't exist, iOS fires at next valid time. |
| DST fall-back (2am occurs twice) | iOS uses first occurrence. Acceptable for MVP. |

---

# 6. SwiftUI Screen Map & Implementation Details

## 6.1 Screen Map

```
App Launch
  │
  ├── TabView (3 tabs)
  │    ├── Tab 1: TodayView
  │    │    ├── Overdue section (red accent)
  │    │    ├── Due Today section
  │    │    ├── Task rows (swipe: done, delete)
  │    │    └── FAB: Mic button (persistent overlay)
  │    │
  │    ├── Tab 2: InboxView
  │    │    ├── Unassigned tasks (no list, no due date)
  │    │    └── Quick-assign actions
  │    │
  │    └── Tab 3: ListsView
  │         ├── List of TaskLists (Work, Home, Personal, +)
  │         └── Tap → ListDetailView
  │              └── Tasks filtered by list
  │
  ├── TaskDetailView (push navigation)
  │    ├── Title (editable)
  │    ├── Status picker (Backlog/In Progress/Blocked/Done)
  │    ├── Progress slider (0-100%)
  │    ├── Priority picker
  │    ├── Due date picker
  │    ├── Reminder date picker
  │    ├── Recurrence picker
  │    ├── List picker
  │    ├── Tags editor
  │    ├── Notes text field
  │    └── History (TaskEvents)
  │
  ├── VoiceInputSheet (modal, presented from mic button)
  │    ├── Waveform animation
  │    ├── Real-time transcript text
  │    ├── "Listening..." / "Processing..." state
  │    └── Cancel button
  │
  ├── ConfirmationCard (inline or sheet)
  │    ├── Parsed command summary
  │    ├── Confirm button
  │    ├── Edit button → pre-filled TaskDetailView
  │    └── Cancel button
  │
  ├── ClarificationView (inline)
  │    ├── Question text
  │    ├── Quick-answer buttons (e.g., time picker)
  │    └── Voice re-input option
  │
  ├── DisambiguationList (inline)
  │    ├── Numbered list of matching tasks
  │    └── Tap to select
  │
  └── SettingsView
       ├── Quiet hours toggle + time pickers
       ├── Default reminder offset (e.g., 30 min before)
       ├── Overdue escalation toggle
       ├── Default list for new tasks
       ├── Manage lists (create/edit/delete/reorder)
       └── About / Privacy
```

## 6.2 Key SwiftUI Components

```swift
// App entry
@main
struct VoiceTodoApp: App {
    @StateObject var taskStore = TaskStore()
    @StateObject var voiceManager = VoiceManager()
    @StateObject var notificationManager = NotificationManager()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(taskStore)
                .environmentObject(voiceManager)
                .environmentObject(notificationManager)
                .onAppear { notificationManager.requestPermission() }
        }
    }
}

// Persistent mic button overlay
struct FloatingMicButton: View {
    @EnvironmentObject var voiceManager: VoiceManager
    @State private var showVoiceSheet = false

    var body: some View {
        Button(action: { showVoiceSheet = true }) {
            Image(systemName: "mic.fill")
                .font(.title2)
                .foregroundColor(.white)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color.accentColor))
                .shadow(radius: 4)
        }
        .sheet(isPresented: $showVoiceSheet) {
            VoiceInputSheet()
        }
        .accessibilityLabel("Record voice command")
        .accessibilityHint("Double-tap to start recording a voice command")
    }
}
```

## 6.3 Frameworks & Permissions

| Framework | Purpose |
|-----------|---------|
| `Speech` | `SFSpeechRecognizer` for speech-to-text |
| `AVFoundation` | `AVAudioSession` for microphone access |
| `NaturalLanguage` | `NLTagger` for tokenization (optional assist) |
| `Foundation` | `NSDataDetector` for date extraction |
| `CoreData` | Persistence + `NSPersistentCloudKitContainer` for iCloud sync |
| `CloudKit` | Automatic sync via Core Data integration |
| `UserNotifications` | `UNUserNotificationCenter` for local notifications |
| `SwiftUI` | All UI |
| `WidgetKit` | (Phase 2) Today widget |

### Permissions UX

```
1. First launch → Welcome screen explaining voice features
2. Tap "Get Started" → sequential permission requests:
   a. Microphone: "VoiceTodo needs your microphone to hear your voice commands"
      - On deny: show banner "Voice commands unavailable. You can still use the app manually."
   b. Speech Recognition: "VoiceTodo processes your speech on-device to understand commands"
      - On deny: same fallback banner
   c. Notifications: "VoiceTodo sends reminders so you never miss a task"
      - On deny: show banner "Reminders won't appear as notifications. Check the app for due tasks."
3. All permissions re-requestable from Settings screen with deep-link to iOS Settings
```

## 6.4 Background Behavior Limits

| Capability | iOS Reality | Our Approach |
|------------|-------------|--------------|
| Background audio | Allowed for playback, not recording | Voice input only works in foreground. Acceptable. |
| Background fetch | 30 seconds, not guaranteed | Use for CloudKit sync reconciliation. |
| Local notifications | Fire regardless of app state | Primary reminder mechanism. Works perfectly. |
| Background processing | `BGTaskScheduler` for maintenance | Use for: cleanup expired notifications, generate overdue reminders. |
| Silent push | CloudKit sends silent pushes on sync | Handled by `NSPersistentCloudKitContainer` automatically. |
| Always-on listening | NOT possible on iOS | Phase 2 wake word would require Siri Shortcuts integration, not background mic. |

## 6.5 Accessibility

```swift
// All task rows
TaskRow(task: task)
    .accessibilityLabel("\(task.title), \(task.priority) priority, \(task.status)")
    .accessibilityHint("Double-tap to open details. Swipe right to mark done.")
    .accessibilityValue(task.dueAt.map { "Due \($0.relativeDescription)" } ?? "No due date")

// Voice button
FloatingMicButton()
    .accessibilityLabel("Record voice command")
    .accessibilityAddTraits(.startsMediaSession)

// Large text: all views use Dynamic Type
Text(task.title)
    .font(.headline) // Automatically scales with Dynamic Type

// High contrast: use system colors + semantic colors
// Reduce motion: disable waveform animation when UIAccessibility.isReduceMotionEnabled
```

---

# 7. Testing Plan

## 7.1 Unit Tests

### Parser Tests (highest priority)
```swift
class CommandParserTests: XCTestCase {
    let parser = CommandParser()

    // Date parsing
    func testTomorrowAt7pm()
    func testNextFriday()
    func testIn2Hours()
    func testEndOfDay()
    func testTonight()
    func testThisWeekend()
    func testAbsoluteDate_January15()
    func testRelativeDate_in3Days()
    func testPastDate_setsNextOccurrence()

    // Recurrence
    func testDailyRecurrence()
    func testWeeklyRecurrence()
    func testWeekdayRecurrence()
    func testMonthlyRecurrence()
    func testCustomRecurrence_everyMonWedFri()

    // Intent detection
    func testCreateIntent_add()
    func testCreateIntent_remindMeTo()
    func testCreateIntent_newTask()
    func testCreateIntent_iNeedTo()
    func testUpdateIntent_move()
    func testUpdateIntent_change()
    func testUpdateIntent_set()
    func testStatusChange_markDone()
    func testStatusChange_imWorkingOn()
    func testStatusChange_blocked()
    func testQueryIntent_whatsToday()
    func testQueryIntent_showOverdue()
    func testDeleteIntent()
    func testUndoIntent()
    func testSnoozeIntent()

    // Ambiguity
    func testMissingTime_asksClarification()
    func testMultipleMatches_asksDisambiguation()
    func testLowConfidence_asksToRepeat()

    // Edge cases
    func testEmptyString()
    func testGibberish()
    func testVeryLongInput()
    func testSpecialCharactersInTitle()
    func testNumbersAsTitle()  // "Add 5k run" shouldn't parse 5 as a date
}
```

### Notification Tests
```swift
class NotificationManagerTests: XCTestCase {
    func testScheduleCreatesRequest()
    func testReschedulesCancelsOldAndCreatesNew()
    func testMarkDoneCancelsNotification()
    func testDeleteCancelsNotification()
    func testSnoozeReschedules15Min()
    func testSnoozeCustomDuration()
    func testSnoozeCapAt5()
    func testRecurringTaskCreatesNextOccurrence()
    func testOverdueEscalationSchedulesDaily()
    func testOverdueEscalationStopsAfter7Days()
    func testQuietHoursReschedulesToMorning()
    func testPastRemindAtSetsNowPlus1Min()
    func test64NotificationLimit()
}
```

### Data Model Tests
```swift
class TaskStoreTests: XCTestCase {
    func testCreateTask()
    func testUpdateTask()
    func testSoftDelete()
    func testUndo_revertsLastChange()
    func testUndoWindow_10seconds()
    func testTaskEventLogging()
    func testFetchTodayTasks()
    func testFetchOverdueTasks()
    func testFetchByList()
    func testFetchByPriority()
    func testRecurrenceNextDate()
}
```

## 7.2 Integration Tests

```swift
class VoiceFlowIntegrationTests: XCTestCase {
    // Full pipeline: transcript → parse → execute → verify state
    func testVoiceCreate_endToEnd()
    func testVoiceUpdate_endToEnd()
    func testVoiceComplete_endToEnd()
    func testVoiceSnooze_endToEnd()
    func testClarificationFlow_missingTime()
    func testDisambiguationFlow_multipleMatches()
}

class CloudKitSyncTests: XCTestCase {
    func testLocalCreateSyncsToCloud()
    func testRemoteChangeAppliesLocally()
    func testConflictResolution_lastWriterWins()
    func testOfflineCreateSyncsWhenOnline()
}
```

## 7.3 UI Tests

```swift
class VoiceTodoUITests: XCTestCase {
    func testMicButtonPresentsSheet()
    func testConfirmationCardShowsAndConfirms()
    func testConfirmationCardEdit()
    func testSwipeToComplete()
    func testSwipeToDelete()
    func testTabNavigation()
    func testTaskDetailEditing()
    func testListCreation()
    func testSettingsQuietHours()
    func testVoiceOverLabels()  // Accessibility audit
    func testDynamicTypeScaling()
}
```

## 7.4 Edge Case Matrix

| Scenario | Expected Behavior | Test |
|----------|-------------------|------|
| DST spring-forward: task at 2:30am | Fires at 3:00am (next valid time) | Unit + manual |
| DST fall-back: task at 1:30am | Fires on first occurrence | Unit + manual |
| Timezone change (travel) | Absolute time preserved | Unit |
| Offline task creation | Saves locally, syncs when online | Integration |
| Offline task update | Queued, applied on reconnect | Integration |
| Duplicate task names | Disambiguation shown on voice update | Unit + UI |
| 64+ pending notifications | Prioritized by urgency then due date, warning shown | Unit |
| Speech recognition failure (noise) | "I didn't catch that, please try again" | UI |
| Permission denied (mic) | Manual input fallback, banner shown | UI |
| Permission denied (notifications) | App works, no reminders delivered | UI |
| Very long task title (200+ chars) | Truncated at 200 chars with warning | Unit |
| Rapid successive voice commands | Queued, processed sequentially | Integration |

---

# 8. MVP Milestone Plan

## Week 1: Foundation — Core Data + UI + Manual CRUD

**Deliverables:**
- Xcode project setup with SwiftUI App lifecycle
- Core Data model: TaskItem, TaskList, TaskEvent, NotificationSchedule
- `NSPersistentCloudKitContainer` setup (CloudKit entitlement added but sync tested in Week 4)
- `TaskStore` class with CRUD operations
- Default lists seeded: Inbox, Work, Home, Personal
- `MainTabView` with three tabs
- `TodayView`: sections for overdue + due today, task rows with swipe actions
- `InboxView`: unassigned tasks list
- `ListsView`: list of TaskLists → `ListDetailView`
- `TaskDetailView`: all fields editable via standard SwiftUI controls
- Manual task creation via "+" button → form sheet
- Swipe-to-complete, swipe-to-delete on task rows
- Unit tests: TaskStore CRUD, fetch queries

**Exit criteria:** User can manually create, view, edit, complete, and delete tasks across lists.

## Week 2: Voice — Speech + Parsing + Create Intent

**Deliverables:**
- `VoiceManager`: AVAudioSession setup, SFSpeechRecognizer integration
- Permission request flow (mic + speech recognition)
- `VoiceInputSheet`: mic button, waveform indicator, real-time transcript
- `CommandParser`: full deterministic pipeline
  - Intent detection (all 7 intents)
  - Date extraction (NSDataDetector + custom relative patterns)
  - Priority, list, status, recurrence extraction
  - Title extraction (remainder after entity removal)
  - Confidence scoring
- `ConfirmationCard`: displays parsed result, Confirm/Edit/Cancel
- `ClarificationView`: asks follow-up questions
- `DisambiguationList`: shows matching tasks for selection
- `create_task` intent fully wired: voice → parse → confirm → persist
- Unit tests: 25+ utterance parsing tests, date edge cases
- UI test: voice flow end-to-end

**Exit criteria:** User can speak to create tasks with due dates, priorities, and lists, with confirmation and correction flows.

## Week 3: Commands + Notifications + Snooze

**Deliverables:**
- `CommandExecutor`: routes all parsed commands to appropriate handlers
- Remaining intents wired:
  - `update_task`: modify any field by voice
  - `change_status`: mark done/in-progress/blocked by voice
  - `query_tasks`: filter and display results by voice
  - `delete_task`: soft delete by voice
  - `undo`: revert last action (TaskEvent-based)
  - `snooze`: reschedule notification by voice
- `NotificationManager`:
  - Schedule/reschedule/cancel local notifications
  - Notification actions: Mark Done, Snooze 15min, Open
  - `UNUserNotificationCenterDelegate` handling
  - Snooze logic with cap
  - Overdue escalation (daily 9am nag)
- Quiet hours setting in `SettingsView`
- Undo toast (10-second window)
- Unit tests: notification scheduling, snooze, overdue
- Integration tests: voice update + notification changes

**Exit criteria:** All voice commands functional. Notifications fire correctly with actions. Undo works.

## Week 4: Recurrence + Sync + Polish + Ship

**Deliverables:**
- Recurrence engine:
  - On task completion: generate next occurrence based on rule
  - Schedule notification for next occurrence
  - Handle edge cases (monthly on 31st → next valid date)
- CloudKit sync:
  - Test multi-device scenario
  - Conflict resolution: last-writer-wins (Core Data default)
  - Offline queue verification
- Polish:
  - Empty states for all lists
  - Haptic feedback on mic tap, confirm, complete
  - App icon + launch screen
  - Onboarding (3 screens: welcome, permissions, quick tutorial)
  - Settings: default reminder offset, overdue toggle, manage lists
- Accessibility audit:
  - VoiceOver pass on all screens
  - Dynamic Type verification
  - Reduce Motion support
- Full test suite run (unit + integration + UI)
- App Store preparation:
  - Privacy nutrition labels (mic, speech recognition, iCloud)
  - Screenshots + App Store description
  - TestFlight beta build
  - App Review guidelines checklist

**Exit criteria:** App is feature-complete for MVP, tested, accessible, and ready for TestFlight / App Store submission.

---

# 9. Risks & Mitigations

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| **Speech recognition errors** (accents, noise, domain terms) | High | Medium | Confirmation card with Edit option. Never auto-execute without user confirmation. Allow manual text input as fallback. |
| **Date parsing ambiguity** ("next Friday" vs "this Friday") | High | Medium | Use Apple's NSDataDetector as primary (battle-tested). When ambiguous, ask clarification. Default to next occurrence. |
| **iOS 64-notification limit** | Medium | High | Priority queue: urgent first, then by due date. Show warning in Settings when approaching limit. Batch overdue escalations. |
| **Privacy concerns (voice data)** | Medium | High | All speech processing on-device (Apple Speech framework). No audio or transcript sent to servers. Privacy policy clearly states this. |
| **CloudKit sync conflicts** | Medium | Medium | Last-writer-wins (Core Data default). Show "Updated on another device" toast. TaskEvent log enables manual recovery. |
| **iOS background restrictions** | Low | Medium | Local notifications are unaffected. Background fetch for sync reconciliation. No background audio needed. |
| **Parser doesn't understand command** | Medium | Low | Graceful fallback: "I didn't understand. Try saying 'Add [task name] due [date]'" with example. Manual creation always available. |
| **App Store rejection** | Low | Medium | Follow all guidelines. No private APIs. Proper permission usage strings. No background audio abuse. |
| **Scope creep** | High | High | Strict MVP scope. Phase 2 features (wake word, LLM, widgets, Apple Watch) tracked but not built. |
| **DST / timezone edge cases** | Low | Low | Store all times as UTC. Use Calendar API for conversions. Test with DST dates in unit tests. |

---

# 10. Deliverables Summary

| # | Deliverable | Section |
|---|-------------|---------|
| 1 | PRD (requirements + user stories + acceptance criteria) | Section 1 |
| 2 | Technical design (architecture + data flow) | Section 2 |
| 3 | Data model (Core Data entities + SQL) | Section 3 |
| 4 | Parsing/NLU spec + 25 example utterances + JSON | Section 4 |
| 5 | Notification rulebook | Section 5 |
| 6 | SwiftUI screen map + key components | Section 6 |
| 7 | Step-by-step build plan (4-week milestones) | Section 8 |
| 8 | Test plan (unit + integration + UI + edge cases) | Section 7 |
| 9 | Risks and mitigations | Section 9 |

---

# Appendix A: ParsedCommand Swift Type

```swift
struct ParsedCommand: Codable {
    let intent: CommandIntent
    var title: String?
    var targetTitle: String?     // for update/status/delete — matches existing task
    var dueAt: Date?
    var remindAt: Date?
    var priority: TaskPriority?
    var list: String?
    var newStatus: TaskStatus?
    var recurrence: String?
    var notes: String?
    var progressPercent: Int?
    var snoozeDurationMinutes: Int?
    var queryFilter: QueryFilter?
    var confidence: Double       // 0.0–1.0
    var needsClarification: Bool
    var clarifyingQuestion: String?
}

enum CommandIntent: String, Codable {
    case createTask = "create_task"
    case updateTask = "update_task"
    case changeStatus = "change_status"
    case queryTasks = "query_tasks"
    case deleteTask = "delete_task"
    case undo = "undo"
    case snooze = "snooze"
}

enum TaskPriority: String, Codable, CaseIterable {
    case low, medium, high, urgent
}

enum TaskStatus: String, Codable, CaseIterable {
    case backlog, inProgress = "in_progress", blocked, done
}

enum QueryFilter: String, Codable {
    case today, overdue, thisWeek = "this_week", all
}
```

# Appendix B: Project File Structure

```
VoiceTodo/
├── VoiceTodoApp.swift
├── Models/
│   ├── VoiceTodo.xcdatamodeld       # Core Data model
│   ├── TaskItem+Extensions.swift
│   ├── TaskList+Extensions.swift
│   ├── TaskEvent+Extensions.swift
│   └── NotificationSchedule+Extensions.swift
├── Stores/
│   ├── TaskStore.swift               # Core Data CRUD + queries
│   ├── PersistenceController.swift   # NSPersistentCloudKitContainer setup
│   └── UserPreferences.swift         # @AppStorage settings
├── Voice/
│   ├── VoiceManager.swift            # AVAudioSession + SFSpeechRecognizer
│   ├── CommandParser.swift           # NLU pipeline
│   ├── DateParser.swift              # NSDataDetector + custom rules
│   ├── EntityExtractor.swift         # Priority, list, status, recurrence
│   └── CommandExecutor.swift         # Routes commands to stores
├── Notifications/
│   ├── NotificationManager.swift     # UNUserNotificationCenter wrapper
│   ├── NotificationDelegate.swift    # Action handling
│   └── OverdueEscalation.swift       # Daily nag logic
├── Views/
│   ├── MainTabView.swift
│   ├── Today/
│   │   └── TodayView.swift
│   ├── Inbox/
│   │   └── InboxView.swift
│   ├── Lists/
│   │   ├── ListsView.swift
│   │   └── ListDetailView.swift
│   ├── Detail/
│   │   └── TaskDetailView.swift
│   ├── Voice/
│   │   ├── VoiceInputSheet.swift
│   │   ├── ConfirmationCard.swift
│   │   ├── ClarificationView.swift
│   │   └── DisambiguationList.swift
│   ├── Settings/
│   │   └── SettingsView.swift
│   ├── Onboarding/
│   │   └── OnboardingView.swift
│   └── Components/
│       ├── TaskRow.swift
│       ├── FloatingMicButton.swift
│       ├── UndoToast.swift
│       └── EmptyStateView.swift
├── Utilities/
│   ├── DateFormatting.swift
│   └── HapticFeedback.swift
└── Tests/
    ├── CommandParserTests.swift
    ├── DateParserTests.swift
    ├── TaskStoreTests.swift
    ├── NotificationManagerTests.swift
    ├── VoiceFlowIntegrationTests.swift
    └── VoiceTodoUITests/
        └── VoiceTodoUITests.swift
```
