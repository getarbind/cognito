//
//  ContentView.swift
//  CognitoSensors
//
//  Created by Arbind Singh on 11/13/25.
//

import SwiftUI
import CoreMotion
import UserNotifications

struct ContentView: View {
    @State private var navigate = false

    var body: some View {
        NavigationStack {
            VStack {
                Image(systemName: "globe")
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                Text("Cognito")
                    .font(.largeTitle)
                    .foregroundColor(.blue)

                NavigationLink("", destination: DynamicNotificationView(), isActive: $navigate)
                    .hidden()
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .background(Color.black)
            .ignoresSafeArea()
            .task {
                // Wait for 2 seconds, then navigate
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                navigate = true
            }
        }
    }
}

#Preview {
    ContentView()
}
