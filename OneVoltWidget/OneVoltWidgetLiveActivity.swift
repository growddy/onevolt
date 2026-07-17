//
//  OneVoltWidgetLiveActivity.swift
//  OneVoltWidget
//
//  Created by Edward Jiang on 7/15/26.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct OneVoltWidgetAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var emoji: String
    }

    // Fixed non-changing properties about your activity go here!
    var name: String
}

struct OneVoltWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OneVoltWidgetAttributes.self) { context in
            // Lock screen/banner UI goes here
            VStack {
                Text("Hello \(context.state.emoji)")
            }
            .activityBackgroundTint(Color.cyan)
            .activitySystemActionForegroundColor(Color.black)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI goes here.  Compose the expanded UI through
                // various regions, like leading/trailing/center/bottom
                DynamicIslandExpandedRegion(.leading) {
                    Text("Leading")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Trailing")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Bottom \(context.state.emoji)")
                    // more content
                }
            } compactLeading: {
                Text("L")
            } compactTrailing: {
                Text("T \(context.state.emoji)")
            } minimal: {
                Text(context.state.emoji)
            }
            .widgetURL(URL(string: "http://www.apple.com"))
            .keylineTint(Color.red)
        }
    }
}

extension OneVoltWidgetAttributes {
    fileprivate static var preview: OneVoltWidgetAttributes {
        OneVoltWidgetAttributes(name: "World")
    }
}

extension OneVoltWidgetAttributes.ContentState {
    fileprivate static var smiley: OneVoltWidgetAttributes.ContentState {
        OneVoltWidgetAttributes.ContentState(emoji: "😀")
     }
     
     fileprivate static var starEyes: OneVoltWidgetAttributes.ContentState {
         OneVoltWidgetAttributes.ContentState(emoji: "🤩")
     }
}

#Preview("Notification", as: .content, using: OneVoltWidgetAttributes.preview) {
   OneVoltWidgetLiveActivity()
} contentStates: {
    OneVoltWidgetAttributes.ContentState.smiley
    OneVoltWidgetAttributes.ContentState.starEyes
}
