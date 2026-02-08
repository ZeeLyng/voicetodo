import Foundation

struct DateParseResult {
    var dueDate: Date?
    var remindDate: Date?
    var hasDateButNoTime: Bool = false
    var matchedTexts: [String] = []
}

class DateParser {

    private let calendar = Calendar.current
    private let detector: NSDataDetector? = {
        try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
    }()

    func extractDates(from text: String) -> DateParseResult {
        var result = DateParseResult()
        let lowered = text.lowercased()

        // Layer 1: Custom relative patterns (checked first, more reliable for voice)
        if let custom = parseCustomPatterns(lowered) {
            result.dueDate = custom.date
            result.hasDateButNoTime = custom.noTime
            result.matchedTexts = [custom.matchedText]
            return result
        }

        // Layer 2: NSDataDetector for absolute dates
        if let detected = parseWithDetector(text) {
            result.dueDate = detected.date
            result.matchedTexts = [detected.matchedText]

            // Check if time was explicit
            let timePatterns = [#"\d{1,2}:\d{2}"#, #"\d{1,2}\s*(am|pm|a\.m\.|p\.m\.)"#,
                                "noon", "midnight", "morning", "evening", "night"]
            let hasExplicitTime = timePatterns.contains { lowered.range(of: $0, options: .regularExpression) != nil }
            result.hasDateButNoTime = !hasExplicitTime

            if !hasExplicitTime {
                // Default to 9:00 AM
                result.dueDate = setDefaultTime(result.dueDate!, hour: 9, minute: 0)
            }
            return result
        }

        return result
    }

    // MARK: - Custom Patterns

    private struct CustomMatch {
        let date: Date
        let noTime: Bool
        let matchedText: String
    }

    private func parseCustomPatterns(_ text: String) -> CustomMatch? {
        let now = Date()

        // "in X minutes/hours/days"
        if let match = text.range(of: #"in\s+(\d+)\s*(minutes?|mins?|hours?|hrs?|days?|weeks?)"#,
                                   options: .regularExpression) {
            let snippet = String(text[match])
            let numStr = snippet.filter { $0.isNumber }
            guard let num = Int(numStr) else { return nil }

            var date: Date
            if snippet.contains("minute") || snippet.contains("min") {
                date = now.addingTimeInterval(Double(num) * 60)
            } else if snippet.contains("hour") || snippet.contains("hr") {
                date = now.addingTimeInterval(Double(num) * 3600)
            } else if snippet.contains("day") {
                date = calendar.date(byAdding: .day, value: num, to: now)!
                date = setDefaultTime(date, hour: 9, minute: 0)
                return CustomMatch(date: date, noTime: true, matchedText: snippet)
            } else { // weeks
                date = calendar.date(byAdding: .weekOfYear, value: num, to: now)!
                date = setDefaultTime(date, hour: 9, minute: 0)
                return CustomMatch(date: date, noTime: true, matchedText: snippet)
            }
            return CustomMatch(date: date, noTime: false, matchedText: snippet)
        }

        // "tomorrow at Xpm/am" or just "tomorrow"
        if text.contains("tomorrow") {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
            if let timeDate = extractTime(from: text) {
                let comps = calendar.dateComponents([.hour, .minute], from: timeDate)
                let date = calendar.date(bySettingHour: comps.hour ?? 9, minute: comps.minute ?? 0,
                                         second: 0, of: tomorrow)!
                return CustomMatch(date: date, noTime: false, matchedText: extractTimeMatchText(text, base: "tomorrow"))
            }
            let date = setDefaultTime(tomorrow, hour: 9, minute: 0)
            return CustomMatch(date: date, noTime: true, matchedText: "tomorrow")
        }

        // "tonight"
        if text.contains("tonight") {
            let date = setDefaultTime(now, hour: 20, minute: 0)
            return CustomMatch(date: date, noTime: false, matchedText: "tonight")
        }

        // "end of day"
        if text.contains("end of day") || text.contains("eod") {
            let date = setDefaultTime(now, hour: 17, minute: 0)
            return CustomMatch(date: date, noTime: false, matchedText: text.contains("eod") ? "eod" : "end of day")
        }

        // "this weekend"
        if text.contains("this weekend") {
            let weekday = calendar.component(.weekday, from: now)
            let daysUntilSaturday = (7 - weekday) % 7
            let saturday = calendar.date(byAdding: .day, value: max(daysUntilSaturday, 1), to: now)!
            let date = setDefaultTime(saturday, hour: 9, minute: 0)
            return CustomMatch(date: date, noTime: true, matchedText: "this weekend")
        }

        // "this morning" / "this afternoon" / "this evening"
        if text.contains("this morning") {
            return CustomMatch(date: setDefaultTime(now, hour: 9, minute: 0), noTime: false, matchedText: "this morning")
        }
        if text.contains("this afternoon") {
            return CustomMatch(date: setDefaultTime(now, hour: 14, minute: 0), noTime: false, matchedText: "this afternoon")
        }
        if text.contains("this evening") {
            return CustomMatch(date: setDefaultTime(now, hour: 18, minute: 0), noTime: false, matchedText: "this evening")
        }

        // Day names: "monday", "tuesday" etc — with optional "next"
        let days = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        for (index, dayName) in days.enumerated() {
            let isNext = text.contains("next \(dayName)")
            if text.contains(dayName) {
                let targetWeekday = index + 1 // Calendar weekday: 1=Sunday
                var daysToAdd = targetWeekday - calendar.component(.weekday, from: now)
                if daysToAdd <= 0 { daysToAdd += 7 }
                if isNext && daysToAdd <= 7 { daysToAdd += 7 }

                var date = calendar.date(byAdding: .day, value: daysToAdd, to: now)!
                let matchedText = isNext ? "next \(dayName)" : dayName

                if let timeDate = extractTime(from: text) {
                    let comps = calendar.dateComponents([.hour, .minute], from: timeDate)
                    date = calendar.date(bySettingHour: comps.hour ?? 9, minute: comps.minute ?? 0,
                                         second: 0, of: date)!
                    return CustomMatch(date: date, noTime: false,
                                       matchedText: extractTimeMatchText(text, base: matchedText))
                }

                date = setDefaultTime(date, hour: 9, minute: 0)
                return CustomMatch(date: date, noTime: true, matchedText: matchedText)
            }
        }

        return nil
    }

