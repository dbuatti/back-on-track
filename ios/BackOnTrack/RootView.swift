import SwiftUI
import Combine

struct RootView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var store: AppStore
    @StateObject private var whisper = WhisperManager()
    @State private var tab: Tab = .home
    @State private var mode: AppMode = .day

    /// A plain timer, not a `TimelineView`: wrapping the whole app in one
    /// rebuilds the navigation stack on every tick and breaks scrolling.
    private let modeClock = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    enum Tab { case home, windDown, focus, links, time, shelves }

    private var dayInterface: some View {
        TabView(selection: $tab) {
            CompendiumHomeView().tabItem { Label("Home", systemImage: "house") }.tag(Tab.home)
            WindDownView().tabItem { Label("Wind down", systemImage: "moon") }.tag(Tab.windDown)
            FocusView().tabItem { Label("Focus", systemImage: "target") }.tag(Tab.focus)
            LinksView().tabItem { Label("Links", systemImage: "link") }.tag(Tab.links)
            CozyTimeView().tabItem { Label("Time", systemImage: "timer") }.tag(Tab.time)
            ShelvesView().tabItem { Label("Shelves", systemImage: "tray") }.tag(Tab.shelves)
        }
    }

    var body: some View {
        Group {
            if !store.hasBootstrapped {
                ProgressView("Loading…")
            } else if !store.hasCompletedOnboarding {
                OnboardingView()
            } else if !auth.isSignedIn && !auth.isLocalOnly {
                SignInView()
            } else if !store.isReady {
                ProgressView("Loading…")
            } else if mode == .windDown {
                WindDownModeView()
                    .environmentObject(store)
                    .environmentObject(whisper)
            } else {
                dayInterface
            }
        }
        .onAppear { refreshMode() }
        .onReceive(modeClock) { _ in refreshMode() }
        .onChange(of: store.state.settings.updatedAt) { _, _ in refreshMode() }
        .onChange(of: store.hasBootstrapped) { _, _ in refreshMode() }
        .onOpenURL { url in
            Task { await auth.handleAuthCallback(url) }
        }
        .task { await store.bootstrap(auth: auth) }
        .onChange(of: auth.isSignedIn) { _, signedIn in
            if signedIn {
                store.isReady = false
                Task { await store.bootstrap(auth: auth) }
            }
        }
        .environmentObject(whisper)
        .overlay(alignment: .bottom) {
            if let text = whisper.text, whisper.isShowing {
                Text(text)
                    .font(.system(.headline, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background {
                        let shape = Capsule()
                        ZStack {
                            shape.fill(BotComic.ink).offset(x: 2, y: 2)
                            shape.fill(BotComic.paperHi)
                            shape.stroke(BotComic.ink, lineWidth: 1.5)
                        }
                    }
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(true)
    }

    private func refreshMode() {
        let next = CompendiumEngine.effectiveMode(store.compendium.mode)
        if next != mode { mode = next }
    }
}

struct SignInView: View {
    @EnvironmentObject var auth: AuthManager
    @State private var email = ""
    @State private var password = ""
    @State private var syncKey = ""
    @State private var magicLinkSent = false
    @State private var showPassword = false
    @State private var mode: Mode = .signIn

    enum Mode { case signIn, createAccount }
    @FocusState private var emailFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 12) {
                    Image(systemName: "leaf.circle")
                        .font(.system(size: 58, weight: .light))
                        .foregroundStyle(BotTheme.sage)
                        .frame(width: 92, height: 92)
                        .background(BotTheme.sageSoft, in: Circle())
                        .shadow(color: BotTheme.sage.opacity(0.12), radius: 16, x: 0, y: 8)
                    Text("Back on Track")
                        .font(BotTheme.titleFont)
                        .foregroundStyle(BotTheme.ink)
                    Text("A calm daily rhythm. Start on this phone, or connect for sync.")
                        .font(.subheadline).foregroundStyle(BotTheme.soft)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 12)

                Button {
                    Task { _ = await auth.signInWithGoogle() }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "g.circle.fill")
                            .font(.title3)
                        Text("Continue with Google")
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(BotTheme.card, in: Capsule())
                    .foregroundStyle(BotTheme.ink)
                    .overlay(Capsule().stroke(BotTheme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(auth.isBusy)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Email").font(.headline).foregroundStyle(BotTheme.ink)
                    TextField("you@example.com", text: $email)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.emailAddress)
                        .textFieldStyle(.roundedBorder)
                        .focused($emailFocused)
                        .keyboardDoneButton()
                    Text("We'll use this to send a secure link. Your address is filled from your iPhone when available.")
                        .font(.caption).foregroundStyle(BotTheme.soft)
                }
                .botCard()

                Button {
                    emailFocused = false
                    Task { magicLinkSent = await auth.sendMagicLink(email: email) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: magicLinkSent ? "checkmark.circle" : "envelope")
                        Text(magicLinkSent ? "Link sent — check your email" : "Email me a sign-in link")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(BotTheme.accentGradient, in: Capsule())
                    .foregroundStyle(.white)
                    .shadow(color: BotTheme.accent.opacity(0.18), radius: 10, x: 0, y: 6)
                }
                .buttonStyle(.plain)
                .disabled(auth.isBusy || !email.contains("@"))

                DisclosureGroup("Use a password instead") {
                    VStack(alignment: .leading, spacing: 8) {
                        Picker("Mode", selection: $mode) {
                            Text("Sign in").tag(Mode.signIn)
                            Text("Create account").tag(Mode.createAccount)
                        }
                        .pickerStyle(.segmented)
                        SecureField("Password", text: $password)
                            .textContentType(mode == .createAccount ? .newPassword : .password)
                            .textFieldStyle(.roundedBorder)
                            .keyboardDoneButton()
                        Button {
                            Task {
                                if mode == .signIn {
                                    _ = await auth.signInWithPassword(email: email, password: password)
                                } else {
                                    _ = await auth.signUp(email: email, password: password)
                                }
                            }
                        } label: {
                            Text(auth.isBusy ? "Please wait…" : (mode == .signIn ? "Sign in with password" : "Create account"))
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(BotTheme.accentSoft, in: Capsule())
                                .foregroundStyle(BotTheme.accentDeep)
                        }
                        .buttonStyle(.plain)
                        .disabled(auth.isBusy || email.isEmpty || password.count < 8)
                    }
                    .padding(.top, 6)
                }
                .font(.footnote)
                .foregroundStyle(BotTheme.soft)

                DisclosureGroup("Connect from the web app") {
                    TextField("Paste your sync key", text: $syncKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .keyboardDoneButton()
                    Button("Connect with key") {
                        Task { _ = await auth.signIn(with: syncKey) }
                    }
                    .disabled(auth.isBusy || syncKey.isEmpty)
                }
                .font(.footnote)
                .foregroundStyle(BotTheme.soft)

                Divider()

                Button("Use on this phone only") {
                    auth.useLocalOnly()
                }
                .buttonStyle(.bordered)
                .tint(BotTheme.accent)

                Text("You can connect to sync later from Links.")
                    .font(.caption).foregroundStyle(BotTheme.soft)

                if let err = auth.error {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(BotTheme.accent)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .botBackground()
    }
}