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
                    HStack(spacing: 4) {
                        ForEach(PadBackground.allCases) { bg in
                            backgroundButton(bg)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Фон экрана")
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
                            Text("Настроить расположение и размер")
                        }
                    }
                    Button("Сбросить раскладку и размеры") {
                        model.resetLayout()
                    }
                    .disabled(!model.hasCustomLayout)
                } header: {
                    Text("Экран и управление")
                } footer: {
                    Text("В режиме настройки тяни любой элемент, чтобы переместить его; тапни элемент и двигай ползунок или кнопки −/+ внизу, чтобы изменить размер (50–200%). Кнопки A/B/X/Y, стики, D-pad, курки и системные кнопки двигаются и масштабируются независимо. Позиции, размеры, фон и прозрачность сохраняются автоматически. Вибрация игры работает, если сервер запущен на ПК и игра поддерживает геймпад-вибро.")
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

    private func backgroundButton(_ bg: PadBackground) -> some View {
        let selected = model.background == bg
        return Button {
            model.background = bg
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    PadBackgroundView(style: bg)
                        .frame(width: 62, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(selected ? accent : Color.white.opacity(0.18), lineWidth: selected ? 2.5 : 1)
                        .frame(width: 62, height: 42)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundColor(.white)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(accent))
                    }
                }
                Text(bg.title)
                    .font(.caption)
                    .fontWeight(selected ? .semibold : .regular)
                    .foregroundColor(selected ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
