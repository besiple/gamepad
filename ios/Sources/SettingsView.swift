import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: PadModel
    @Environment(\.dismiss) private var dismiss
    @State private var ipText: String = ""

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("192.168.x.x", text: $ipText)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    Toggle("Искать ПК автоматически", isOn: $model.autoDiscover)
                } header: {
                    Text("Компьютер")
                } footer: {
                    Text("IP ноутбука в Wi-Fi. Сервер iGamepad печатает его при запуске. При включённом автопоиске поле заполняется само.")
                }

                Section {
                    Button("Сохранить и подключиться") {
                        model.serverIP = ipText.trimmingCharacters(in: .whitespacesAndNewlines)
                        dismiss()
                    }
                    .disabled(ipText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("iGamepad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .onAppear {
            ipText = model.serverIP
        }
    }
}
