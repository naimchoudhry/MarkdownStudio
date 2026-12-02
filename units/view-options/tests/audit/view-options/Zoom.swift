import Testing
import Foundation
import ViewOptionsContract
import ViewOptions

// MARK: - 1.1 One stored zoom

// clear-clause: view-options#1.1
@Test("view-options#1.1: the zoom is stored under \"ViewZoom\" as a Double, 1.0 meaning 100%")
func zoomStoredAsDouble() {
    #expect(ViewZoomSettings.key == "ViewZoom", "clause 1.1: key expected ViewZoom, got \(ViewZoomSettings.key)")
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 1.0)
        zoom.zoomIn()
        let stored = defaults.object(forKey: "ViewZoom")
        #expect(stored as? Double == 1.1, "clause 1.1: expected a Double 1.1 stored under ViewZoom, got \(String(describing: stored))")
        zoom.actualSize()
        #expect(defaults.object(forKey: "ViewZoom") as? Double == 1.0, "clause 1.1: expected a Double 1.0, got \(String(describing: defaults.object(forKey: "ViewZoom")))")
    }
}

// clear-clause: view-options#1.1
@Test("view-options#1.1: quit at 150% and relaunch: 150%")
func zoomRemembered() {
    withSuite { defaults in
        let first = makeZoom(defaults, storing: 1.25)
        first.zoomIn()
        #expect(first.zoom == 1.5, "clause 1.1: expected 1.5 after Zoom In from 1.25, got \(first.zoom)")
        let relaunched = Unit.makeZoom(defaults: defaults)
        #expect(relaunched.zoom == 1.5, "clause 1.1: expected 1.5 after relaunch, got \(relaunched.zoom)")
        #expect(relaunched.percentageText() == "150%", "clause 1.1: expected 150%, got \(relaunched.percentageText())")
    }
}

// clear-clause: view-options#1.1
@Test("view-options#1.1: zoom in once and every controller on the same defaults shows 110%")
func zoomSharedByControllers() {
    withSuite { defaults in
        let window = makeZoom(defaults, storing: 1.0)
        let other = Unit.makeZoom(defaults: defaults)
        window.zoomIn()
        #expect(other.zoom == 1.1, "clause 1.1: another window's controller expected 1.1, got \(other.zoom)")
        #expect(Unit.makeZoom(defaults: defaults).zoom == 1.1, "clause 1.1: the guide's controller expected 1.1")
        #expect(other.percentageText() == "110%", "clause 1.1: expected 110%, got \(other.percentageText())")
    }
}

// MARK: - 1.2 Default and invalid stored values

// clear-clause: view-options#1.2
@Test("view-options#1.2: missing is 1.0, -2 is 1.0, 1.37 is 1.37")
func zoomStoredValueExamples() {
    withSuite { defaults in
        #expect(Unit.makeZoom(defaults: defaults).zoom == 1.0, "clause 1.2: missing expected 1.0")
        defaults.set(-2.0, forKey: "ViewZoom")
        #expect(Unit.makeZoom(defaults: defaults).zoom == 1.0, "clause 1.2: -2 expected 1.0, got \(Unit.makeZoom(defaults: defaults).zoom)")
        defaults.set(1.37, forKey: "ViewZoom")
        #expect(Unit.makeZoom(defaults: defaults).zoom == 1.37, "clause 1.2: 1.37 expected 1.37, got \(Unit.makeZoom(defaults: defaults).zoom)")
    }
    #expect(ViewZoomSettings.defaultZoom == 1.0, "clause 1.2: defaultZoom expected 1.0, got \(ViewZoomSettings.defaultZoom)")
}

// clear-clause: view-options#1.2
@Test("view-options#1.2: zero and negative values give 100%, never 0% or a negative size")
func zoomNonPositiveIsDefault() {
    for stored in [0.0, -0.0, -1.0, -0.0001, -2.5, -1000.0, -Double.greatestFiniteMagnitude] {
        withSuite { defaults in
            defaults.set(stored, forKey: "ViewZoom")
            let zoom = Unit.makeZoom(defaults: defaults)
            #expect(zoom.zoom == 1.0, "clause 1.2: stored \(stored) expected 1.0, got \(zoom.zoom)")
            #expect(zoom.percentageText() == "100%", "clause 1.2: stored \(stored) expected 100%, got \(zoom.percentageText())")
        }
    }
}

