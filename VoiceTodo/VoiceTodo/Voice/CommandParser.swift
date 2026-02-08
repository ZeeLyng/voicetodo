import Foundation
import NaturalLanguage

class CommandParser {

    private let dateParser = DateParser()
    private var existingListNames: [String] = []

    func setListNames(_ names: [String]) {
        existingListNames = names
    }

    // MARK: - Main parse entry point

    func parse(_ transcript: String) -> ParsedCommand {
        let normalized = normalize(transcript)

        guard !normalized.isEmpty else {
            return ParsedCommand(intent: .createTask, confidence: 0,
                                 needsClarification: true,
                                 clarifyingQuestion: "I didn't catch that. Please try again.")
        }

        let intent = detectIntent(normalized)
        var command = ParsedCommand(intent: intent, confidence: 0.5, needsClarification: false)

        switch intent {
        case .undo:
            command.confidence = 0.98
            return command

        case .snooze:
            parseSnooze(normalized, into: &command)
            return command

        case .queryTasks:
            parseQuery(normalized, into: &command)
            return command

        case .deleteTask:
            command.targetTitle = extractTargetTitle(normalized, intent: intent)
            command.confidence = command.targetTitle != nil ? 0.88 : 0.4
            return command

        case .changeStatus:
            parseStatusChange(normalized, into: &command)
            return command

        case .updateTask:
            parseUpdate(normalized, into: &command)
            return command

        case .createTask:
            parseCreate(normalized, into: &command)
            return command
        }
    }

    // MARK: - Normalize

