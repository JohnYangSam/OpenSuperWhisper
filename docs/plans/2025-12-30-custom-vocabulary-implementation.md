# Custom Vocabulary Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add custom vocabulary support with recognition hints and text replacements.

**Architecture:** Vocabulary entries stored in UserDefaults as JSON-encoded Data. Recognition hints appended to Whisper's initial prompt pre-transcription. Replacements applied as post-processing after transcription with case-preserving matching.

**Tech Stack:** Swift, SwiftUI, UserDefaults, Codable

---

## Task 1: Add VocabularyEntry Model

**Files:**
- Create: `OpenSuperWhisper/Models/VocabularyEntry.swift`

**Step 1: Create the vocabulary entry model**

Create `OpenSuperWhisper/Models/VocabularyEntry.swift`:

```swift
import Foundation

struct VocabularyEntry: Codable, Identifiable, Equatable {
    let id: UUID
    var inputWord: String
    var replacement: String?
    var isEnabled: Bool

    var isReplacementEntry: Bool {
        guard let replacement = replacement else { return false }
        return !replacement.isEmpty
    }

    init(id: UUID = UUID(), inputWord: String, replacement: String? = nil, isEnabled: Bool = true) {
        self.id = id
        self.inputWord = inputWord
        self.replacement = replacement
        self.isEnabled = isEnabled
    }
}
```

**Step 2: Commit**

```bash
git add OpenSuperWhisper/Models/VocabularyEntry.swift
git commit -m "feat: add VocabularyEntry model"
```

---

## Task 2: Add Case-Preserving String Extension

**Files:**
- Create: `OpenSuperWhisper/Utils/String+CasePreserving.swift`

**Step 1: Create the string extension**

Create `OpenSuperWhisper/Utils/String+CasePreserving.swift`:

```swift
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
```

**Step 2: Commit**

```bash
git add OpenSuperWhisper/Utils/String+CasePreserving.swift
git commit -m "feat: add case-preserving string replacement extension"
```

---

## Task 3: Add Vocabulary Storage to AppPreferences

**Files:**
- Modify: `OpenSuperWhisper/Utils/AppPreferences.swift`

**Step 1: Add vocabulary entries storage**

In `AppPreferences.swift`, add after line 70 (`useAsianAutocorrect`):

```swift
    @UserDefault(key: "vocabularyEntriesData", defaultValue: Data())
    var vocabularyEntriesData: Data

    var vocabularyEntries: [VocabularyEntry] {
        get {
            guard !vocabularyEntriesData.isEmpty else { return [] }
            do {
                return try JSONDecoder().decode([VocabularyEntry].self, from: vocabularyEntriesData)
            } catch {
                print("Failed to decode vocabulary entries: \(error)")
                return []
            }
        }
        set {
            do {
                vocabularyEntriesData = try JSONEncoder().encode(newValue)
            } catch {
                print("Failed to encode vocabulary entries: \(error)")
            }
        }
    }
```

**Step 2: Commit**

```bash
git add OpenSuperWhisper/Utils/AppPreferences.swift
git commit -m "feat: add vocabulary entries storage to AppPreferences"
```

---

## Task 4: Add Vocabulary to Settings Struct

**Files:**
- Modify: `OpenSuperWhisper/Settings.swift`

**Step 1: Add vocabularyEntries to Settings struct**

In `Settings.swift`, find the `Settings` struct (around line 120). Add a new property after `useAsianAutocorrect`:

After line 130:
```swift
    var vocabularyEntries: [VocabularyEntry]
```

In the `init()` method, after line 143:
```swift
        self.vocabularyEntries = prefs.vocabularyEntries
```

**Step 2: Commit**

```bash
git add OpenSuperWhisper/Settings.swift
git commit -m "feat: add vocabularyEntries to Settings struct"
```

---

## Task 5: Integrate Vocabulary into Transcription - Initial Prompt

**Files:**
- Modify: `OpenSuperWhisper/TranscriptionService.swift`

**Step 1: Add helper function to build enhanced prompt**

In `TranscriptionService.swift`, add this function after the `getContext()` function (around line 341):