// clear-clause: view-options#1.2
@Test("view-options#1.2: a small positive stored value is used as it is")
func zoomSmallPositiveUsed() {
    for stored in [0.0001, 0.5, 0.69, 3.5, 10.0] {
        withSuite { defaults in
            defaults.set(stored, forKey: "ViewZoom")
            #expect(Unit.makeZoom(defaults: defaults).zoom == stored, "clause 1.2: stored \(stored) expected as is, got \(Unit.makeZoom(defaults: defaults).zoom)")
        }
    }
}

// clear-clause: view-options#1.2
@Test("view-options#1.2: property: the zoom is the stored value when positive, else 1.0")
func zoomStoredProperty() {
    var rng = AuditSeed.generator(salt: 12)
    for iteration in 0 ..< 200 {
        let stored = Double.random(in: -5 ... 6, using: &rng)
        withSuite { defaults in
            defaults.set(stored, forKey: "ViewZoom")
            let actual = Unit.makeZoom(defaults: defaults).zoom
            let expected = ZoomOracle.zoom(stored: stored)
            #expect(actual == expected, "clause 1.2: iteration \(iteration): stored \(stored) expected \(expected), got \(actual). \(AuditSeed.note)")
        }
    }
}

// clear-clause: view-options#1.2
@Test("view-options#1.2: fuzz: stored values of the wrong type never crash and never give a non-positive zoom")
func zoomWrongTypeFuzz() {
    let values: [Any] = ["", "abc", "-3", "0", "1.5", [1, 2], ["a": 1], Data([1, 2, 3]), true, false, Date(timeIntervalSince1970: 0), Int.min, 0, -7, 42]
    for value in values {
        withSuite { defaults in
            defaults.set(value, forKey: "ViewZoom")
            let zoom = Unit.makeZoom(defaults: defaults)
            #expect(zoom.zoom > 0 && zoom.zoom.isFinite, "clause 1.2: stored \(value) expected a positive zoom, got \(zoom.zoom)")
            #expect(!zoom.percentageText().isEmpty && zoom.percentageText().hasSuffix("%"), "clause 1.4: stored \(value): percentage \(zoom.percentageText())")
            _ = zoom.canZoomIn; _ = zoom.canZoomOut
        }
    }
    for special in [Double.nan, -Double.infinity] {
        withSuite { defaults in
            defaults.set(special, forKey: "ViewZoom")
            let zoom = Unit.makeZoom(defaults: defaults)
            _ = zoom.zoom; _ = zoom.percentageText()
        }
    }
}

// MARK: - 1.3 Levels

// clear-clause: view-options#1.3
@Test("view-options#1.3: the levels are 70, 80, 90, 100, 110, 125, 150, 175, 200, 250 and 300%")
func zoomLevels() {
    #expect(ViewZoomSettings.levels == [0.7, 0.8, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0], "clause 1.3: got \(ViewZoomSettings.levels)")
    #expect(ViewZoomSettings.levels.first == 0.7 && ViewZoomSettings.levels.last == 3.0, "clause 1.3: first/last expected 0.7/3.0")
    #expect(ViewZoomSettings.minimumZoom == 0.7 && ViewZoomSettings.maximumZoom == 3.0, "clause 1.3: min/max expected 0.7/3.0, got \(ViewZoomSettings.minimumZoom)/\(ViewZoomSettings.maximumZoom)")
    #expect(ViewZoomSettings.pinchSnapToActualSize == 0.04, "clause 3.4: snap expected 0.04, got \(ViewZoomSettings.pinchSnapToActualSize)")
    #expect(ViewZoomSettings.baseSourceFontSize == 13.0, "contract: base font size expected 13, got \(ViewZoomSettings.baseSourceFontSize)")
}

