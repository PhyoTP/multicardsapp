import SwiftUI

struct LoginView: View {
    var body: some View {
        AuthenticationForm(action: .login)
    }
}

struct AuthenticationForm: View {
    let action: UserManager.Action

    @Environment(\.dismiss) private var dismiss
    @Environment(UserManager.self) private var userManager
    @AppStorage("isDone") private var done = false
    @AppStorage("isLoggedIn") private var isLoggedIn = false
    @AppStorage("username") private var name = "You"
    @State private var errorOccurred = false
    @State private var errorMessage = ""

    private var title: LocalizedStringKey {
        action == .login ? "Log in" : "Register"
    }

    var body: some View {
        @Bindable var userManager = userManager
        Form {
            Section(title) {
                TextField("Username", text: $userManager.user.username)
                SecureField("Password", text: $userManager.user.password)
            }
            .listRowBackground(back)

            Section {
                Button(title) {
                    Task { await submit() }
                }
                Button("Cancel", role: .destructive) {
                    dismiss()
                }
            }
            .alert("An error occurred", isPresented: $errorOccurred) {
            } message: {
                Text(errorMessage)
            }
            .listRowBackground(back)
        }
        .unifiedBackground()
    }

    private func submit() async {
        do {
            try await userManager.authenticate(action)
            isLoggedIn = true
            done = true
            name = userManager.user.username
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            errorOccurred = true
        }
    }
}
