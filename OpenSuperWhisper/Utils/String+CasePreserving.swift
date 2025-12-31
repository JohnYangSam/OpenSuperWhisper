import Foundation

extension String {
    /// Replaces occurrences of target with replacement, preserving the case pattern of each match.
    /// - "hello" replacing "hello" with "world" → "world"
    /// - "HELLO" replacing "hello" with "world" → "WORLD"
    /// - "Hello" replacing "hello" with "world" → "World"
    func replacingOccurrencesCasePreserving(of target: String, with replacement: String) -> String {
        guard !target.isEmpty else { return self }

        var result = self
        var searchRange = result.startIndex..<result.endIndex

        while let range = result.range(of: target, options: .caseInsensitive, range: searchRange) {
            let matchedString = String(result[range])
            let adjustedReplacement = replacement.matchingCase(of: matchedString)
            result.replaceSubrange(range, with: adjustedReplacement)

            // Update search range to continue after the replacement
            let newStart = result.index(range.lowerBound, offsetBy: adjustedReplacement.count, limitedBy: result.endIndex) ?? result.endIndex
            searchRange = newStart..<result.endIndex
        }

        return result
    }

    /// Returns this string with its case adjusted to match the pattern of another string.
    private func matchingCase(of pattern: String) -> String {
        guard !pattern.isEmpty, !self.isEmpty else { return self }

        // Check if pattern is all uppercase
        if pattern == pattern.uppercased() && pattern != pattern.lowercased() {
            return self.uppercased()
        }

        // Check if pattern is all lowercase
        if pattern == pattern.lowercased() && pattern != pattern.uppercased() {
            return self.lowercased()
        }

        // Check if pattern is Title Case (first letter uppercase, rest lowercase)
        if let first = pattern.first,
           first.isUppercase,
           pattern.dropFirst() == pattern.dropFirst().lowercased() {
            return self.prefix(1).uppercased() + self.dropFirst().lowercased()
        }

        // Default: return as-is
        return self
    }
}