// clear-clause: view-options#1.3
@Test("view-options#1.3: property: no sequence of commands goes below 70% or above 300%")
func zoomCommandsStayInRange() {
    var rng = AuditSeed.generator(salt: 13)
    for iteration in 0 ..< 150 {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: ZoomOracle.levels.randomElement(using: &rng)!)
            for step in 0 ..< 40 {
                switch Int.random(in: 0 ..< 5, using: &rng) {
                case 0, 1: zoom.zoomIn()
                case 2, 3: zoom.zoomOut()
                default: zoom.actualSize()
                }
                #expect(zoom.zoom >= 0.7 && zoom.zoom <= 3.0, "clause 1.3: iteration \(iteration) step \(step): zoom \(zoom.zoom) out of 0.7...3.0. \(AuditSeed.note)")
                #expect(ZoomOracle.levels.contains(zoom.zoom), "clause 1.3: iteration \(iteration) step \(step): zoom \(zoom.zoom) is not a level. \(AuditSeed.note)")
            }
        }
    }
}

// MARK: - 1.4 Percentage text

// clear-clause: view-options#1.4
@Test("view-options#1.4: 1.0 is \"100%\", 0.7 \"70%\", 1.125 \"113%\", 1.25 \"125%\"")
func percentageExamples() {
    let cases: [(Double, String)] = [(1.0, "100%"), (0.7, "70%"), (1.125, "113%"), (1.25, "125%")]
    for (value, text) in cases {
        withSuite { defaults in
            let actual = makeZoom(defaults, storing: value).percentageText()
            #expect(actual == text, "clause 1.4: \(value) expected \(text), got \(actual)")
        }
    }
}

// clear-clause: view-options#1.4
@Test("view-options#1.4: rounds to the nearest whole percentage, halves up, never truncates, no decimals")
func percentageRounding() {
    // Exact binary fractions, so the halves are real halves.
    let cases: [(Double, String)] = [
        (0.125, "13%"), (0.375, "38%"), (0.625, "63%"), (2.625, "263%"), (1.0625, "106%"), (1.1875, "119%"),
        (1.126, "113%"), (1.124, "112%"), (0.996, "100%"), (0.994, "99%"), (2.999, "300%"), (0.7049, "70%"), (0.7051, "71%"),
        (3.0, "300%"), (1.37, "137%"), (1.5, "150%"), (1.75, "175%"),
    ]
    for (value, text) in cases {
        withSuite { defaults in
            let actual = makeZoom(defaults, storing: value).percentageText()
            #expect(actual == text, "clause 1.4: \(value) expected \(text), got \(actual)")
            #expect(!actual.contains("."), "clause 1.4: \(value): decimals shown in \(actual)")
        }
    }
}

// clear-clause: view-options#1.4
@Test("view-options#1.4: property: the percentage is the nearest whole number followed by %")
func percentageProperty() {
    var rng = AuditSeed.generator(salt: 14)
    var count = 0
    while count < 300 {
        let thousandths = Int.random(in: 10 ... 5000, using: &rng)
        if thousandths % 10 == 5 { continue }  // avoid exact ties, which floating point can't represent
        count += 1
        let expected = "\((thousandths + 5) / 10)%"
        withSuite { defaults in
            let actual = makeZoom(defaults, storing: Double(thousandths) / 1000).percentageText()
            #expect(actual == expected, "clause 1.4: \(Double(thousandths) / 1000) expected \(expected), got \(actual). \(AuditSeed.note)")
        }
    }
}

// MARK: - 1.5 setZoom

