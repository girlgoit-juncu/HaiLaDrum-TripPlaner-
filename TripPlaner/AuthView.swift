import SwiftUI

struct AuthView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var auth = SupabaseManager.shared
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var isSignUp = false
    @FocusState private var focusedField: Field?

    enum Field { case name, email, password }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.42, green: 0.50, blue: 0.94),
                    Color(red: 0.76, green: 0.55, blue: 0.91)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // Logo
                VStack(spacing: 12) {
                    Image("logotip")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 110, height: 110)
                    Text("HaiLaDrum")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Text("Discover Moldova")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }

                Spacer()

                // Form
                VStack(spacing: 16) {
                    VStack(spacing: 12) {
                        if isSignUp {
                            HStack {
                                Image(systemName: "person.fill")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20)
                                TextField("Username", text: $fullName)
                                    .autocapitalization(.words)
                                    .focused($focusedField, equals: .name)
                            }
                            .padding()
                            .background(Color(.systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }

                        HStack {
                            Image(systemName: "envelope.fill")
                                .foregroundStyle(.secondary)
                                .frame(width: 20)
                            TextField("Email", text: $email)
                                .keyboardType(.emailAddress)
                                .autocapitalization(.none)
                                .focused($focusedField, equals: .email)
                        }
                        .padding()
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))

                        HStack {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(.secondary)
                                .frame(width: 20)
                            SecureField("Password (min. 6 caracters)", text: $password)
                                .focused($focusedField, equals: .password)
                        }
                        .padding()
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    if let error = auth.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(.red.opacity(0.3))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    Button {
                        focusedField = nil
                        Task {
                            if isSignUp {
                                await auth.signUp(email: email, password: password, fullName: fullName)
                            } else {
                                await auth.signIn(email: email, password: password)
                            }
                            if auth.isLoggedIn, let userId = auth.session?.user.id.uuidString {
                                await appState.loadTrips(userId: userId)
                            }
                        }
                    } label: {
                        Group {
                            if auth.isLoading {
                                ProgressView().tint(.white)
                            } else {
                                Text(isSignUp ? "Create Account" : "Sign In")
                                    .font(.title3.bold())
                                    .foregroundStyle(.white)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(canSubmit ? Color(red: 0.28, green: 0.18, blue: 0.68) : Color.white.opacity(0.25))
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .disabled(!canSubmit || auth.isLoading)

                    Button {
                        withAnimation { isSignUp.toggle() }
                        auth.errorMessage = nil
                    } label: {
                        Text(isSignUp ? "Already have an account? **Sign In**" : "Don't have an account? **Sign Up**")
                            .font(.subheadline)
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 28)

                Spacer()
            }
        }
    }

    private var canSubmit: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        password.count >= 6 &&
        (!isSignUp || !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
}
