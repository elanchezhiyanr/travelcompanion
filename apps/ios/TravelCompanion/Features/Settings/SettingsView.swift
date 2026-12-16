import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettings.defaultHomeCurrencyKey) private var homeCurrency = AppSettings.fallbackHomeCurrency
    @AppStorage(AppSettings.myNameKey) private var myName = "Me"
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Your name", text: $myName)
                        .textContentType(.givenName)
                } header: {
                    Text("You")
                } footer: {
                    Text("Used for you in new trips.")
                }

                Section {
                    NavigationLink {
                        CurrencyPickerView(title: "Home currency", selection: $homeCurrency)
                    } label: {
                        LabeledContent("Home currency", value: homeCurrency)
                    }
                } footer: {
                    Text("New trips use this currency. Card expenses are recorded in it, and cash is converted to it.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct CurrencyPickerView: View {
    let title: String
    @Binding var selection: String
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var filtered: [String] {
        guard !query.isEmpty else { return Currencies.all }
        return Currencies.all.filter {
            $0.localizedCaseInsensitiveContains(query) || Format.currencyName($0).localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List(filtered, id: \.self) { code in
            Button {
                selection = code
                dismiss()
            } label: {
                CurrencyRow(code: code, isSelected: code == selection)
            }
            .tint(.primary)
        }
        .searchable(text: $query, prompt: "Search currencies")
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Multi-select currency list for a trip's local currencies.
struct CurrencyMultiPickerView: View {
    let title: String
    @Binding var selection: [String]
    let excluded: String?
    @State private var query = ""

    private var filtered: [String] {
        let list = Currencies.all.filter { $0 != excluded }
        guard !query.isEmpty else { return list }
        return list.filter {
            $0.localizedCaseInsensitiveContains(query) || Format.currencyName($0).localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List(filtered, id: \.self) { code in
            Button {
                if let index = selection.firstIndex(of: code) {
                    selection.remove(at: index)
                } else {
                    selection.append(code)
                }
            } label: {
                CurrencyRow(code: code, isSelected: selection.contains(code))
            }
            .tint(.primary)
        }
        .searchable(text: $query, prompt: "Search currencies")
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CurrencyRow: View {
    let code: String
    let isSelected: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(code).font(.body.weight(.semibold))
                Text(Format.currencyName(code)).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            if isSelected {
                Image(systemName: "checkmark")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