// clear-clause: view-options#1.5
@Test("view-options#1.5: setZoom(1.23) gives zoom 1.23, \"ViewZoom\" 1.23 and \"123%\"")
func setZoomStoresAsGiven() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 1.0)
        zoom.setZoom(1.23)
        #expect(zoom.zoom == 1.23, "clause 1.5: expected zoom 1.23, got \(zoom.zoom)")
        #expect(storedZoom(defaults) == 1.23, "clause 1.5: expected 1.23 stored, got \(String(describing: storedZoom(defaults)))")
        #expect(zoom.percentageText() == "123%", "clause 1.5: expected 123%, got \(zoom.percentageText())")
        #expect(Unit.makeZoom(defaults: defaults).zoom == 1.23, "clause 1.1: another controller expected 1.23")
    }
}

// clear-clause: view-options#1.5
@Test("view-options#1.5: setZoom clamps: 5 to 3.0, 0.5 to 0.7, 0 to 0.7, -1 to 0.7, infinity to 3.0")
func setZoomClampExamples() {
    for (given, expected) in [(5.0, 3.0), (0.5, 0.7), (0.0, 0.7), (-1.0, 0.7), (Double.infinity, 3.0), (-Double.infinity, 0.7)] {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: 1.0)
            zoom.setZoom(given)
            #expect(zoom.zoom == expected, "clause 1.5: setZoom(\(given)) expected \(expected), got \(zoom.zoom)")
            #expect(storedZoom(defaults) == expected, "clause 1.5: setZoom(\(given)) expected \(expected) stored, got \(String(describing: storedZoom(defaults)))")
        }
    }
}

// clear-clause: view-options#1.5
@Test("view-options#1.5: setZoom(0.7) gives 0.7 and setZoom(3.0) gives 3.0, exactly at the limits")
func setZoomAtLimits() {
    for value in [0.7, 3.0] {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: 1.0)
            zoom.setZoom(value)
            #expect(zoom.zoom == value, "clause 1.5: setZoom(\(value)) expected \(value), got \(zoom.zoom)")
            #expect(storedZoom(defaults) == value, "clause 1.5: setZoom(\(value)) expected \(value) stored, got \(String(describing: storedZoom(defaults)))")
        }
    }
}

// clear-clause: view-options#1.5
@Test("view-options#1.5: setZoom(.nan) leaves the zoom (1.5) and the stored value unchanged")
func setZoomNaNUnchanged() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 1.5)
        zoom.setZoom(.nan)
        #expect(zoom.zoom == 1.5, "clause 1.5: expected 1.5 after setZoom(.nan), got \(zoom.zoom)")
        #expect(storedZoom(defaults) == 1.5, "clause 1.5: expected 1.5 stored, got \(String(describing: storedZoom(defaults)))")
    }
    withSuite { defaults in
        let zoom = makeZoom(defaults)
        zoom.setZoom(.nan)
        #expect(zoom.zoom == 1.0, "clause 1.5: expected 1.0 with nothing stored, got \(zoom.zoom)")
        #expect(defaults.object(forKey: "ViewZoom") == nil, "clause 1.5: expected nothing stored after setZoom(.nan), got \(String(describing: defaults.object(forKey: "ViewZoom")))")
    }
}

// clear-clause: view-options#1.5
@Test("view-options#1.5: setZoom(1.13) then Zoom In gives 1.25 (stepping from the stored value)")
func setZoomThenZoomIn() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 1.0)
        zoom.setZoom(1.13)
        #expect(zoom.zoom == 1.13, "clause 1.5: expected 1.13 (not moved to a level), got \(zoom.zoom)")
        zoom.zoomIn()
        #expect(zoom.zoom == 1.25, "clause 1.5: expected 1.25 after Zoom In, got \(zoom.zoom)")
    }
}

// clear-clause: view-options#1.5
@Test("view-options#1.5: setZoom notifies observers of zoom, canZoomIn and percentageText")
func setZoomIsObservable() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 1.0)
        #expect(observationFires(read: { _ = zoom.zoom }, change: { zoom.setZoom(1.23) }), "clause 1.5: observers of zoom must be notified by setZoom")
        #expect(observationFires(read: { _ = zoom.percentageText() }, change: { zoom.setZoom(1.5) }), "clause 1.5: observers of percentageText() must be notified by setZoom")
        #expect(observationFires(read: { _ = zoom.canZoomIn }, change: { zoom.setZoom(3.0) }), "clause 1.5: observers of canZoomIn must be notified by setZoom")
    }
}

