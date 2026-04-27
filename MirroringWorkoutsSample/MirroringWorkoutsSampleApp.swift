/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The SwiftUI app for iOS.
*/

import SwiftUI

@main
struct MirroringWorkoutsSampleApp: App {
    @State private var workoutManager = WorkoutManager.shared

    var body: some Scene {
        WindowGroup {
            if UIDevice.current.userInterfaceIdiom == .phone {
                StartView()
                    .environment(workoutManager)
            } else {
                WorkoutListView()
            }
        }
    }
}
