import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: PadModel
    @Environment(\.dismiss) private var dismiss
    @State private var ipText: String = ""

    private let accent = Color(red: 0.463, green: 0.725, blue: 0.0)

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("192.168.x.x", text: $ipText)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    Toggle("Искать ПК автоматически", isOn: $model.autoDiscover)
                        .tint(accent)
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

                Section {
                    HStack {
                        Text("Прозрачность")
                        Slider(value: $model.controlOpacity, in: 0.25...1.0, step: 0.05)
                            .tint(accent)
                        Text("\(Int((model.controlOpacity * 100).rounded()))%")
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                            .frame(width: 44, alignment: .trailing)
                    }
                    Toggle("Вибрация (игра и кнопки)", isOn: $model.hapticsEnabled)
                        .tint(accent)
                    Button {
                        model.editMode = true
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                            Text("Настроить расположение")
                        }
                    }
                    Button("Сбросить раскладку") {
                        model.resetLayout()
                    }
                    .disabled(!model.hasCustomLayout)
                } header: {
                    Text("Экран и управление")
                } footer: {
                    Text("«Настроить расположение» — перетаскивай любые элементы геймпада по экрану, затем нажми «Готово». Позиции и прозрачность сохраняются автоматически. Вибрация игры работает, если сервер запущен на ПК и игра поддерживает геймпад-вибро.")
                }
            }
            .tint(accent)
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