// clear-clause: view-options#1.5
@Test("view-options#1.5: property: setZoom stores the value as given within 0.7...3.0, clamps outside, never rounds or snaps")
func setZoomProperty() {
    var rng = AuditSeed.generator(salt: 15)
    for iteration in 0 ..< 300 {
        let given = Double.random(in: -2 ... 6, using: &rng)
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: ZoomOracle.levels.randomElement(using: &rng)!)
            zoom.setZoom(given)
            let expected = min(max(given, 0.7), 3.0)
            #expect(zoom.zoom == expected, "clause 1.5: iteration \(iteration): setZoom(\(given)) expected \(expected), got \(zoom.zoom). \(AuditSeed.note)")
            #expect(storedZoom(defaults) == expected, "clause 1.5: iteration \(iteration): setZoom(\(given)) expected \(expected) stored, got \(String(describing: storedZoom(defaults))). \(AuditSeed.note)")
            #expect(zoom.percentageText() == ZoomOracle.percentage(expected), "clause 1.5: iteration \(iteration): expected \(ZoomOracle.percentage(expected)), got \(zoom.percentageText()). \(AuditSeed.note)")
        }
    }
}

// MARK: - 2.1 Zoom In

// clear-clause: view-options#2.1
@Test("view-options#2.1: 1.0 to 1.1, 1.13 to 1.25, 2.5 to 3.0, 3.0 to 3.0")
func zoomInExamples() {
    for (from, to) in [(1.0, 1.1), (1.13, 1.25), (2.5, 3.0), (3.0, 3.0)] {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: from)
            zoom.zoomIn()
            #expect(zoom.zoom == to, "clause 2.1: \(from) expected \(to), got \(zoom.zoom)")
            #expect(storedZoom(defaults) == to, "clause 2.1: \(from) expected \(to) stored, got \(String(describing: storedZoom(defaults)))")
        }
    }
}

// clear-clause: view-options#2.1
@Test("view-options#2.1: the next level must be more than 0.001 above; below 70% goes to 70%; above 300% goes to 300%")
func zoomInBoundaries() {
    let cases: [(Double, Double)] = [
        (1.0985, 1.1), (1.0995, 1.25), (1.1, 1.25), (1.1005, 1.25), (0.5, 0.7), (0.0001, 0.7), (0.6995, 0.8), (0.6985, 0.7),
        (0.7, 0.8), (0.6, 0.7), (2.9985, 3.0), (2.9995, 3.0), (3.5, 3.0), (10.0, 3.0), (2.4985, 2.5), (2.4995, 3.0),
    ]
    for (from, to) in cases {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: from)
            zoom.zoomIn()
            #expect(zoom.zoom == to, "clause 2.1: \(from) expected \(to), got \(zoom.zoom)")
        }
    }
}

// clear-clause: view-options#2.1
@Test("view-options#2.1: stepping up from 70% visits every level, none skipped, and stops at 300%")
func zoomInWalk() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 0.7)
        var visited = [zoom.zoom]
        for _ in 0 ..< 15 {
            zoom.zoomIn()
            if visited.last != zoom.zoom { visited.append(zoom.zoom) }
        }
        #expect(visited == ZoomOracle.levels, "clause 2.1: expected \(ZoomOracle.levels), got \(visited)")
        #expect(zoom.zoom == 3.0, "clause 2.1: expected to stop at 3.0, got \(zoom.zoom)")
    }
}

