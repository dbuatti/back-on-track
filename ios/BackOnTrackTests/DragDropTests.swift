import XCTest
@testable import BackOnTrack

/// Extensive coverage for the state transitions driven by the card gestures:
/// lift → track → drop into deck, lift → cancel, place from deck, reorder,
/// essential locking and the three-card daily budget. These are the rules the
/// UI gestures call into; testing them here keeps CI independent of device
/// timing.
@MainActor
final class DragDropTests: XCTestCase {
    private func freshStore() -> AppStore {
        let store = AppStore()
        store.state.settings.compendium = .default
        return store
    }

    // MARK: Placing from the deck

    func testPlaceFromDeckAddsToBoardAndRemovesFromDeck() {
        let store = freshStore()
        XCTAssertFalse(store.compendium.board.slots.contains("study"))
        XCTAssertTrue(store.compendium.board.deck.contains("study"))

        let placed = store.placeCard("study", at: 2)

        XCTAssertTrue(placed)
        XCTAssertEqual(store.compendium.board.slots, ["morning", "anchors", "study"])
        XCTAssertFalse(store.compendium.board.deck.contains("study"))
        XCTAssertTrue(store.compendium.card("study")?.enabled == true)
    }

    func testPlaceReportsFailureWhenBudgetIsFull() {
        let store = freshStore()
        XCTAssertTrue(store.placeCard("focus", at: 2))
        XCTAssertTrue(store.placeCard("communications", at: 3))
        XCTAssertTrue(store.placeCard("addiction", at: 4))
        XCTAssertEqual(store.compendium.board.chosenCount, 3)
        XCTAssertFalse(store.canAddCard)

        let refused = store.placeCard("study", at: 5)
        XCTAssertFalse(refused, "A fourth chosen card must be refused")
        XCTAssertFalse(store.compendium.board.slots.contains("study"))
        XCTAssertTrue(store.compendium.board.deck.contains("study"))
    }

    func testPlaceAlreadyOnBoardIsANoOp() {
        let store = freshStore()
        XCTAssertTrue(store.placeCard("focus", at: 2))
        let before = store.compendium.board.slots
        XCTAssertFalse(store.placeCard("focus", at: 0))
        XCTAssertEqual(store.compendium.board.slots, before)
    }

    // MARK: Dropping back into the deck

    func testMoveToDeckReturnsCardToDeckAndDisablesIt() {
        let store = freshStore()
        store.placeCard("focus", at: 2)
        XCTAssertTrue(store.compendium.board.slots.contains("focus"))

        store.moveCardToDeck("focus")

        XCTAssertFalse(store.compendium.board.slots.contains("focus"))
        XCTAssertTrue(store.compendium.board.deck.contains("focus"))
        XCTAssertFalse(store.compendium.card("focus")?.enabled == true)
        XCTAssertTrue(store.canAddCard, "Freeing a slot re-enables adding")
    }

    func testDropToDeckThenPlaceAgainRoundTrips() {
        let store = freshStore()
        XCTAssertTrue(store.placeCard("recreation", at: 2))
        store.moveCardToDeck("recreation")
        XCTAssertTrue(store.placeCard("recreation", at: 2))
        XCTAssertEqual(store.compendium.board.slots, ["morning", "anchors", "recreation"])
    }

    // MARK: Essentials

    func testEssentialCardsAreOnBoardByDefault() {
        let store = freshStore()
        XCTAssertEqual(store.compendium.board.slots, ["morning", "anchors"])
    }

    func testEssentialDragIsLockedByDefault() {
        XCTAssertFalse(ModeState().allowEssentialDrag)
        let decoded = try? JSONDecoder().decode(ModeState.self, from: Data("{}".utf8))
        XCTAssertFalse(decoded?.allowEssentialDrag ?? true)
    }

    func testEssentialCanBeMovedOnceUserOverrides() {
        let store = freshStore()
        store.setAllowEssentialDrag(true)
        XCTAssertTrue(store.compendium.mode.allowEssentialDrag)
        store.moveCardToDeck("morning")
        XCTAssertFalse(store.compendium.board.slots.contains("morning"))
        XCTAssertTrue(store.compendium.board.deck.contains("morning"))
    }

    // MARK: Reordering

    func testMoveSlotReordersStablely() {
        let store = freshStore()
        store.placeCard("study", at: 2)
        store.placeCard("focus", at: 3)
        XCTAssertEqual(store.compendium.board.slots, ["morning", "anchors", "study", "focus"])

        store.moveSlot(from: 2, to: 3)
        XCTAssertEqual(store.compendium.board.slots, ["morning", "anchors", "focus", "study"])
    }

    func testMoveSlotClampsOutOfRangeTargets() {
        let store = freshStore()
        // A target past the end clamps to the last slot (drag-to-end).
        store.moveSlot(from: 0, to: 9)
        XCTAssertEqual(store.compendium.board.slots, ["anchors", "morning"])
        // A negative target clamps to the first slot.
        store.moveSlot(from: 1, to: -5)
        XCTAssertEqual(store.compendium.board.slots, ["morning", "anchors"])
    }

    func testMoveSlotIgnoresInvalidSource() {
        let store = freshStore()
        let before = store.compendium.board.slots
        store.moveSlot(from: 9, to: 0)
        store.moveSlot(from: 0, to: 0)
        XCTAssertEqual(store.compendium.board.slots, before)
    }

    // MARK: Invariants

    func testBoardAndDeckAreAlwaysDisjoint() {
        let store = freshStore()
        store.placeCard("study", at: 2)
        store.placeCard("focus", at: 3)
        store.moveCardToDeck("study")
        store.placeCard("recreation", at: 3)

        let slots = Set(store.compendium.board.slots)
        let deck = Set(store.compendium.board.deck)
        XCTAssertTrue(slots.isDisjoint(with: deck))
        XCTAssertEqual(slots.count + deck.count, CardKind.allCases.count)
        XCTAssertLessThanOrEqual(slots.count, DayBoard.maxSlots)
    }

    func testEveryCardKindIsSomewhereAfterMoves() {
        let store = freshStore()
        for id in ["focus", "communications", "addiction", "study", "recreation"] {
            store.placeCard(id, at: store.compendium.board.slots.count)
        }
        // Budget stops at three chosen; the rest remain in the deck.
        let all = Set(store.compendium.board.slots + store.compendium.board.deck)
        XCTAssertEqual(all, Set(CardKind.allCases.map(\.rawValue)))
    }
}
