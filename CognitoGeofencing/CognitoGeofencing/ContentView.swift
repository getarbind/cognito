//
//  ContentView.swift
//  CognitoGeofencing
//
//  Created by Arbind Singh on 11/23/25.
//

import SwiftUI
import CoreLocation
import UIKit

struct ContentView: View {
    @StateObject private var locationManager = LocationManager()

    var body: some View {
        VStack(spacing: 16) {
            Text("Current Location")
                .font(.headline)

            if let loc = locationManager.currentLocation {
                Text(String(format: "Lat: %.6f", loc.coordinate.latitude))
                    .font(.title2)
                    .monospacedDigit()
                Text(String(format: "Lon: %.6f", loc.coordinate.longitude))
                    .font(.title2)
                    .monospacedDigit()
            } else {
                Text("Location unavailable")
                    .foregroundStyle(.secondary)
            }

            Text("Authorization: \(locationManager.readableAuthorization)")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack {
                Button("Start Updates") {
                    locationManager.startUpdatingLocation()
                }
                Button("Stop Updates") {
                    locationManager.stopUpdatingLocation()
                }
            }
            .buttonStyle(.bordered)

            // Permission helpers
            if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
                Text("Location permission is denied. Enable it in Settings to see your coordinates.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .onAppear {
            if locationManager.authorizationStatus == .notDetermined {
                locationManager.requestWhenInUse()
            } else if locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways {
                locationManager.startUpdatingLocation()
            }
        }
    }
}

#Preview {
    ContentView()
}