```swift
    /// Builds an enhanced initial prompt by appending vocabulary words as context.
    private func buildEnhancedPrompt(basePrompt: String, vocabulary: [VocabularyEntry]) -> String {
        let enabledWords = vocabulary
            .filter { $0.isEnabled }
            .map { $0.inputWord }

        guard !enabledWords.isEmpty else { return basePrompt }

        let vocabContext = "Context: " + enabledWords.joined(separator: ", ")

        if basePrompt.isEmpty {
            return vocabContext
        }
        return basePrompt + ". " + vocabContext
    }
```

**Step 2: Use enhanced prompt in transcription**

In `TranscriptionService.swift`, find line 190:
```swift
params.initialPrompt = settings.initialPrompt.isEmpty ? nil : settings.initialPrompt
```

Replace with:
```swift
let enhancedPrompt = buildEnhancedPrompt(basePrompt: settings.initialPrompt, vocabulary: settings.vocabularyEntries)
params.initialPrompt = enhancedPrompt.isEmpty ? nil : enhancedPrompt
```

**Step 3: Commit**

```bash
git add OpenSuperWhisper/TranscriptionService.swift
git commit -m "feat: integrate vocabulary into initial prompt"
```

---

## Task 6: Integrate Vocabulary into Transcription - Post-Processing

**Files:**
- Modify: `OpenSuperWhisper/TranscriptionService.swift`

**Step 1: Add helper function to apply replacements**

In `TranscriptionService.swift`, add this function after `buildEnhancedPrompt`:

```swift
    /// Applies vocabulary replacements to transcribed text with case preservation.
    private func applyVocabularyReplacements(text: String, vocabulary: [VocabularyEntry]) -> String {
        var result = text

        for entry in vocabulary where entry.isEnabled && entry.isReplacementEntry {
            if let replacement = entry.replacement {
                result = result.replacingOccurrencesCasePreserving(of: entry.inputWord, with: replacement)
            }
        }

        return result
    }
```

**Step 2: Apply replacements in post-processing**

In `TranscriptionService.swift`, find the post-processing section around line 283-286:
```swift
            // Apply Asian autocorrect if enabled and language is Chinese, Japanese, or Korean
            var processedText = cleanedText
            if ["zh", "ja", "ko"].contains(settings.selectedLanguage) && settings.useAsianAutocorrect && !cleanedText.isEmpty {
                processedText = AutocorrectWrapper.format(cleanedText)
            }
```

Add vocabulary replacement after the Asian autocorrect block:
```swift
            // Apply Asian autocorrect if enabled and language is Chinese, Japanese, or Korean
            var processedText = cleanedText
            if ["zh", "ja", "ko"].contains(settings.selectedLanguage) && settings.useAsianAutocorrect && !cleanedText.isEmpty {
                processedText = AutocorrectWrapper.format(cleanedText)
            }

            // Apply vocabulary replacements
            processedText = await self.applyVocabularyReplacements(text: processedText, vocabulary: settings.vocabularyEntries)
```

**Step 3: Commit**

```bash
git add OpenSuperWhisper/TranscriptionService.swift
git commit -m "feat: apply vocabulary replacements in post-processing"
```

---

## Task 7: Create VocabularyView UI

**Files:**
- Create: `OpenSuperWhisper/VocabularyView.swift`

**Step 1: Create the vocabulary settings view**

Create `OpenSuperWhisper/VocabularyView.swift`:

```swift
import SwiftUI
import UniformTypeIdentifiers

struct VocabularyView: View {
    @Binding var vocabularyEntries: [VocabularyEntry]
    @State private var newWord: String = ""
    @State private var newReplacement: String = ""
    @State private var showingImportPicker = false
    @State private var showingExportPicker = false
    @State private var showingImportError = false
    @State private var importErrorMessage = ""

    var body: some View {
        Form {
            VStack(spacing: 20) {
                // Header and input
                VStack(alignment: .leading, spacing: 16) {
                    Text("Vocabulary")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text("Help recognize names, acronyms, and custom terms. Add replacements to auto-correct transcriptions.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    // Input row
                    HStack(spacing: 12) {
                        TextField("Word or phrase", text: $newWord)
                            .textFieldStyle(.roundedBorder)
                            .frame(minWidth: 150)

                        TextField("Replace with... (optional)", text: $newReplacement)
                            .textFieldStyle(.roundedBorder)
                            .frame(minWidth: 150)

                        Button("Add") {
                            addEntry()
                        }
                        .disabled(newWord.trimmingCharacters(in: .whitespaces).isEmpty)
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding()
                .background(Color(.controlBackgroundColor).opacity(0.3))
                .cornerRadius(12)

                // Entries list
                VStack(alignment: .leading, spacing: 16) {
                    Text("Entries")
                        .font(.headline)
                        .foregroundColor(.primary)

                    if vocabularyEntries.isEmpty {
                        Text("No vocabulary entries yet. Add words above to help with recognition.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 20)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 8) {
                                ForEach($vocabularyEntries) { $entry in
                                    VocabularyEntryRow(entry: $entry, onDelete: {
                                        deleteEntry(entry)
                                    })
                                }
                            }
                        }
                        .frame(maxHeight: 200)
                    }
                }
                .padding()
                .background(Color(.controlBackgroundColor).opacity(0.3))
                .cornerRadius(12)

                // Import/Export
                HStack {
                    Button("Import...") {
                        showingImportPicker = true
                    }
                    .buttonStyle(.bordered)

                    Button("Export...") {
                        showingExportPicker = true
                    }
                    .buttonStyle(.bordered)
                    .disabled(vocabularyEntries.isEmpty)

                    Spacer()

                    if !vocabularyEntries.isEmpty {
                        Text("\(vocabularyEntries.count) entries")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding()
        }
        .fileImporter(
            isPresented: $showingImportPicker,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .fileExporter(
            isPresented: $showingExportPicker,
            document: VocabularyDocument(entries: vocabularyEntries),
            contentType: .json,
            defaultFilename: "vocabulary"
        ) { result in
            if case .failure(let error) = result {
                print("Export failed: \(error)")
            }
        }
        .alert("Import Error", isPresented: $showingImportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importErrorMessage)
        }
    }

    private func addEntry() {
        let trimmedWord = newWord.trimmingCharacters(in: .whitespaces)
        guard !trimmedWord.isEmpty else { return }

        let trimmedReplacement = newReplacement.trimmingCharacters(in: .whitespaces)
        let replacement: String? = trimmedReplacement.isEmpty ? nil : trimmedReplacement

        let entry = VocabularyEntry(inputWord: trimmedWord, replacement: replacement)
        vocabularyEntries.append(entry)

        newWord = ""
        newReplacement = ""
    }

    private func deleteEntry(_ entry: VocabularyEntry) {
        vocabularyEntries.removeAll { $0.id == entry.id }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }

            guard url.startAccessingSecurityScopedResource() else {
                importErrorMessage = "Unable to access the selected file."
                showingImportError = true
                return
            }
            defer { url.stopAccessingSecurityScopedResource() }

            do {
                let data = try Data(contentsOf: url)
                let imported = try JSONDecoder().decode(VocabularyExport.self, from: data)

                // Merge imported entries, avoiding duplicates by ID
                let existingIds = Set(vocabularyEntries.map { $0.id })
                let newEntries = imported.entries.filter { !existingIds.contains($0.id) }
                vocabularyEntries.append(contentsOf: newEntries)
            } catch {
                importErrorMessage = "Failed to read vocabulary file: \(error.localizedDescription)"
                showingImportError = true
            }

        case .failure(let error):
            importErrorMessage = "Import failed: \(error.localizedDescription)"
            showingImportError = true
        }
    }
}

struct VocabularyEntryRow: View {
    @Binding var entry: VocabularyEntry
    let onDelete: () -> Void

    var body: some View {
        HStack {
            Toggle("", isOn: $entry.isEnabled)
                .labelsHidden()
                .toggleStyle(CheckboxToggleStyle())

            if entry.isReplacementEntry, let replacement = entry.replacement {
                Text("\(entry.inputWord) → \(replacement)")
                    .foregroundColor(entry.isEnabled ? .primary : .secondary)
            } else {
                Text(entry.inputWord)
                    .foregroundColor(entry.isEnabled ? .primary : .secondary)
            }

            Spacer()

            Button(action: onDelete) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.controlBackgroundColor).opacity(entry.isEnabled ? 0.5 : 0.2))
        .cornerRadius(8)
    }
}

// MARK: - Import/Export Types

struct VocabularyExport: Codable {
    let version: Int
    let entries: [VocabularyEntry]

    init(entries: [VocabularyEntry]) {
        self.version = 1
        self.entries = entries
    }
}

struct VocabularyDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var entries: [VocabularyEntry]

    init(entries: [VocabularyEntry]) {
        self.entries = entries
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let export = try JSONDecoder().decode(VocabularyExport.self, from: data)
        entries = export.entries
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let export = VocabularyExport(entries: entries)
        let data = try JSONEncoder().encode(export)
        return FileWrapper(regularFileWithContents: data)
    }
}
```