// clear-clause: view-options#2.1, view-options#2.2, view-options#2.4
@Test("view-options#2.1: property: Zoom In, Zoom Out and the limits agree with the reference for any stored zoom")
func zoomStepProperty() {
    var rng = AuditSeed.generator(salt: 21)
    for iteration in 0 ..< 300 {
        // Half-way between 0.0001 steps, so no value sits on a 0.001 threshold.
        let start = (Double(Int.random(in: 100 ... 40000, using: &rng)) + 0.5) / 10000
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: start)
            #expect(zoom.canZoomIn == ZoomOracle.canZoomIn(start), "clause 2.4: iteration \(iteration): \(start) canZoomIn expected \(ZoomOracle.canZoomIn(start)). \(AuditSeed.note)")
            #expect(zoom.canZoomOut == ZoomOracle.canZoomOut(start), "clause 2.4: iteration \(iteration): \(start) canZoomOut expected \(ZoomOracle.canZoomOut(start)). \(AuditSeed.note)")
            zoom.zoomIn()
            #expect(zoom.zoom == ZoomOracle.zoomIn(start), "clause 2.1: iteration \(iteration): \(start) expected \(ZoomOracle.zoomIn(start)), got \(zoom.zoom). \(AuditSeed.note)")
        }
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: start)
            zoom.zoomOut()
            #expect(zoom.zoom == ZoomOracle.zoomOut(start), "clause 2.2: iteration \(iteration): \(start) expected \(ZoomOracle.zoomOut(start)), got \(zoom.zoom). \(AuditSeed.note)")
        }
    }
}

// MARK: - 2.2 Zoom Out

// clear-clause: view-options#2.2
@Test("view-options#2.2: 1.0 to 0.9, 1.13 to 1.1, 0.8 to 0.7, 0.7 to 0.7")
func zoomOutExamples() {
    for (from, to) in [(1.0, 0.9), (1.13, 1.1), (0.8, 0.7), (0.7, 0.7)] {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: from)
            zoom.zoomOut()
            #expect(zoom.zoom == to, "clause 2.2: \(from) expected \(to), got \(zoom.zoom)")
            #expect(storedZoom(defaults) == to, "clause 2.2: \(from) expected \(to) stored, got \(String(describing: storedZoom(defaults)))")
        }
    }
}

// clear-clause: view-options#2.2
@Test("view-options#2.2: the next level must be more than 0.001 below; at or below 70% goes to 70%")
func zoomOutBoundaries() {
    let cases: [(Double, Double)] = [
        (1.1015, 1.1), (1.1005, 1.0), (1.1, 1.0), (0.7015, 0.7), (0.7005, 0.7), (0.5, 0.7), (0.0001, 0.7), (3.0, 2.5),
        (3.5, 3.0), (10.0, 3.0), (3.0005, 2.5), (3.0015, 3.0), (0.8, 0.7), (0.8015, 0.8),
    ]
    for (from, to) in cases {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: from)
            zoom.zoomOut()
            #expect(zoom.zoom == to, "clause 2.2: \(from) expected \(to), got \(zoom.zoom)")
        }
    }
}

// clear-clause: view-options#2.2
@Test("view-options#2.2: stepping down from 300% visits every level, none skipped, and stops at 70%")
func zoomOutWalk() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 3.0)
        var visited = [zoom.zoom]
        for _ in 0 ..< 15 {
            zoom.zoomOut()
            if visited.last != zoom.zoom { visited.append(zoom.zoom) }
        }
        #expect(visited == ZoomOracle.levels.reversed(), "clause 2.2: expected \(ZoomOracle.levels.reversed()), got \(visited)")
        #expect(zoom.zoom == 0.7, "clause 2.2: expected to stop at 0.7, got \(zoom.zoom)")
    }
}

// MARK: - 2.3 Actual Size

// clear-clause: view-options#2.3
@Test("view-options#2.3: Actual Size sets exactly 100% from anywhere")
func actualSizeExamples() {
    for from in [2.5, 1.0, 0.999, 1.001, 0.7, 3.0, 1.37, 0.0001, 7.0] {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: from)
            zoom.actualSize()
            #expect(zoom.zoom == 1.0, "clause 2.3: \(from) expected exactly 1.0, got \(zoom.zoom)")
            #expect(storedZoom(defaults) == 1.0, "clause 2.3: \(from) expected exactly 1.0 stored, got \(String(describing: storedZoom(defaults)))")
        }
    }
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: -2)
        zoom.actualSize()
        #expect(zoom.zoom == 1.0, "clause 2.3: from an invalid stored value expected 1.0, got \(zoom.zoom)")
    }
}

