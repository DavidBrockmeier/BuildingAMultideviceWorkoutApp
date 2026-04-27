/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
An extension that wraps workout operations specific to iOS.
*/

import Foundation
import os
import HealthKit

// MARK: - Workout session management
//
extension WorkoutManager {
    func startWatchWorkout(workoutType: HKWorkoutActivityType) async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = workoutType
        configuration.locationType = .outdoor
        try await healthStore.startWatchApp(toHandle: configuration)
    }
    
    func retrieveRemoteSession() {
        /**
         HealthKit calls this handler when a session starts mirroring.
         */
        healthStore.workoutSessionMirroringStartHandler = { mirroredSession in
            Task { @MainActor in
                self.resetWorkout()
                self.session = mirroredSession
                self.session?.delegate = self
                Logger.shared.log("Start mirroring remote session: \(mirroredSession)")
            }
        }
    }
    
    func handleReceivedData(_ data: Data) throws {
        if let elapsedTime = try? JSONDecoder().decode(WorkoutElapsedTime.self, from: data) {
            var currentElapsedTime: TimeInterval = 0
            if session?.state == .running {
                currentElapsedTime = elapsedTime.timeInterval + Date().timeIntervalSince(elapsedTime.date)
            } else {
                currentElapsedTime = elapsedTime.timeInterval
            }
            elapsedTimeInterval = currentElapsedTime
        } else if let statisticsArray = try NSKeyedUnarchiver.unarchivedArrayOfObjects(ofClass: HKStatistics.self, from: data) {
            for statistics in statisticsArray {
                updateForStatistics(statistics)
            }
        }
    }
}

// MARK: - Fetching workouts and workout quantity collections.
//
extension WorkoutManager {
    func fetchTodaysWorkouts(workoutType: HKWorkoutActivityType) async -> [HKWorkout] {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day], from: .now)

        guard let startDate = calendar.date(from: components),
              let endDate = calendar.date(byAdding: .day, value: 1, to: startDate) else {
            Logger.shared.log("Failed to create dates from: \(components)")
            return []
        }

        let todayPredicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: [])
        let cyclingPredicate = HKQuery.predicateForWorkouts(with: .cycling)
        let compoundPredicate = NSCompoundPredicate(andPredicateWithSubpredicates: [todayPredicate, cyclingPredicate])

        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(compoundPredicate)],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)]
        )

        do {
            return try await descriptor.result(for: healthStore)
        } catch {
            Logger.shared.log("Failed to run a sample query: \(error)")
            return []
        }
    }

    func fetchQuantityCollection(for workout: HKWorkout,
                                 quantityTypeIdentifier: HKQuantityTypeIdentifier,
                                 statisticsOptions: HKStatisticsOptions) async -> [HKStatistics] {
        let calendar = Calendar.current
        let interval = DateComponents(minute: 1)
        let components = DateComponents(calendar: calendar, timeZone: calendar.timeZone, second: 59)

        guard let anchorDate = calendar.nextDate(after: Date(),
                                                 matching: components,
                                                 matchingPolicy: .nextTime,
                                                 repeatedTimePolicy: .first,
                                                 direction: .backward) else {
            Logger.shared.log("Failed to calculate the anchor date.")
            return []
        }

        let predicateForWorkout = HKQuery.predicateForObjects(from: workout)
        let quantityType = HKQuantityType(quantityTypeIdentifier)

        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: quantityType, predicate: predicateForWorkout),
            options: statisticsOptions,
            anchorDate: anchorDate,
            intervalComponents: interval
        )

        do {
            let collection = try await descriptor.result(for: healthStore)
            var statistics = [HKStatistics]()
            collection.enumerateStatistics(from: workout.startDate, to: workout.endDate) { stat, _ in
                statistics.append(stat)
            }
            return statistics
        } catch {
            Logger.shared.log("Failed to run a statistics collection query: \(error)")
            return []
        }
    }
}