**Step 2: Commit**

```bash
git add OpenSuperWhisper/VocabularyView.swift
git commit -m "feat: add VocabularyView UI component"
```

---

## Task 8: Add Vocabulary Tab to Settings

**Files:**
- Modify: `OpenSuperWhisper/Settings.swift`

**Step 1: Add vocabularyEntries to SettingsViewModel**

In `Settings.swift`, find `SettingsViewModel` class. Add after `useAsianAutocorrect` property (around line 85-89):

```swift
    @Published var vocabularyEntries: [VocabularyEntry] {
        didSet {
            AppPreferences.shared.vocabularyEntries = vocabularyEntries
        }
    }
```

In the `init()` method, add after line 104 (`self.useAsianAutocorrect = ...`):
```swift
        self.vocabularyEntries = prefs.vocabularyEntries
```

**Step 2: Add Vocabulary tab to SettingsView**

In `Settings.swift`, find the `TabView` in `SettingsView` body (around line 155). Add the Vocabulary tab between Transcription (tag 2) and Advanced.

Change Advanced from `.tag(3)` to `.tag(4)`:
```swift
            // Advanced Settings
            advancedSettings
                .tabItem {
                    Label("Advanced", systemImage: "gear")
                }
                .tag(4)
```

Add Vocabulary tab before Advanced:
```swift
            // Vocabulary Settings
            VocabularyView(vocabularyEntries: $viewModel.vocabularyEntries)
                .tabItem {
                    Label("Vocabulary", systemImage: "text.book.closed")
                }
                .tag(3)
```

**Step 3: Commit**

```bash
git add OpenSuperWhisper/Settings.swift
git commit -m "feat: add Vocabulary tab to Settings"
```

---

## Task 9: Add Files to Xcode Project

**Files:**
- Modify: `OpenSuperWhisper.xcodeproj/project.pbxproj`

**Step 1: Add new files to Xcode project**

Open Xcode, then:
1. Right-click on `OpenSuperWhisper/Models` folder → Add Files to "OpenSuperWhisper"
2. Select `VocabularyEntry.swift`
3. Right-click on `OpenSuperWhisper/Utils` folder → Add Files to "OpenSuperWhisper"
4. Select `String+CasePreserving.swift`
5. Right-click on `OpenSuperWhisper` folder → Add Files to "OpenSuperWhisper"
6. Select `VocabularyView.swift`

Alternatively, if Models folder doesn't exist, create the file in OpenSuperWhisper folder.

**Step 2: Build and verify**

Build the project in Xcode (Cmd+B) to verify everything compiles.

**Step 3: Commit**

```bash
git add .
git commit -m "chore: add new files to Xcode project"
```

---

## Task 10: Manual Testing

**Test 1: Recognition hints**
1. Open Settings → Vocabulary tab
2. Add "ultrathink" (no replacement)
3. Record audio saying "ultrathink"
4. Verify transcription recognizes it correctly

**Test 2: Replacements**
1. Add "k8s" with replacement "Kubernetes"
2. Record audio saying "k8s"
3. Verify transcription shows "Kubernetes"

**Test 3: Case preservation**
1. Add "anza" with replacement "onza"
2. Record audio saying "ANZA", "Anza", "anza"
3. Verify each maintains its case pattern

**Test 4: Import/Export**
1. Add a few entries
2. Click Export, save file
3. Delete all entries
4. Click Import, load file
5. Verify entries restored

**Test 5: Toggle entries**
1. Add entry, uncheck it
2. Verify it doesn't affect transcription
3. Re-enable, verify it works again

---

## Summary

| Task | Files | Description |
|------|-------|-------------|
| 1 | VocabularyEntry.swift | Data model |
| 2 | String+CasePreserving.swift | Case-preserving replacement |
| 3 | AppPreferences.swift | Storage |
| 4 | Settings.swift (struct) | Add to Settings struct |
| 5 | TranscriptionService.swift | Initial prompt integration |
| 6 | TranscriptionService.swift | Post-processing integration |
| 7 | VocabularyView.swift | UI component |
| 8 | Settings.swift (view) | Add tab |
| 9 | project.pbxproj | Xcode integration |
| 10 | - | Manual testing |
