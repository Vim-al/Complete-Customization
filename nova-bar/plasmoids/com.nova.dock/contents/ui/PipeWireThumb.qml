import QtQuick
import org.kde.pipewire as PipeWire
import org.kde.taskmanager as TaskManager

// Kept in its own file and loaded through a Loader so a missing PipeWire stack degrades gracefully.
PipeWire.PipeWireSourceItem {
    id: source

    property var winId
    readonly property bool hasThumbnail: source.ready

    nodeId: request.nodeId

    TaskManager.ScreencastingRequest {
        id: request
        uuid: source.winId ? String(source.winId) : ""
    }
}
