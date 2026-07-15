//
//  BatteryIndicatorBundle.swift
//  BatteryIndicator
//
//  Created by Edward Jiang on 7/15/26.
//

import WidgetKit
import SwiftUI

@main
struct BatteryIndicatorBundle: WidgetBundle {
    var body: some Widget {
        BatteryIndicator()
        BatteryIndicatorControl()
        BatteryIndicatorLiveActivity()
    }
}
