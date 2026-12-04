import SwiftUI

struct ExpiryReminderSettings: View {
    @State private var time = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: .now) ?? .now
    @State private var savedTime: Date?
    @State private var isWorking = true
    @State private var message: String?

    var body: some View {
        Section {
            DatePicker("Reminder time", selection: $time, displayedComponents: .hourAndMinute)
                .disabled(isWorking)
            if let savedTime {
                LabeledContent("Scheduled daily", value: savedTime.formatted(date: .omitted, time: .shortened))
            }
            Button(savedTime == nil ? "Enable reminder" : "Save reminder time") {
                Task { await save() }
            }
            .disabled(isWorking)
            if savedTime != nil {
                Button("Turn off reminder") {
                    ExpiryReminder.turnOff()
                    savedTime = nil
                    message = nil
                }
                .disabled(isWorking)
            }
            if let message {
                ErrorNotice(message: message)
            }
        } header: {
            Text("Daily expiry reminder")
        } footer: {
            Text("Get a daily notification on this device to check for groceries that expire soon.")
        }
        .task {
            guard isWorking else { return }
            if let scheduled = await ExpiryReminder.scheduledTime() {
                time = scheduled
                savedTime = scheduled
            }
            isWorking = false
        }
    }

    private func save() async {
        guard !isWorking else { return }
        isWorking = true
        message = nil
        defer { isWorking = false }
        do {
            try await ExpiryReminder.schedule(at: time)
            savedTime = time
        } catch {
            message = error.localizedDescription
        }
    }
}
