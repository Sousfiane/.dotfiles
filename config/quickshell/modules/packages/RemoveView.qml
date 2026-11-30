import QtQuick
import qs.config
import qs.services.software
import qs.components.ui

// Remove: the packages installed on purpose, filtered as you type, and removed with what only they needed
// (yay -Rns) in a floating terminal, where pacman asks before doing it. A package one of the dotfiles' lists
// names says which: removing it here doesn't take it off the list.
// Shown in its own panel and as a page of the hub's settings.
PackageView {
    id: view

    Component.onCompleted: Packages.refresh()

    property string filter: ""

    icon: Icons.packageRemove
    title: "Remove"
    subtitle: Packages.loading && Packages.installed.length === 0 ? "reading…" : Fmt.plural(Packages.installed.length, "package") + " installed on purpose"
    placeholder: "Installed packages..."
    emptyText: Packages.loading ? "" : "No installed package matches"
    hint: "Enter remove (in a terminal, which asks first) • ↑ ↓ select • Esc close"

    packages: {
        const q = filter.trim().toLowerCase();
        return q ? Packages.installed.filter(p => p.name.includes(q)) : Packages.installed;
    }
    tagsOf: p => [
            ...(p.list ? [
                    {
                        text: p.list,
                        color: Theme.iris
                    }
                ] : []),
            ...(p.aur ? [
                    {
                        text: "aur",
                        color: Theme.gold
                    }
                ] : [])
        ]

    onSearched: text => view.filter = text
    onPicked: pkg => Packages.remove(pkg)
}
