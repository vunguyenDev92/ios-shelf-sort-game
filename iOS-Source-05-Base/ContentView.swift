//
//  ContentView.swift
//  iOS-Source-05-Base
//
//  Created by Nguyễn Anh Vũ - Android on 29/9/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Image(systemName: "globe")
                .imageScale(.large)
                .foregroundStyle(.tint)
            Text("Hello, world!")
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
