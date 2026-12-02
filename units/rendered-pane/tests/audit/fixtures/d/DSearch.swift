import Foundation
import FindReplaceContract

func dSearch(_ query: String, regex: Bool = false, matchCase: Bool = false, mode: FindMode = .contains) -> FindSearch {
    FindSearch(query: query, isRegex: regex, matchCase: matchCase, mode: mode)
}
