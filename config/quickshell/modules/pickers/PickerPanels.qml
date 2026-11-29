import Quickshell
import qs.components.panel

// Each picker's own panel.
Variants {
    model: Pickers.all

    DropdownPanel {
        required property var modelData

        name: modelData.id
        edge: "center"
        cardWidth: modelData.size[0]
        cardHeight: modelData.size[1]
        padding: modelData.padding ?? 16
        autoFocus: modelData.takesKeys ?? false     // a search box takes the focus itself
        content: modelData.view
    }
}
