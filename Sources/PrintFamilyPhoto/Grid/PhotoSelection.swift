/// Select mode state of the grid: plain logic, no UI.
struct PhotoSelection: Equatable {
    private(set) var isSelecting = false
    /// Selected asset identifiers, in the order they were picked.
    private(set) var ids: [String] = []

    var count: Int { ids.count }
    var canPrint: Bool { !ids.isEmpty }

    var title: String {
        guard isSelecting else { return "Photos" }
        switch ids.count {
        case 0: return "Select Items"
        case 1: return "1 Photo Selected"
        default: return "\(ids.count) Photos Selected"
        }
    }

    mutating func beginSelecting() { isSelecting = true }

    /// Leaves Select mode and clears the selection.
    mutating func cancel() {
        isSelecting = false
        ids = []
    }

    mutating func toggle(_ id: String) {
        if let index = ids.firstIndex(of: id) {
            ids.remove(at: index)
        } else {
            ids.append(id)
        }
    }

    func isSelected(_ id: String) -> Bool { ids.contains(id) }
}