    private func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "don't", with: "do not")
            .replacingOccurrences(of: "can't", with: "cannot")
            .replacingOccurrences(of: "i'm", with: "i am")
    }

    // MARK: - Intent Detection

    private func detectIntent(_ text: String) -> CommandIntent {
        // Undo
        if text.contains("undo") || text.contains("take that back") || text.contains("never mind") {
            return .undo
        }

        // Snooze
        if text.contains("snooze") || text.contains("remind me later") {
            return .snooze
        }

        // Delete
        if text.hasPrefix("delete") || text.hasPrefix("remove") || text.contains("get rid of") {
            return .deleteTask
        }

        // Query
        let queryPatterns = ["what", "show", "list", "how many", "which", "what's on", "what is on", "do i have"]
        if queryPatterns.contains(where: { text.hasPrefix($0) || text.contains($0) }) &&
           !text.contains("add") && !text.contains("create") {
            return .queryTasks
        }

        // Status change
        let statusPatterns = ["mark", "complete", "finish", "i am working on", "i'm working on",
                              "started", "is blocked", "is stuck", "is done", "is finished", "is completed"]
        if statusPatterns.contains(where: { text.contains($0) }) {
            return .changeStatus
        }

        // Update
        let updatePatterns = ["move", "change", "set", "update", "reschedule", "postpone", "push back"]
        if updatePatterns.contains(where: { text.hasPrefix($0) }) &&
           !text.contains("add") && !text.contains("create") && !text.contains("new task") {
            return .updateTask
        }

        // Default: create
        return .createTask
    }

    // MARK: - Create Task Parsing

    private func parseCreate(_ text: String, into command: inout ParsedCommand) {
        var remaining = text

        // Remove trigger phrases
        let triggers = ["add task", "add a task", "create task", "create a task", "new task",
                        "remind me to", "i need to", "do not forget to", "add"]
        for trigger in triggers.sorted(by: { $0.count > $1.count }) {
            if remaining.hasPrefix(trigger) {
                remaining = String(remaining.dropFirst(trigger.count)).trimmingCharacters(in: .whitespaces)
                break
            }
        }

        // Extract entities from remaining text
        let priority = extractPriority(&remaining)
        let list = extractList(&remaining)
        let recurrence = extractRecurrence(&remaining)
        let dates = dateParser.extractDates(from: remaining)
        let notes = extractNotes(&remaining)

        // Remove date text from remaining to isolate title
        var titleText = remaining
        for dateMatch in dates.matchedTexts {
            titleText = titleText.replacingOccurrences(of: dateMatch, with: "")
        }
        // Clean up residual prepositions/conjunctions
        titleText = cleanTitle(titleText)

        command.title = titleText.isEmpty ? nil : titleText.capitalized(with: .current)
        command.dueAt = dates.dueDate
        command.remindAt = dates.remindDate ?? dates.dueDate?.addingTimeInterval(-1800) // default: 30min before
        command.priority = priority ?? "medium"
        command.list = list
        command.recurrence = recurrence
        command.notes = notes
        command.newStatus = "backlog"

        // Confidence scoring
        var conf = 0.5
        if command.title != nil && !command.title!.isEmpty { conf += 0.3 }
        if command.dueAt != nil { conf += 0.1 }
        if command.list != nil { conf += 0.05 }
        if priority != nil { conf += 0.05 }
        command.confidence = min(conf, 0.98)

        // Clarification: "Remind me Friday" with no time
        if dates.hasDateButNoTime && command.dueAt != nil {
            command.needsClarification = true
            command.clarifyingQuestion = "What time should I set the reminder for?"
            command.confidence = max(command.confidence - 0.2, 0.5)
        }

        if command.title == nil || command.title?.isEmpty == true {
            command.needsClarification = true
            command.clarifyingQuestion = "What should I call this task?"
            command.confidence = 0.3
        }
    }

    // MARK: - Status Change Parsing

    private func parseStatusChange(_ text: String, into command: inout ParsedCommand) {
        // Detect target status
        if text.contains("done") || text.contains("complete") || text.contains("finish") {
            command.newStatus = "done"
        } else if text.contains("in progress") || text.contains("working on") || text.contains("started") {
            command.newStatus = "in_progress"
        } else if text.contains("blocked") || text.contains("stuck") || text.contains("waiting") {
            command.newStatus = "blocked"
        } else if text.contains("backlog") || text.contains("not started") {
            command.newStatus = "backlog"
        }

        command.targetTitle = extractTargetTitle(text, intent: .changeStatus)
        command.confidence = (command.targetTitle != nil && command.newStatus != nil) ? 0.88 : 0.5
    }

    // MARK: - Update Parsing

    private func parseUpdate(_ text: String, into command: inout ParsedCommand) {
        var remaining = text

        let priority = extractPriority(&remaining)
        let list = extractList(&remaining)
        let dates = dateParser.extractDates(from: remaining)

        command.targetTitle = extractTargetTitle(text, intent: .updateTask)
        if let p = priority { command.priority = p }
        if let l = list { command.list = l }
        if let d = dates.dueDate {
            command.dueAt = d
            command.remindAt = d.addingTimeInterval(-1800)
        }

        // Percent complete: "75 percent" or "75%"
        if let match = remaining.range(of: #"(\d+)\s*(%|percent)"#, options: .regularExpression) {
            let numStr = remaining[match].filter { $0.isNumber }
            command.progressPercent = Int(numStr)
        }

        command.confidence = command.targetTitle != nil ? 0.85 : 0.5
    }

    // MARK: - Query Parsing

    private func parseQuery(_ text: String, into command: inout ParsedCommand) {
        if text.contains("today") || text.contains("today's") {
            command.queryFilter = "today"
        } else if text.contains("overdue") || text.contains("late") || text.contains("past due") {
            command.queryFilter = "overdue"
        } else if text.contains("this week") || text.contains("week") {
            command.queryFilter = "this_week"
        } else {
            command.queryFilter = "all"
        }

        // Check for list filter
        var mutable = text
        if let list = extractList(&mutable) {
            command.list = list
        }

        // Check for priority filter
        if let pri = extractPriority(&mutable) {
            command.priority = pri
        }

        command.confidence = 0.92
    }

    // MARK: - Snooze Parsing

    private func parseSnooze(_ text: String, into command: inout ParsedCommand) {
        command.targetTitle = extractTargetTitle(text, intent: .snooze)

        // Duration: "30 minutes", "1 hour", "2 hours"
        if let match = text.range(of: #"(\d+)\s*(minutes?|mins?|hours?|hrs?)"#, options: .regularExpression) {
            let snippet = String(text[match])
            let numStr = snippet.filter { $0.isNumber }
            let num = Int(numStr) ?? 15
            if snippet.contains("hour") || snippet.contains("hr") {
                command.snoozeDurationMinutes = num * 60
            } else {
                command.snoozeDurationMinutes = num
            }
        } else {
            command.snoozeDurationMinutes = 15 // default
        }

        command.confidence = command.targetTitle != nil ? 0.90 : 0.7
    }

    // MARK: - Entity Extractors

    private func extractPriority(_ text: inout String) -> String? {
        let patterns: [(String, String)] = [
            ("urgent", "urgent"), ("asap", "urgent"), ("critical", "urgent"),
            ("high priority", "high"), ("high pri", "high"), ("important", "high"), ("high", "high"),
            ("medium priority", "medium"), ("normal", "medium"),
            ("low priority", "low"), ("low pri", "low"), ("minor", "low"), ("low", "low"),
        ]
        for (pattern, value) in patterns {
            if text.contains(pattern) {
                text = text.replacingOccurrences(of: pattern, with: "")
                return value
            }
        }
        return nil
    }

    private func extractList(_ text: inout String) -> String? {
        // Check "for work", "in personal list", "work list", "to my home list"
        let listPatterns = [
            #"(?:for|in|to)\s+(?:my\s+)?(\w+)\s+list"#,
            #"(?:for|in|to)\s+(?:my\s+)?(\w+)\s+project"#,
            #"(?:for|in)\s+(\w+)$"#,
            #"(\w+)\s+list"#,
        ]

        for pattern in listPatterns {
            if let match = text.range(of: pattern, options: .regularExpression) {
                let snippet = String(text[match])
                // Extract the list name from the match
                if let nameMatch = snippet.range(of: #"(work|home|personal|school|shopping|health|fitness)"#,
                                                  options: [.regularExpression, .caseInsensitive]) {
                    let name = String(snippet[nameMatch]).capitalized
                    text = text.replacingOccurrences(of: snippet, with: "")
                    return name
                }
                // Fuzzy match against existing lists
                for listName in existingListNames {
                    if snippet.lowercased().contains(listName.lowercased()) {
                        text = text.replacingOccurrences(of: snippet, with: "")
                        return listName
                    }
                }
            }
        }
        return nil
    }

    private func extractRecurrence(_ text: inout String) -> String? {
        let patterns: [(String, String)] = [
            ("every weekday", "weekly:mon,tue,wed,thu,fri"),
            ("every day", "daily"), ("daily", "daily"),
            ("every week", "weekly"), ("weekly", "weekly"),
            ("every month", "monthly"), ("monthly", "monthly"),
            ("every morning", "daily"),
            ("every evening", "daily"),
        ]

        // Check specific day patterns: "every monday", "every mon"
        let dayPattern = #"every\s+(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|wed|thu|fri|sat|sun)"#
        if let match = text.range(of: dayPattern, options: [.regularExpression, .caseInsensitive]) {
            let snippet = String(text[match]).lowercased()
            let dayAbbrevs = ["mon": "mon", "tue": "tue", "wed": "wed", "thu": "thu",
                              "fri": "fri", "sat": "sat", "sun": "sun",
                              "monday": "mon", "tuesday": "tue", "wednesday": "wed",
                              "thursday": "thu", "friday": "fri", "saturday": "sat", "sunday": "sun"]
            for (full, abbr) in dayAbbrevs {
                if snippet.contains(full) {
                    text = text.replacingOccurrences(of: String(text[match]), with: "")
                    return "weekly:\(abbr)"
                }
            }
        }

        for (pattern, value) in patterns {
            if text.contains(pattern) {
                text = text.replacingOccurrences(of: pattern, with: "")
                return value
            }
        }
        return nil
    }

    private func extractNotes(_ text: inout String) -> String? {
        // "notes: check auth module" or "note check auth module"
        let patterns = [#"notes?\s*:?\s+(.+?)(?:\s+(?:for|in|to)\s+|$)"#]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range(at: 1), in: text) {
                let note = String(text[range])
                text = text.replacingOccurrences(of: String(text[Range(match.range, in: text)!]), with: "")
                return note.trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }

    private func extractTargetTitle(_ text: String, intent: CommandIntent) -> String? {
        var cleaned = text

        // Remove intent keywords
        let removeWords: [String]
        switch intent {
        case .changeStatus:
            removeWords = ["mark", "set", "the", "as", "to", "done", "complete", "completed",
                           "finished", "in progress", "blocked", "stuck", "backlog",
                           "i am working on", "working on", "started"]
        case .deleteTask:
            removeWords = ["delete", "remove", "the", "task", "get rid of"]
        case .updateTask:
            removeWords = ["move", "change", "set", "update", "reschedule", "postpone",
                           "push back", "the", "to", "task"]
        case .snooze:
            removeWords = ["snooze", "the", "task", "remind me later about"]
        default:
            removeWords = []
        }

        for word in removeWords.sorted(by: { $0.count > $1.count }) {
            cleaned = cleaned.replacingOccurrences(of: word, with: " ")
        }

        // Remove date/time text
        let dates = dateParser.extractDates(from: cleaned)
        for dateMatch in dates.matchedTexts {
            cleaned = cleaned.replacingOccurrences(of: dateMatch, with: "")
        }

        // Remove duration text for snooze
        cleaned = cleaned.replacingOccurrences(of: #"\d+\s*(minutes?|mins?|hours?|hrs?)"#,
                                                with: "", options: .regularExpression)

        cleaned = cleanTitle(cleaned)
        return cleaned.isEmpty ? nil : cleaned.capitalized(with: .current)
    }

    private func cleanTitle(_ text: String) -> String {
        var result = text
        // Remove dangling prepositions and articles
        let danglers = ["for", "in", "to", "at", "on", "by", "the", "a", "an", "my"]
        let words = result.split(separator: " ").map(String.init)
        let filtered = words.filter { !danglers.contains($0.lowercased()) || words.count <= 2 }
        result = filtered.joined(separator: " ")
        // Collapse whitespace
        result = result.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
