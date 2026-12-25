import SwiftUI
import WidgetKit

@main
struct LingDongLyricsWidgetBundle: WidgetBundle {
    var body: some Widget {
        VinylLyricsWidget()
        LyricsLiveActivity()
    }
}
