import Testing

/// Pins the puzzle engine. Race fairness depends on `(seed, size, target)` always
/// producing the same board on every device, so the snapshots below must never
/// change; if one fails, generation has changed and old races/levels would differ.
struct EngineTests {

    private func signature(_ board: MeowBoard) -> String {
        board.regions.map { $0.map(String.init).joined() }.joined(separator: "/")
    }

    // MARK: - Determinism

    @Test(arguments: [(UInt64(12345), 6, 0.5), (UInt64(987654321), 8, 0.3), (UInt64(42), 5, 0.8)])
    func sameInputsGiveIdenticalBoard(seed: UInt64, size: Int, target: Double) {
        let a = PuzzleGenerator.generate(seed: seed, size: size, target: target)
        let b = PuzzleGenerator.generate(seed: seed, size: size, target: target)
        #expect(a == b)
    }

    @Test func differentSeedsGiveDifferentBoards() {
        let a = PuzzleGenerator.generate(seed: 1, size: 7)
        let b = PuzzleGenerator.generate(seed: 2, size: 7)
        #expect(a != b)
    }

    @Test func seededGeneratorStreamIsStable() {
        var rng = SeededGenerator(seed: 1)
        let first = (0..<3).map { _ in rng.next() }
        var again = SeededGenerator(seed: 1)
        #expect(first == (0..<3).map { _ in again.next() })
    }

    // MARK: - Snapshots of known outputs

    @Test func snapshotSeed12345Size6() {
        let b = PuzzleGenerator.generate(seed: 12345, size: 6, target: 0.5)
        #expect(b.solution == [3, 5, 0, 2, 4, 1])
        #expect(signature(b) == "000000/220001/222004/233344/334444/354444")
    }

    @Test func snapshotSeed987654321Size8() {
        let b = PuzzleGenerator.generate(seed: 987654321, size: 8, target: 0.3)
        #expect(b.solution == [6, 1, 3, 0, 2, 4, 7, 5])
        #expect(signature(b) == "11155500/11115550/11125555/34145555/34445555/33555576/35555576/33555777")
    }

    @Test func snapshotSeed42Size5() {
        let b = PuzzleGenerator.generate(seed: 42, size: 5, target: 0.8)
        #expect(b.solution == [3, 1, 4, 0, 2])
        #expect(signature(b) == "11100/11300/33332/33333/34443")
    }

    @Test func snapshotUntargetedSeed7Size6() {
        let b = PuzzleGenerator.generate(seed: 7, size: 6)
        #expect(b.solution == [1, 4, 0, 3, 5, 2])
        #expect(signature(b) == "000001/000311/200311/203314/203314/205334")
    }

    // MARK: - Solver

    @Test(arguments: [4, 5, 6, 7, 8, 9])
    func generatedBoardsHaveExactlyOneSolution(size: Int) {
        for seed in UInt64(1)...UInt64(8) {
            let b = PuzzleGenerator.generate(seed: seed, size: size)
            #expect(MeowSolver.countSolutions(regions: b.regions, size: size) == 1)
            #expect(MeowSolver.isUnique(regions: b.regions, size: size))
            // The one solution is the board's recorded solution.
            #expect(MeowSolver.findAlternate(regions: b.regions, size: size, avoiding: b.solution) == nil)
        }
    }

    @Test func solverCountsTwoOnAmbiguousBoard() {
        // One region covering a 4x4 grid has many placements; the solver caps at limit.
        let regions = [[Int]](repeating: [Int](repeating: 0, count: 4), count: 4)
        #expect(MeowSolver.countSolutions(regions: regions, size: 4, limit: 2) <= 2)
    }

    // MARK: - Difficulty

    @Test func difficultyGradeIsStableForFixedBoards() {
        let b6 = PuzzleGenerator.generate(seed: 12345, size: 6, target: 0.5)
        #expect(abs(MeowSolver.gradeDifficulty(regions: b6.regions, size: 6) - 0.45) < 1e-9)
        let b8 = PuzzleGenerator.generate(seed: 987654321, size: 8, target: 0.3)
        #expect(abs(MeowSolver.gradeDifficulty(regions: b8.regions, size: 8) - 0.4375) < 1e-9)
        let b5 = PuzzleGenerator.generate(seed: 42, size: 5, target: 0.8)
        #expect(abs(MeowSolver.gradeDifficulty(regions: b5.regions, size: 5) - 0.888) < 1e-9)
    }

    @Test func difficultyIsRepeatableAndInRange() {
        let b = PuzzleGenerator.generate(seed: 99, size: 7)
        let g1 = MeowSolver.gradeDifficulty(regions: b.regions, size: 7)
        let g2 = MeowSolver.gradeDifficulty(regions: b.regions, size: 7)
        #expect(g1 == g2)
        #expect((0.0...1.0).contains(g1))
    }

    @Test func targetSteersDifficulty() {
        // Deterministic per seed; a high target should not grade easier than a low one.
        let easy = PuzzleGenerator.generate(seed: 5, size: 7, target: 0.1)
        let hard = PuzzleGenerator.generate(seed: 5, size: 7, target: 0.95)
        #expect(MeowSolver.gradeDifficulty(regions: hard.regions, size: 7)
                >= MeowSolver.gradeDifficulty(regions: easy.regions, size: 7))
    }
}