// MARK: - 2.4 Limits

// clear-clause: view-options#2.4
@Test("view-options#2.4: 3.0: can't zoom in, can zoom out; 0.7: can zoom in, can't zoom out")
func canZoomExamples() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 3.0)
        #expect(!zoom.canZoomIn && zoom.canZoomOut, "clause 2.4: at 3.0 expected in false / out true, got \(zoom.canZoomIn) / \(zoom.canZoomOut)")
        let low = makeZoom(defaults, storing: 0.7)
        #expect(low.canZoomIn && !low.canZoomOut, "clause 2.4: at 0.7 expected in true / out false, got \(low.canZoomIn) / \(low.canZoomOut)")
        let middle = makeZoom(defaults, storing: 1.0)
        #expect(middle.canZoomIn && middle.canZoomOut, "clause 2.4: at 1.0 expected both true")
    }
}

// clear-clause: view-options#2.4
@Test("view-options#2.4: within 0.001 of a limit counts as at the limit (2.9995 can't zoom in)")
func canZoomThresholds() {
    for (value, canIn, canOut) in [
        (2.9995, false, true), (2.9985, true, true), (2.998, true, true), (3.5, false, true), (0.7005, true, false),
        (0.7015, true, true), (0.702, true, true), (0.5, true, false), (0.69, true, false),
    ] {
        withSuite { defaults in
            let zoom = makeZoom(defaults, storing: value)
            #expect(zoom.canZoomIn == canIn, "clause 2.4: \(value) canZoomIn expected \(canIn), got \(zoom.canZoomIn)")
            #expect(zoom.canZoomOut == canOut, "clause 2.4: \(value) canZoomOut expected \(canOut), got \(zoom.canZoomOut)")
        }
    }
}

// MARK: - 2.5 View menu

// clear-clause: view-options#2.5
@Test("view-options#2.5: the View menu's zoom commands are Zoom In (⌘+), Zoom Out (⌘−), Actual Size (⌘0), in that order")
func zoomCommandList() {
    #expect(ZoomCommand.allCases == [.zoomIn, .zoomOut, .actualSize], "clause 2.5: order, got \(ZoomCommand.allCases)")
    #expect(ZoomCommand.allCases.map(\.title) == ["Zoom In", "Zoom Out", "Actual Size"], "clause 2.5: titles, got \(ZoomCommand.allCases.map(\.title))")
    #expect(ZoomCommand.allCases.map(\.keyEquivalent) == ["+", "-", "0"], "clause 2.5: keys, got \(ZoomCommand.allCases.map(\.keyEquivalent))")
}

// clear-clause: view-options#2.5
@Test("view-options#2.5: Zoom In's alternate key is \"=\"; Zoom Out and Actual Size have none (nil)")
func zoomAlternateKeys() {
    #expect(ZoomCommand.zoomIn.keyEquivalent == "+", "clause 2.5: Zoom In key expected +, got \(ZoomCommand.zoomIn.keyEquivalent)")
    #expect(ZoomCommand.zoomIn.alternateKeyEquivalent == "=", "clause 2.5: Zoom In alternate expected =, got \(String(describing: ZoomCommand.zoomIn.alternateKeyEquivalent))")
    #expect(ZoomCommand.zoomOut.alternateKeyEquivalent == nil, "clause 2.5: Zoom Out alternate expected nil, got \(String(describing: ZoomCommand.zoomOut.alternateKeyEquivalent))")
    #expect(ZoomCommand.actualSize.alternateKeyEquivalent == nil, "clause 2.5: Actual Size alternate expected nil, got \(String(describing: ZoomCommand.actualSize.alternateKeyEquivalent))")
    #expect(ZoomCommand.allCases.count == 3, "clause 2.5: expected no second Zoom In item, got \(ZoomCommand.allCases)")
}

