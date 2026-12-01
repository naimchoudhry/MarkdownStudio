import Foundation

/// Slow reference for the display path and the fitted title (clauses 1.1 and 2.1), written from the spec.
enum PathOracle {
    static func displayPath(_ path: String, home: String) -> String {
        path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    /// The longest of: the whole display path; "…/" and as many whole trailing names as fit; the file name alone.
    /// The trailing names never include the leading "~" or "/".
    static func fittingTitle(_ path: String, width: Double, home: String, measure: (String) -> Double) -> String {
        let whole = displayPath(path, home: home)
        if measure(whole) <= width { return whole }
        var names = whole.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        if whole.hasPrefix("~/"), names.first == "~" { names.removeFirst() }
        for count in stride(from: names.count, through: 1, by: -1) {
            let candidate = "…/" + names.suffix(count).joined(separator: "/")
            if measure(candidate) <= width { return candidate }
        }
        return names.last ?? whole
    }
}
