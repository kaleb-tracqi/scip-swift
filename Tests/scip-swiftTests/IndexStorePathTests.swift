import Foundation
import Testing

@testable import scip_swift

/// `--index-store-path` reads an index store that another build wrote, such as an
/// `xcodebuild build-for-testing` run with its own flags, and does not build.
@Suite("Index store path")
struct IndexStorePathTests {
  @Test("an index store given by path is read without building")
  func readsTheGivenStoreWithoutBuilding() throws {
    let fixtureRepoPath = Self.fixtureRepoPath()
    let workDirectory = try Self.makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(atPath: workDirectory) }

    let projectArguments = try XcodeProjectLocator.workspaceOrProjectArguments(repoPath: fixtureRepoPath)
    let scheme = try XcodeProjectLocator.resolveScheme(
      explicitScheme: nil,
      projectArguments: projectArguments,
      repoPath: fixtureRepoPath
    )
    let store = try XcodebuildBuildRunner(
      repoPath: fixtureRepoPath,
      configuration: .debug,
      scheme: scheme,
      derivedDataPath: (workDirectory as NSString).appendingPathComponent("OwnDerivedData"),
      projectArguments: projectArguments
    ).produceIndexStore().indexStorePath

    let cacheDir = (workDirectory as NSString).appendingPathComponent("cache")
    let index = try IndexCommand.indexOneRepo(
      repoPath: fixtureRepoPath,
      output: nil,
      buildTool: nil,
      configuration: .debug,
      scheme: nil,
      cacheDir: cacheDir,
      indexOnly: false,
      indexStorePath: store,
      symbolVersion: ""
    )

    #expect(index.documents.map(\.relativePath).contains("scip-swift-test/SwiftFile.swift"))
    let derivedData = (cacheDir as NSString).appendingPathComponent("derived-data")
    #expect(
      !FileManager.default.fileExists(atPath: derivedData),
      "a given index store must not trigger a build into \(derivedData)"
    )
  }

  @Test("a missing index store path fails before anything builds")
  func missingStoreFails() throws {
    let workDirectory = try Self.makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(atPath: workDirectory) }
    let missing = (workDirectory as NSString).appendingPathComponent("no-such-store")
    let cacheDir = (workDirectory as NSString).appendingPathComponent("cache")

    #expect(throws: BuildError.self) {
      _ = try IndexCommand.indexOneRepo(
        repoPath: Self.fixtureRepoPath(),
        output: nil,
        buildTool: nil,
        configuration: .debug,
        scheme: nil,
        cacheDir: cacheDir,
        indexOnly: false,
        indexStorePath: missing,
        symbolVersion: ""
      )
    }
    let derivedData = (cacheDir as NSString).appendingPathComponent("derived-data")
    #expect(!FileManager.default.fileExists(atPath: derivedData))
  }

  static func fixtureRepoPath() -> String {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .appendingPathComponent("Fixtures/XcodeTestProject")
      .path
  }

  static func makeTemporaryDirectory() throws -> String {
    let path = (NSTemporaryDirectory() as NSString)
      .appendingPathComponent("scip-swift-store-path-\(UUID().uuidString)")
    try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
    return path
  }
}
