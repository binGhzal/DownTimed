#if os(macOS)
  import Foundation
  import Testing

  @Suite("Localization catalog contract")
  struct LocalizationCatalogContractTests {
    @Test
    func generatedSymbolsHaveExactCatalogAndProductionParity() throws {
      let repository = try LocalizationRepositoryLayout.locate()
      let catalogKeys = Set(try repository.localizationCatalog().keys)
      let outputDirectory = try makeTemporaryDirectory(prefix: "DownTimedGeneratedLocalization")
      defer { removeTemporaryDirectory(outputDirectory) }

      let printed = try runXCStringsTool(["print", repository.catalog.path])
      #expect(
        printed.status == 0,
        Comment(rawValue: printed.standardOutput + printed.standardError)
      )
      let printedKeys = printed.standardOutput.split(whereSeparator: \.isNewline).map(String.init)
      #expect(printedKeys.count == catalogKeys.count)
      #expect(Set(printedKeys) == catalogKeys)

      let generated = try runXCStringsTool([
        "generate-symbols",
        repository.catalog.path,
        "--output-directory",
        outputDirectory.path,
        "--language",
        "swift",
      ])
      #expect(
        generated.status == 0,
        Comment(rawValue: generated.standardOutput + generated.standardError)
      )

      let generatedFiles = try FileManager.default.contentsOfDirectory(
        at: outputDirectory,
        includingPropertiesForKeys: nil
      ).filter { $0.pathExtension == "swift" }
      let generatedFile = try #require(generatedFiles.only)
      let generatedSource = try String(contentsOf: generatedFile, encoding: .utf8)
      let generatedSymbols = try generatedCatalogSymbols(in: generatedSource)
      let generatedKeys = Set(generatedSymbols.map(\.key))
      let generatedNames = Set(generatedSymbols.map(\.name))

      #expect(generatedSymbols.count == catalogKeys.count)
      #expect(generatedKeys == catalogKeys)
      #expect(generatedNames.count == generatedSymbols.count)

      let usage = try repository.productionGeneratedSymbolUsage()
      let usedNames = Set(usage.symbolNames)
      #expect(
        usage.rawLookupPaths.isEmpty,
        Comment(
          rawValue:
            "Production localization must not use raw catalog keys: "
            + usage.rawLookupPaths.joined(separator: ", ")
        )
      )
      #expect(
        usage.indirectCallPaths.isEmpty,
        Comment(
          rawValue:
            "Production localization calls must name their generated symbol directly: "
            + usage.indirectCallPaths.joined(separator: ", ")
        )
      )
      #expect(
        usedNames == generatedNames,
        Comment(
          rawValue:
            "Unused generated symbols: \(generatedNames.subtracting(usedNames).sorted()); "
            + "unknown production symbols: \(usedNames.subtracting(generatedNames).sorted())"
        )
      )
    }

    @Test
    func everyBaseEnglishEntryIsReviewedAndNonempty() throws {
      let repository = try LocalizationRepositoryLayout.locate()
      let catalog = try repository.localizationCatalog()

      for key in catalog.keys.sorted() {
        let entry = try #require(catalog[key])
        #expect(entry["extractionState"] as? String == "manual", "Unreviewed key: \(key)")
        #expect(!(entry["comment"] as? String ?? "").isEmpty, "Missing comment: \(key)")

        let localizations = try #require(entry["localizations"] as? [String: Any])
        let english = try #require(localizations["en"] as? [String: Any])
        if let stringUnit = english["stringUnit"] as? [String: Any] {
          #expect(stringUnit["state"] as? String == "translated", "Unreviewed English: \(key)")
          #expect(!(stringUnit["value"] as? String ?? "").isEmpty, "Empty English: \(key)")
          continue
        }

        let variations = try #require(english["variations"] as? [String: Any])
        let plurals = try #require(variations["plural"] as? [String: Any])
        for category in ["one", "other"] {
          let variation = try #require(plurals[category] as? [String: Any])
          let stringUnit = try #require(variation["stringUnit"] as? [String: Any])
          #expect(
            stringUnit["state"] as? String == "translated",
            "Unreviewed \(category) English: \(key)"
          )
          #expect(
            !(stringUnit["value"] as? String ?? "").isEmpty,
            "Empty \(category) English: \(key)"
          )
        }
      }
    }

    @Test
    func baseEnglishCatalogCompiles() throws {
      let repository = try LocalizationRepositoryLayout.locate()
      let outputDirectory = try makeTemporaryDirectory(prefix: "DownTimedLocalization")
      defer { removeTemporaryDirectory(outputDirectory) }

      let compiled = try runXCStringsTool([
        "compile",
        repository.catalog.path,
        "--output-directory",
        outputDirectory.path,
        "--language",
        "en",
        "--serialization-format",
        "text",
      ])
      #expect(
        compiled.status == 0,
        Comment(rawValue: compiled.standardOutput + compiled.standardError)
      )
    }
  }

  private struct GeneratedCatalogSymbol: Equatable {
    let key: String
    let name: String
  }

  private struct ProductionGeneratedSymbolUsage {
    let symbolNames: [String]
    let rawLookupPaths: [String]
    let indirectCallPaths: [String]
  }

  private struct XCStringsToolResult {
    let status: Int32
    let standardOutput: String
    let standardError: String
  }

  private struct LocalizationRepositoryLayout {
    let root: URL

    var featureSources: URL {
      root.appending(path: "DownTimedPackage/Sources/DownTimedFeature")
    }

    var catalog: URL {
      featureSources.appending(path: "Resources/Localizable.xcstrings")
    }

    static func locate() throws -> Self {
      var candidate = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      let fileManager = FileManager.default

      while candidate.path != "/" {
        let projectFile = candidate.appending(path: "DownTimed.xcodeproj/project.pbxproj")
        let packageFile = candidate.appending(path: "DownTimedPackage/Package.swift")
        if fileManager.fileExists(atPath: projectFile.path),
          fileManager.fileExists(atPath: packageFile.path)
        {
          return Self(root: candidate)
        }
        candidate.deleteLastPathComponent()
      }

      throw LocalizationContractError.repositoryRootUnavailable
    }

    func localizationCatalog() throws -> [String: [String: Any]] {
      let data = try Data(contentsOf: catalog)
      guard
        let document = try JSONSerialization.jsonObject(with: data) as? [String: Any],
        document["sourceLanguage"] as? String == "en",
        let strings = document["strings"] as? [String: [String: Any]]
      else {
        throw LocalizationContractError.invalidCatalog
      }
      return strings
    }

    func productionGeneratedSymbolUsage() throws -> ProductionGeneratedSymbolUsage {
      let enumerator = try required(
        FileManager.default.enumerator(
          at: featureSources,
          includingPropertiesForKeys: nil
        ),
        error: .sourceEnumerationUnavailable
      )
      let callMarker = "DownTimedLocalization.localized("
      let rawMarker = "DownTimedLocalization.string("
      let directSymbolPattern = try NSRegularExpression(
        pattern: #"DownTimedLocalization\.localized\(\s*\.([A-Za-z][A-Za-z0-9_]*)"#
      )
      var symbolNames: [String] = []
      var rawLookupPaths: [String] = []
      var indirectCallPaths: [String] = []

      while let file = enumerator.nextObject() as? URL {
        guard file.pathExtension == "swift" else { continue }
        let source = try String(contentsOf: file, encoding: .utf8)
        if source.contains(rawMarker) {
          rawLookupPaths.append(file.path)
        }

        let matches = directSymbolPattern.matches(
          in: source,
          range: NSRange(source.startIndex..<source.endIndex, in: source)
        )
        let callCount = source.components(separatedBy: callMarker).count - 1
        if matches.count != callCount {
          indirectCallPaths.append(file.path)
        }
        for match in matches {
          guard let range = Range(match.range(at: 1), in: source) else {
            throw LocalizationContractError.invalidGeneratedSymbolUsage(file.path)
          }
          symbolNames.append(String(source[range]))
        }
      }

      return ProductionGeneratedSymbolUsage(
        symbolNames: symbolNames,
        rawLookupPaths: rawLookupPaths.sorted(),
        indirectCallPaths: indirectCallPaths.sorted()
      )
    }
  }

  private func runXCStringsTool(_ arguments: [String]) throws -> XCStringsToolResult {
    let standardOutput = Pipe()
    let standardError = Pipe()
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    process.arguments = ["xcstringstool"] + arguments
    process.standardOutput = standardOutput
    process.standardError = standardError

    try process.run()
    process.waitUntilExit()

    return XCStringsToolResult(
      status: process.terminationStatus,
      standardOutput: String(
        decoding: standardOutput.fileHandleForReading.readDataToEndOfFile(),
        as: UTF8.self
      ),
      standardError: String(
        decoding: standardError.fileHandleForReading.readDataToEndOfFile(),
        as: UTF8.self
      )
    )
  }

  private func generatedCatalogSymbols(in source: String) throws -> [GeneratedCatalogSymbol] {
    var pendingKey: String?
    var result: [GeneratedCatalogSymbol] = []

    for line in source.split(whereSeparator: \.isNewline).map(String.init) {
      if let key = generatedCatalogKey(in: line) {
        guard pendingKey == nil else {
          throw LocalizationContractError.invalidGeneratedSymbols
        }
        pendingKey = key
        continue
      }
      guard let key = pendingKey, let name = generatedDeclarationName(in: line) else {
        continue
      }
      result.append(GeneratedCatalogSymbol(key: key, name: name))
      pendingKey = nil
    }

    guard pendingKey == nil, !result.isEmpty else {
      throw LocalizationContractError.invalidGeneratedSymbols
    }
    return result
  }

  private func generatedCatalogKey(in line: String) -> String? {
    let prefix = "Localized string for key “"
    let suffix = "” in table"
    guard
      let prefixRange = line.range(of: prefix),
      let suffixRange = line.range(
        of: suffix,
        range: prefixRange.upperBound..<line.endIndex
      )
    else {
      return nil
    }
    return String(line[prefixRange.upperBound..<suffixRange.lowerBound])
  }

  private func generatedDeclarationName(in line: String) -> String? {
    let line = line.trimmingCharacters(in: .whitespaces)
    for declaration in [
      (prefix: "static var ", suffix: ":"),
      (prefix: "static func ", suffix: "("),
    ] {
      guard line.hasPrefix(declaration.prefix) else { continue }
      let start = line.index(line.startIndex, offsetBy: declaration.prefix.count)
      guard let end = line[start...].firstIndex(of: Character(declaration.suffix)) else {
        return nil
      }
      return String(line[start..<end])
    }
    return nil
  }

  private func makeTemporaryDirectory(prefix: String) throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appending(
      path: "\(prefix)-\(UUID().uuidString)"
    )
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
    return directory
  }

  private func removeTemporaryDirectory(_ directory: URL) {
    do {
      try FileManager.default.removeItem(at: directory)
    } catch {
      preconditionFailure("Could not remove localization test output: \(error)")
    }
  }

  private func required<T>(_ value: T?, error: LocalizationContractError) throws -> T {
    guard let value else { throw error }
    return value
  }

  extension Collection {
    fileprivate var only: Element? {
      count == 1 ? first : nil
    }
  }

  private enum LocalizationContractError: Error {
    case repositoryRootUnavailable
    case invalidCatalog
    case sourceEnumerationUnavailable
    case invalidGeneratedSymbols
    case invalidGeneratedSymbolUsage(String)
  }
#endif
