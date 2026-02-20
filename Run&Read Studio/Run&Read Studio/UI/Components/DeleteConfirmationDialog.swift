import SwiftUI

struct DeleteConfirmationDialog: View {
    let bookTitle: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @State private var confirmationText: String = ""

    private var isDeleteEnabled: Bool {
        confirmationText.lowercased() == "delete"
    }

    var body: some View {
        VStack(spacing: 20) {
            // Warning Icon
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 50))
                .foregroundColor(.red)

            // Title
            Text("Delete Book")
                .font(.title2)
                .fontWeight(.bold)

            // Warning Message
            VStack(spacing: 8) {
                Text("You are about to permanently delete:")
                    .font(.body)

                Text("\"\(bookTitle)\"")
                    .font(.headline)
                    .foregroundColor(.primary)

                Text("This will remove all related files including audio, pages, and metadata. This action cannot be undone.")
                    .font(.callout)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)

            // Confirmation Input
            VStack(alignment: .leading, spacing: 8) {
                Text("Type \"delete\" to confirm:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                TextField("delete", text: $confirmationText)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal)

            // Action Buttons
            HStack(spacing: 12) {
                Button("Cancel") {
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(.bordered)

                Button("Delete Book") {
                    onConfirm()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!isDeleteEnabled)
            }
            .padding(.top, 8)
        }
        .padding(24)
        .frame(width: 450)
    }
}

#Preview {
    DeleteConfirmationDialog(
        bookTitle: "Sample Book Title",
        onConfirm: { print("Confirmed") },
        onCancel: { print("Cancelled") }
    )
}
