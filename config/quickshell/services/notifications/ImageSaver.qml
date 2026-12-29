import Quickshell
import Quickshell.Wayland
import QtQuick

// Saves images to files, for the notifications (Notif.setImage): QML has only a canvas for that, which needs a window.
// An invisible one, always the same: in a new one, what's drawn in the first moments is blank.
// (Not Item.grabToImage, in a window per image: some were saved blank, and it could crash the shell)
PanelWindow {
    id: root

    implicitWidth: 1
    implicitHeight: 1
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "qs-notif-image"

    // the picture's middle, as a square of 128px, the size cards decode at. False when nothing was drawn: the window
    // isn't ready yet, or there's nothing to see in the picture
    function save(picture: Image, path: string): bool {
        const ctx = canvas.available ? canvas.getContext("2d") : null;
        const w = picture.implicitWidth;
        const h = picture.implicitHeight;
        const side = Math.min(w, h);
        if (!ctx || side <= 0)
            return false;
        const size = canvas.width;
        ctx.clearRect(0, 0, size, size);
        // all of it, what's past the square falling outside: a part of it would be asked for in its own pixels, which
        // aren't implicitWidth's on a scaled screen
        const dw = w / side * size;
        const dh = h / side * size;
        ctx.drawImage(picture, (size - dw) / 2, (size - dh) / 2, dw, dh);
        const drawn = ctx.getImageData(0, 0, size, size).data;
        for (let i = 3; i < drawn.length; i += 4) {
            if (drawn[i] > 0)
                return canvas.save(path);
        }
        return false;
    }

    Canvas {
        id: canvas
        width: 128
        height: 128
        opacity: 0
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
    }
}