    // MARK: - NSDataDetector

    private struct DetectorMatch {
        let date: Date
        let matchedText: String
    }

    private func parseWithDetector(_ text: String) -> DetectorMatch? {
        guard let detector = detector else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, options: [], range: range)

        guard let match = matches.first, let date = match.date else { return nil }
        let matchedText = String(text[Range(match.range, in: text)!])
        return DetectorMatch(date: date, matchedText: matchedText)
    }

    // MARK: - Time Extraction

    private func extractTime(from text: String) -> Date? {
        // "at 7pm", "at 2:30 pm", "at 14:00"
        let patterns = [
            #"at\s+(\d{1,2}):(\d{2})\s*(am|pm|a\.m\.|p\.m\.)?"#,
            #"at\s+(\d{1,2})\s*(am|pm|a\.m\.|p\.m\.)"#,
            #"(\d{1,2}):(\d{2})\s*(am|pm)"#,
            #"(\d{1,2})\s*(am|pm)"#,
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else {
                continue
            }

            var hour = 0
            var minute = 0
            var isPM = false

            if let hourRange = Range(match.range(at: 1), in: text) {
                hour = Int(text[hourRange]) ?? 0
            }

            // Check if there's a minute group
            if match.numberOfRanges > 2, let minRange = Range(match.range(at: 2), in: text) {
                let minStr = String(text[minRange])
                if let minVal = Int(minStr) {
                    minute = minVal
                } else if minStr.lowercased().contains("pm") || minStr.lowercased().contains("p.m.") {
                    isPM = true
                }
            }

            // Check AM/PM in last group
            for i in 2..<match.numberOfRanges {
                if let range = Range(match.range(at: i), in: text) {
                    let ampm = text[range].lowercased()
                    if ampm.contains("pm") || ampm.contains("p.m.") { isPM = true }
                }
            }

            if isPM && hour < 12 { hour += 12 }
            if !isPM && hour == 12 { hour = 0 }

            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date())
        }

        // Named times
        if text.contains("noon") {
            return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date())
        }
        if text.contains("midnight") {
            return calendar.date(bySettingHour: 0, minute: 0, second: 0, of: Date())
        }

        return nil
    }

    // MARK: - Helpers

    private func setDefaultTime(_ date: Date, hour: Int, minute: Int) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
    }

    private func extractTimeMatchText(_ text: String, base: String) -> String {
        // Try to capture "tomorrow at 7pm" as the full match
        if let range = text.range(of: #"\b\#(base)\b.*?(\d{1,2}(:\d{2})?\s*(am|pm))"#,
                                   options: .regularExpression) {
            return String(text[range])
        }
        return base
    }
}
