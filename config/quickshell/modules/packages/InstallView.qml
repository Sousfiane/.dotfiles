import QtQuick
import qs.config
import qs.services
import qs.components.ui

// Install: search the official repos and the AUR, and install the chosen package with yay in a floating
// terminal (where sudo, the AUR's build files and pacman's questions are answered).
// Shown in its own panel and as the hub's tab (the package installer).
PackageView {
    readonly property bool tooShort: Packages.query.trim().length < 2

    icon: Icons.packageInstall
    title: "Install"
    subtitle: Packages.searching ? "searching…" : tooShort ? "official repositories and the AUR" : Fmt.plural(Packages.results.length, "package")
    placeholder: "Packages..."
    emptyText: tooShort ? "Type at least two letters" : Packages.searching ? "Searching…" : "No package matches"
    hint: "Enter install (in a terminal) • ↑ ↓ select • Esc close"

    query: Packages.query
    packages: Packages.results
    tagsOf: p => [
            {
                text: p.repo,
                color: p.repo === "aur" ? Theme.gold : Theme.foam
            },
            ...(p.installed ? [
                    {
                        text: "installed",
                        color: Theme.pine
                    }
                ] : [])
        ]

    onSearched: text => Packages.query = text
    onPicked: pkg => Packages.install(pkg)
}
