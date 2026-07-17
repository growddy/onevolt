//
//  OneVoltWidgetBundle.swift
//  OneVoltWidget
//
//  Created by Edward Jiang on 7/15/26.
//

import WidgetKit
import SwiftUI

@main
struct OneVoltWidgetBundle: WidgetBundle {
    var body: some Widget {
        OneVoltWidget()
        OneVoltWidgetControl()
        OneVoltWidgetLiveActivity()
    }
}
