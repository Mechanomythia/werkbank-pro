import Foundation
import WerkbankProCore
import XCTest

final class SpaceCacheTests: XCTestCase {
    private var dir: URL!
    private var file: URL { dir.appendingPathComponent("werkbank pro/space-cache.json") }

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("SpaceCacheTests-\(UUID().uuidString)")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: dir)
    }

    private func project(_ id: String) -> FeedProject {
        let json = """
        {"id":"\(id)","title":"\(id)","url":"u","proposals":{"total":1,"active":0},
         "openQuestions":0,"openTasks":0,"reviews":0,"activeAgents":1,"updatedAt":1}
        """
        return try! JSONDecoder().decode(FeedProject.self, from: Data(json.utf8))
    }

    private func session(_ url: String) -> FeedSession {
        let json = """
        {"proposalId":1,"proposalTitle":"t","agent":"builder","role":"builder","status":"working",
         "activity":"","sessionUrl":"\(url)","lastSeenAt":1}
        """
        return try! JSONDecoder().decode(FeedSession.self, from: Data(json.utf8))
    }

    func testFreshForTenSecondsAfterARefresh() {
        let c = SpaceCache(file: nil)
        let t = Date()
        XCTAssertFalse(c.isFresh(now: t))
        c.setProjects([project("a")], now: t)
        XCTAssertTrue(c.isFresh(now: t.addingTimeInterval(9)))
        XCTAssertFalse(c.isFresh(now: t.addingTimeInterval(10)))
    }

    func testSessionsFetchedAtMostOnceAMinutePerApp() {
        let c = SpaceCache(file: nil)
        let t = Date()
        XCTAssertTrue(c.shouldFetchSessions("a", now: t))
        XCTAssertFalse(c.shouldFetchSessions("a", now: t.addingTimeInterval(59)))
        XCTAssertTrue(c.shouldFetchSessions("b", now: t.addingTimeInterval(59)))
        XCTAssertTrue(c.shouldFetchSessions("a", now: t.addingTimeInterval(60)))
    }

    func testSessionsStayPerAppUntilReplaced() {
        let c = SpaceCache(file: nil)
        c.setSessions([session("x")], for: "a")
        c.setSessions([session("y")], for: "b")
        c.setProjects([project("a"), project("b")])
        XCTAssertEqual(c.sessions["a"], [session("x")])
        c.setSessions([session("z")], for: "a")
        XCTAssertEqual(c.sessions["a"], [session("z")])
        XCTAssertEqual(c.sessions["b"], [session("y")])
    }

    func testSavedAndLoadedAcrossLaunches() {
        let c = SpaceCache(file: file)
        c.setProjects([project("a")])
        c.setSessions([session("x")], for: "a")
        c.save()
        let again = SpaceCache(file: file)
        XCTAssertEqual(again.projects, [project("a")])
        XCTAssertEqual(again.sessions["a"], [session("x")])
        XCTAssertFalse(again.isFresh(), "a launch always refreshes")
        XCTAssertTrue(again.shouldFetchSessions("a"), "fetch times are not saved")
    }

    func testClearEmptiesAndDeletesTheFile() {
        let c = SpaceCache(file: file)
        c.setProjects([project("a")])
        c.setSessions([session("x")], for: "a")
        c.save()
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        c.clear()
        XCTAssertTrue(c.projects.isEmpty)
        XCTAssertTrue(c.sessions.isEmpty)
        XCTAssertFalse(c.isFresh())
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertTrue(SpaceCache(file: file).projects.isEmpty)
    }

    func testCorruptFileIsIgnoredAndDeleted() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: file)
        let c = SpaceCache(file: file)
        XCTAssertTrue(c.projects.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }
}
