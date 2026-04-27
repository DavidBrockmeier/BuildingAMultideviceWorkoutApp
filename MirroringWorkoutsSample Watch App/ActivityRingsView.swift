/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
A view representable that shows the activity rings view in watchOS.
*/

import Foundation
import HealthKit
import SwiftUI

struct ActivityRingsView: WKInterfaceObjectRepresentable {
    @Environment(\.calendar) private var calendar
    let healthStore: HKHealthStore

    func makeWKInterfaceObject(context: Context) -> some WKInterfaceObject {
        let activityRingsObject = WKInterfaceActivityRing()
        var components = calendar.dateComponents([.era, .year, .month, .day], from: Date())
        components.calendar = calendar

        let predicate = HKQuery.predicateForActivitySummary(with: components)
        let descriptor = HKActivitySummaryQueryDescriptor(predicate: predicate)
        Task {
            if let summaries = try? await descriptor.result(for: healthStore) {
                activityRingsObject.setActivitySummary(summaries.first, animated: true)
            }
        }
        return activityRingsObject
    }

    func updateWKInterfaceObject(_ wkInterfaceObject: WKInterfaceObjectType, context: Context) {
    }
}
