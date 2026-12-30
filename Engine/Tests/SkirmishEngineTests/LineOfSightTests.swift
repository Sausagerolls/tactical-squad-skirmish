import Testing
@testable import SkirmishEngine

struct LineOfSightTests {
    @Test func buildingsBlock() {
        #expect(Board("a....b").sees())
        #expect(!Board("a..#.b").sees())
        #expect(!Board("a.....", "..##..", "..##..", ".....b").sees())
        #expect(Board("a..-.b").sees(), "sees over a half-height wall")
    }

    @Test func doorway() {
        let board = Board("..#..", "a...b", "..#..", "..#.c")
        #expect(board.sees("a", "b"))
        #expect(!board.sees("a", "c"))
    }

    @Test func wallIsSeenButNothingBehindIt() {
        let board = Board("a.#..")
        let seen = board.map.visibleTiles(from: board.at("a"), sight: 10)
        #expect(seen == [Coord(0, 0), Coord(1, 0), Coord(2, 0)])
    }

    @Test func corners() {
        #expect(Board("a#", ".b").sees(), "looks past one corner")
        #expect(!Board("a#", "#b").sees(), "not between walls that touch diagonally")
    }

    @Test(arguments: [
        ("..1..", false), // a hill between low ground
        ("1...1", true), // across a valley
        ("..#...", false),
        ("2.#...", true), // over a wall from high ground
        ("2.H...", false),
        ("2...#.", false), // close behind the wall
        ("2...#.....", true), // farther back from it
        ("222.", false), // the foot of a cliff, from back off the edge
        ("2...", true),
    ])
    func elevation(row: String, visible: Bool) {
        let map = Board(row).map
        #expect(map.hasLineOfSight(from: Coord(0, 0), to: Coord(row.count - 1, 0)) == visible)
    }

    @Test func symmetric() {
        let map = Board(
            "..1#..2.", ".-..H.3.", "1..#...-", ".2..1#..", "#..-..4.", "..H..1..", ".1..#..2").map
        var blocked = 0
        for a in map.coords {
            for b in map.coords {
                let forward = map.hasLineOfSight(from: a, to: b)
                #expect(forward == map.hasLineOfSight(from: b, to: a))
                if !forward { blocked += 1 }
            }
        }
        #expect(blocked > 100, "the board must block enough lines to prove something")
    }

    @Test func lineHasNoGaps() {
        var last = 0
        walkLine(from: Coord(0, 7), to: Coord(5, 0)) { _, _, enter, exit, length in
            #expect(enter == last && exit <= length)
            last = exit
            return true
        }
        #expect(last == 70)

        var tiles: [[Coord]] = []
        walkLine(from: Coord(0, 0), to: Coord(3, 1)) { tile, other, _, _, _ in
            tiles.append([tile] + (other.map { [$0] } ?? []))
            return true
        }
        #expect(tiles == [
            [Coord(0, 0)], [Coord(1, 0)], [Coord(2, 0), Coord(1, 1)], [Coord(2, 1)], [Coord(3, 1)],
        ])
    }
}
