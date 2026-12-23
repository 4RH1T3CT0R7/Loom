public enum LoomGlassPressTarget {
    public static func isInteractive(_ e: Element) -> Bool {
        guard case let .record(backdrop) = e.style.backdrop, backdrop["material"]?.text == "glass" else { return false }
        return backdrop["interactive"]?.isTruthy == true
    }

    public static func glass(answering e: Element) -> Element? {
        var next: Element? = e
        while let x = next {
            if isInteractive(x) { return x }
            next = x.parent
        }
        return ancestorPressed(e)
    }

    public static func glass(movedBy e: Element) -> Element? {
        guard !e.style.disabled, let glass = glass(answering: e), !glass.style.disabled else { return nil }
        return glass
    }

    private static func ancestorPressed(_ e: Element) -> Element? {
        for child in e.children {
            if isInteractive(child), case let .record(backdrop) = child.style.backdrop, backdrop["ancestorPress"]?.isTruthy == true { return child }
            if child.kind.isTransparent, let found = ancestorPressed(child) { return found }
        }
        return nil
    }
}
