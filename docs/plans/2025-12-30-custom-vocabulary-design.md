# Custom Vocabulary Feature Design

## Overview

Add custom vocabulary support to OpenSuperWhisper, matching SuperWhisper's functionality:
1. **Recognition hints** - Words/phrases to help Whisper recognize (names, acronyms, slang)
2. **Replacements** - Transform specific words/phrases after transcription (e.g., "Anza" → "Onza")

## Data Model

### VocabularyEntry Structure

```swift
struct VocabularyEntry: Codable, Identifiable {
    let id: UUID
    var inputWord: String      // The word/phrase to recognize or replace
    var replacement: String?   // Optional: what to replace it with (nil = recognition hint only)
    var isEnabled: Bool        // Toggle individual entries on/off

    var isReplacementEntry: Bool {
        replacement != nil && !replacement!.isEmpty
    }
}
```

### Storage

- **Location:** UserDefaults via `AppPreferences.swift`
- **Key:** `vocabularyEntriesData` (encoded as JSON Data)
- **Rationale:** Matches existing settings pattern, suitable for 10-100 entries

## Processing Logic

### Stage 1: Pre-transcription (Recognition Hints)

Enhance Whisper's initial prompt with vocabulary context to bias recognition:

```swift
func buildEnhancedPrompt(basePrompt: String, vocabulary: [VocabularyEntry]) -> String {
    let words = vocabulary
        .filter { $0.isEnabled }
        .map { $0.inputWord }

    if words.isEmpty {
        return basePrompt
    }

    let vocabContext = "Context: " + words.joined(separator: ", ")

    if basePrompt.isEmpty {
        return vocabContext
    }
    return basePrompt + ". " + vocabContext
}
```

**Integration:** Called before `whisper_full()` in `TranscriptionService.swift`

### Stage 2: Post-transcription (Replacements)

Apply text replacements after Whisper returns results:

```swift
func applyVocabularyReplacements(text: String, vocabulary: [VocabularyEntry]) -> String {
    var result = text

    for entry in vocabulary where entry.isEnabled && entry.isReplacementEntry {
        result = result.replacingOccurrencesCasePreserving(
            of: entry.inputWord,
            with: entry.replacement!
        )
    }

    return result
}
```

**Case handling:** Case-insensitive matching with case preservation
- "anza" → "onza"
- "ANZA" → "ONZA"
- "Anza" → "Onza"

**Integration:** After existing `[MUSIC]`/`[BLANK_AUDIO]` cleanup in `TranscriptionService.swift` (~line 286)

## UI Design

### New Vocabulary Tab

Add as tab index 3 in `Settings.swift` (shift Advanced to index 4):

```
┌─────────────────────────────────────────────────────────┐
│  [Shortcuts] [Model] [Transcription] [Vocabulary] [Advanced]  │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  Vocabulary                                             │
│  Help recognize names, acronyms, and custom terms.      │
│                                                         │
│  ┌─────────────────┐ ┌─────────────────┐ ┌─────┐       │
│  │ Word or phrase  │ │ Replace with... │ │ Add │       │
│  └─────────────────┘ └─────────────────┘ └─────┘       │
│                                                         │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ ☑ ultrathink                                    │ ✕ │
│  │ ☑ Anza → Onza                                   │ ✕ │
│  │ ☑ k8s → Kubernetes                              │ ✕ │
│  │ ☐ API (disabled)                                │ ✕ │
│  └─────────────────────────────────────────────────────┘   │
│                                                         │
│  [Import...] [Export...]                                │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

### UI Components

- **Input row:** Word field (required) + Replacement field (optional) + Add button
- **Entry list:** Checkbox toggle, display text, delete button
- **Display format:**
  - Recognition hint: "ultrathink"
  - Replacement: "Anza → Onza"
- **Import/Export:** JSON file format via system file dialogs

## File Changes

### Modified Files

| File | Changes |
|------|---------|
| `AppPreferences.swift` | Add `vocabularyEntriesData` storage + `VocabularyEntry` struct |
| `TranscriptionService.swift` | Add `buildEnhancedPrompt()` + `applyVocabularyReplacements()`, integrate into flow |
| `Settings.swift` | Add "Vocabulary" tab (tag 3), shift Advanced to tag 4 |

### New Files

| File | Purpose |
|------|---------|
| `VocabularyView.swift` | SwiftUI view for Vocabulary tab |
| `String+CasePreserving.swift` | Extension for case-preserving string replacement |

## Import/Export Format

```json
{
  "version": 1,
  "entries": [
    {
      "id": "uuid-string",
      "inputWord": "Anza",
      "replacement": "Onza",
      "isEnabled": true
    },
    {
      "id": "uuid-string",
      "inputWord": "ultrathink",
      "replacement": null,
      "isEnabled": true
    }
  ]
}
```

- **Export:** `NSSavePanel` → saves JSON file
- **Import:** `NSOpenPanel` → merges by ID (avoids duplicates)

## Estimated Scope

~300-400 lines of new code across all files.
