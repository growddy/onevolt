//
//  ContentView.swift
//  OneVolt
//
//  Created by Edward Jiang on 7/9/26.
//

import SwiftUI

struct ContentView: View {
    
    @AppStorage("streak") var streak = 0
    
    var body: some View {
        VStack {
            
            Text(String(streak))
            
            Button(action: {
                streak += 1
            }, label: {
                Text("Increment")
            })
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
