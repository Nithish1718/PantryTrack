import SwiftUI

struct SignInView: View {
    let auth: AuthViewModel
    @State private var form = SignInModel()
    @State private var showConnection = false
    @FocusState private var passwordFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 10) {
                    BrandMark(size: 40)
                    Text("Larder")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    if auth.mode == .shared {
                        Button {
                            showConnection = true
                        } label: {
                            Image(systemName: "server.rack")
                                .font(.body.weight(.semibold))
                                .frame(width: 44, height: 44)
                                .surface(radius: 14)
                        }
                        .accessibilityLabel("Connection")
                        .disabled(auth.isWorking)
                    }
                }

                Image("PantryHero")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 164)
                    .background(Theme.forest, in: RoundedRectangle(cornerRadius: 25))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 7) {
                    Text(form.mode == .signIn ? "Your pantry, in order." : "Start your pantry.")
                        .font(.system(.largeTitle, design: .serif, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Picker("Where to keep your pantry", selection: Binding(get: { auth.mode }, set: auth.setMode)) {
                        ForEach(PantryMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(auth.isWorking)
                    .onChange(of: auth.mode) { _, _ in
                        form.password = ""
                    }
                    Text(auth.mode == .onDevice
                         ? "Create a device account to save groceries and use Larder offline."
                         : "Use the same server and account to share your pantry across devices.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }

                VStack(alignment: .leading, spacing: 12) {
                    TextField("Email", text: $form.email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .onSubmit { passwordFocused = true }
                        .padding(14)
                        .surface(radius: 14)
                    SecureField("Password", text: $form.password)
                        .textContentType(form.mode == .signIn ? .password : .newPassword)
                        .focused($passwordFocused)
                        .submitLabel(.go)
                        .onSubmit(submit)
                        .padding(14)
                        .surface(radius: 14)
                    if form.mode == .register {
                        Text("Use at least 8 characters.")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    if let capability = auth.capability {
                        Toggle("Use \(capability.title) next time", isOn: $form.rememberBiometrics)
                            .font(.subheadline)
                    }
                    if let message = auth.message {
                        ErrorNotice(message: message)
                    }
                    Button(action: submit) {
                        if auth.isWorking {
                            ProgressView().tint(Theme.lime)
                                .accessibilityLabel("Authenticating")
                        } else {
                            Text(form.mode.rawValue)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    if auth.biometricEnabled, let capability = auth.capability, form.mode == .signIn {
                        Button {
                            Task { await auth.unlock() }
                        } label: {
                            Label("Unlock with \(capability.title)", systemImage: capability.symbol)
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                }
                .disabled(auth.isWorking)

                Button {
                    form.mode = form.mode == .signIn ? .register : .signIn
                    form.password = ""
                    auth.message = nil
                } label: {
                    Text(form.mode == .signIn ? "Create an account" : "Already have an account? Sign in")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .disabled(auth.isWorking)
            }
            .frame(maxWidth: 460)
            .padding(22)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.paper.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .task { await auth.unlockAtLaunch() }
        .sheet(isPresented: $showConnection) {
            ConnectionView(auth: auth)
        }
    }

    private func submit() {
        passwordFocused = false
        Task { await auth.submit(form) }
    }
}
