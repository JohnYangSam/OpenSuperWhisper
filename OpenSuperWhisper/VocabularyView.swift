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
