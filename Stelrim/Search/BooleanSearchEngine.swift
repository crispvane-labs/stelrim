import Foundation

/// Tockslip / Sheafmark-aligned Boolean and operator search AST.
public indirect enum BooleanQueryNode: Equatable, Sendable {
    case and(BooleanQueryNode, BooleanQueryNode)
    case or(BooleanQueryNode, BooleanQueryNode)
    case not(BooleanQueryNode)
    case term(String)
    case prefix(String)
    case phrase(String)
    case field(key: String, value: String)
}

private enum SearchToken: Equatable {
    case and
    case or
    case not
    case lParen
    case rParen
    case phrase(String)
    case word(String)
}

public enum BooleanSearchEngine {
    public static func parse(_ query: String) -> BooleanQueryNode? {
        let tokens = tokenize(query)
        guard !tokens.isEmpty else { return nil }
        var index = 0
        return parseOr(tokens: tokens, index: &index)
    }

    public static func filter(_ items: [ShortsLibraryItem], query: String) -> [ShortsLibraryItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return items }
        guard let ast = parse(trimmed) else { return items }
        return items.filter { evaluate(node: ast, against: $0) }
    }

    public static func evaluate(node: BooleanQueryNode, against item: ShortsLibraryItem) -> Bool {
        switch node {
        case .and(let lhs, let rhs):
            return evaluate(node: lhs, against: item) && evaluate(node: rhs, against: item)
        case .or(let lhs, let rhs):
            return evaluate(node: lhs, against: item) || evaluate(node: rhs, against: item)
        case .not(let inner):
            return !evaluate(node: inner, against: item)
        case .phrase(let phrase):
            return item.searchableTextLowercased.contains(phrase.lowercased())
        case .term(let term):
            return item.searchableTextLowercased.contains(term.lowercased())
        case .prefix(let prefix):
            let lowerPrefix = prefix.lowercased()
            guard !lowerPrefix.isEmpty else { return true }
            let words = item.searchableTextLowercased.components(separatedBy: CharacterSet.alphanumerics.inverted)
            return words.contains { $0.hasPrefix(lowerPrefix) }
        case .field(let key, let value):
            let lowerKey = key.lowercased()
            let lowerVal = value.lowercased()
            switch lowerKey {
            case "lang", "language":
                return item.languageCode.lowercased() == lowerVal
            case "res", "resolution":
                return item.resolution.lowercased() == lowerVal
            case "fps":
                return String(item.fps) == lowerVal
            case "codec":
                return item.codec.lowercased().replacingOccurrences(of: ".", with: "") == lowerVal.replacingOccurrences(of: ".", with: "")
            case "theme":
                return (item.captionTheme ?? "").lowercased() == lowerVal
            case "date":
                return item.createdDateISO.lowercased().hasPrefix(lowerVal)
            default:
                return item.searchableTextLowercased.contains("\(lowerKey):\(lowerVal)")
            }
        }
    }

    // MARK: - Tokenizer

    private static func tokenize(_ input: String) -> [SearchToken] {
        var tokens: [SearchToken] = []
        let chars = Array(input)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if ch.isWhitespace {
                i += 1
                continue
            }
            if ch == "(" {
                tokens.append(.lParen)
                i += 1
                continue
            }
            if ch == ")" {
                tokens.append(.rParen)
                i += 1
                continue
            }
            if ch == "\"" {
                i += 1
                var buffer = ""
                while i < chars.count && chars[i] != "\"" {
                    buffer.append(chars[i])
                    i += 1
                }
                if i < chars.count && chars[i] == "\"" {
                    i += 1
                }
                let cleaned = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty {
                    tokens.append(.phrase(cleaned))
                }
                continue
            }

            var buffer = ""
            while i < chars.count && !chars[i].isWhitespace && chars[i] != "(" && chars[i] != ")" && chars[i] != "\"" {
                buffer.append(chars[i])
                i += 1
            }

            switch buffer {
            case "AND":
                tokens.append(.and)
            case "OR":
                tokens.append(.or)
            case "NOT":
                tokens.append(.not)
            default:
                if buffer.hasPrefix("-") && buffer.count > 1 {
                    tokens.append(.not)
                    tokens.append(.word(String(buffer.dropFirst())))
                } else if !buffer.isEmpty && buffer != "-" {
                    tokens.append(.word(buffer))
                }
            }
        }

        return tokens
    }

    // MARK: - Recursive Descent Parser (Precedence: NOT > AND > OR)

    private static func parseOr(tokens: [SearchToken], index: inout Int) -> BooleanQueryNode? {
        guard var left = parseAnd(tokens: tokens, index: &index) else { return nil }
        while index < tokens.count, tokens[index] == .or {
            index += 1
            if let right = parseAnd(tokens: tokens, index: &index) {
                left = .or(left, right)
            }
        }
        return left
    }

    private static func parseAnd(tokens: [SearchToken], index: inout Int) -> BooleanQueryNode? {
        guard var left = parseNot(tokens: tokens, index: &index) else { return nil }
        while index < tokens.count {
            if tokens[index] == .and {
                index += 1
                if let right = parseNot(tokens: tokens, index: &index) {
                    left = .and(left, right)
                }
            } else if tokens[index] != .or && tokens[index] != .rParen {
                // Implicit AND between adjacent terms/groups
                if let right = parseNot(tokens: tokens, index: &index) {
                    left = .and(left, right)
                } else {
                    break
                }
            } else {
                break
            }
        }
        return left
    }

    private static func parseNot(tokens: [SearchToken], index: inout Int) -> BooleanQueryNode? {
        if index < tokens.count, tokens[index] == .not {
            index += 1
            if let inner = parseNot(tokens: tokens, index: &index) {
                return .not(inner)
            }
            return nil
        }
        return parsePrimary(tokens: tokens, index: &index)
    }

    private static func parsePrimary(tokens: [SearchToken], index: inout Int) -> BooleanQueryNode? {
        guard index < tokens.count else { return nil }
        switch tokens[index] {
        case .lParen:
            index += 1
            let inner = parseOr(tokens: tokens, index: &index)
            if index < tokens.count, tokens[index] == .rParen {
                index += 1
            }
            return inner
        case .phrase(let text):
            index += 1
            return .phrase(text)
        case .word(let raw):
            index += 1
            if let colonIndex = raw.firstIndex(of: ":"),
               colonIndex != raw.startIndex,
               raw.index(after: colonIndex) < raw.endIndex {
                let key = String(raw[..<colonIndex])
                let value = String(raw[raw.index(after: colonIndex)...])
                return .field(key: key, value: value)
            }
            if raw.hasSuffix("*") && raw.count > 1 {
                return .prefix(String(raw.dropLast()))
            }
            return .term(raw)
        case .rParen, .and, .or, .not:
            index += 1
            return parsePrimary(tokens: tokens, index: &index)
        }
    }
}