// clear-clause: view-options#2.5
@Test("view-options#2.5: ⌘= performs Zoom In: at 100% to 110%, at 300% still 300%; ⌘= is never Zoom Out or Actual Size", .disabled("BACKLOG: needs a UI scenario test"))
func commandEqualsZoomsIn() {
    // The key handling is in the View menu (AnyView from makeZoomMenuItems), so it can only be seen in the running
    // app. Scenario: at 100%, ⌘= -> 110%, then ⌘+ -> 125%; at 300% ⌘= -> still 300%, no error; the View menu has
    // exactly one Zoom In item (⌘+) and ⌘= does nothing else. The contract names the key
    // (ZoomCommand.alternateKeyEquivalent, tested above); the stepping is Zoom In (2.1).
}

// clear-clause: view-options#2.5
@Test("view-options#2.5: at 300%, Zoom In leaves the zoom at 300%; at 70% Zoom Out leaves it at 70%; no error")
func commandsAtLimitsStay() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 3.0)
        for _ in 0 ..< 3 { zoom.zoomIn() }
        #expect(zoom.zoom == 3.0, "clause 2.5: at 300% expected 3.0 after Zoom In, got \(zoom.zoom)")
        let low = makeZoom(defaults, storing: 0.7)
        for _ in 0 ..< 3 { low.zoomOut() }
        #expect(low.zoom == 0.7, "clause 2.5: at 70% expected 0.7 after Zoom Out, got \(low.zoom)")
    }
}

// clear-clause: view-options#2.5
@Test("view-options#2.5: the View menu's zoom items come first among the View items and are always enabled, without a document window", .disabled("BACKLOG: needs a UI scenario test"))
func viewMenuZoomItems() {
    // makeZoomMenuItems(zoom:) returns an AnyView, so position (first among the app's View items), the ⌘ key
    // equivalents and "always enabled" (even at a limit, even with no document window open) can only be seen in the
    // running app. Scenario: quit all windows but the guide; View ▸ Zoom In works; at 300% ⌘+ is still enabled and does nothing.
}

// MARK: - 2.6 Toolbar buttons

// clear-clause: view-options#2.6
@Test("view-options#2.6: a view reading the zoom is told when it changes, so the help tags are never stale")
func zoomIsObservable() {
    withSuite { defaults in
        let zoom = makeZoom(defaults, storing: 1.0)
        #expect(observationFires(read: { _ = zoom.zoom }, change: { zoom.zoomIn() }), "clause 2.6: observers of zoom must be notified by Zoom In")
        #expect(observationFires(read: { _ = zoom.zoom }, change: { zoom.zoomOut() }), "clause 2.6: observers of zoom must be notified by Zoom Out")
        zoom.zoomIn()
        #expect(observationFires(read: { _ = zoom.zoom }, change: { zoom.actualSize() }), "clause 2.6: observers of zoom must be notified by Actual Size")
        #expect(observationFires(read: { _ = zoom.canZoomIn }, change: { zoom.zoomIn() }), "clause 2.6: observers of canZoomIn must be notified")
        #expect(observationFires(read: { _ = zoom.percentageText() }, change: { zoom.zoomIn() }), "clause 2.6: observers of percentageText() must be notified")
    }
}

// clear-clause: view-options#2.6
@Test("view-options#2.6: the toolbar's Zoom Out then Zoom In buttons, symbols, help tags and disabled limits", .disabled("BACKLOG: needs a UI scenario test"))
func toolbarButtons() {
    // makeZoomButtons(zoom:) returns an AnyView and the help tag strings ("Zoom In (⌘+) — currently 125%") are
    // not exposed by the contract (contract gap). Scenario: at 125% Zoom In's help tag reads
    // "Zoom In (⌘+) — currently 125%" and Zoom Out's "Zoom Out (⌘−) — currently 125%"; at 70% Zoom Out is
    // disabled and Zoom In enabled; the buttons are textformat.size.smaller then textformat.size.larger.
    // The values driving it (canZoomIn / canZoomOut, percentageText) are tested under 2.4 and 1.4.
}
