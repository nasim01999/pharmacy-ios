import SwiftUI

struct ConnectView: View {
    @EnvironmentObject var session: Session

    @State private var address = ""
    @State private var code = ""
    @State private var showScanner = false
    @State private var loadedFields = false
    @FocusState private var focus: Field?

    private enum Field { case address, code }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                connectCard
                if let error = session.error, !error.isEmpty {
                    VStack(spacing: 6) {
                        Banner(kind: .bad, text: error)
                        if !hintForError.isEmpty {
                            Text(hintForError)
                                .font(.system(size: 12))
                                .foregroundColor(Theme.muted)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 4)
                        }
                    }
                }
                scanButton
                if !session.saved.isEmpty { savedCard }
                hintCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 24)
            .padding(.bottom, 30)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            guard !loadedFields else { return }
            loadedFields = true
            address = session.lastAddress
            code = session.lastCode
        }
        .fullScreenCover(isPresented: $showScanner) {
            ScanScreen(onCode: handleScan, onCancel: { showScanner = false })
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.grad)
                    .frame(width: 82, height: 82)
                    .shadow(color: Theme.accent.opacity(0.35), radius: 14, x: 0, y: 6)
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundColor(.white)
            }
            Text("فاتورة")
                .font(.system(size: 27, weight: .heavy))
                .foregroundColor(Theme.ink)
            Text("فواتير Fly اللي عليها ملاحظة، تتعدّل وتتطبع من الموبايل")
                .font(.system(size: 13.5))
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
    }

    private var connectCard: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    FieldLabel(text: "عنوان الكمبيوتر")
                    TextField("192.168.1.5:38770", text: $address)
                        .font(.system(size: 16, weight: .semibold))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .focused($focus, equals: .address)
                        .submitLabel(.next)
                        .onSubmit { focus = .code }
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(12)
                        .background(Theme.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(focus == .address ? Theme.accent : Theme.line, lineWidth: 1)
                        )
                }

                VStack(alignment: .leading, spacing: 6) {
                    FieldLabel(text: "كود الدخول")
                    TextField("XXXX-XXXX", text: $code)
                        .font(.system(size: 17, weight: .bold))
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled(true)
                        .focused($focus, equals: .code)
                        .submitLabel(.go)
                        .onSubmit { Task { await submit() } }
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(12)
                        .background(Theme.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(focus == .code ? Theme.accent : Theme.line, lineWidth: 1)
                        )
                }

                Button {
                    Task { await submit() }
                } label: {
                    HStack(spacing: 8) {
                        if session.connecting {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        }
                        Text(session.connecting ? "بجرّب الاتصال..." : "اتصل")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(session.connecting)
                .padding(.top, 2)
            }
        }
    }

    private var scanButton: some View {
        Button {
            focus = nil
            showScanner = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 17, weight: .bold))
                Text("امسح الـ QR من شاشة الكمبيوتر")
            }
        }
        .buttonStyle(GhostButtonStyle())
    }

    private var savedCard: some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "الكمبيوترات المحفوظة")
                ForEach(session.saved) { item in
                    HStack(spacing: 10) {
                        Image(systemName: "desktopcomputer")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name.isEmpty ? item.base : item.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                            Text(item.base)
                                .font(.system(size: 11.5))
                                .foregroundColor(Theme.muted)
                                .lineLimit(1)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Spacer(minLength: 0)
                        Button {
                            session.forget(item)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Theme.muted)
                                .padding(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(Theme.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        address = item.base
                        code = item.token
                        Task { await submit() }
                    }
                }
            }
        }
    }

    private var hintCard: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.warn)
                    Text("قبل ما تتصل")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.ink)
                }
                Text("1. البرنامج مفتوح على الكمبيوتر، وسيرفر الموبايل متشغّل: الإعدادات ← متقدّم ← الموبايل.\n2. الموبايل والكمبيوتر على نفس شبكة الواي فاي.\n3. لو الكاميرا مسموحة، امسح الـ QR وهيدخل لوحده.")
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)
            }
        }
    }

    /// كل حالة ليها نص مختلف: الكمبيوتر مردش / الكود مرفوض / حاجة تانية
    private var hintForError: String {
        switch session.errorKind {
        case .network:
            return "الكمبيوتر مردش خالص. اتأكد إنك على نفس الواي فاي، وإن البرنامج مفتوح وسيرفر الموبايل متشغّل."
        case .auth:
            return "الكمبيوتر رد، بس الكود مش مقبول. الكود هو اللي في نافذة «الموبايل» جوه البرنامج، أو امسح الـ QR من جديد."
        default:
            return ""
        }
    }

    private func handleScan(_ text: String) {
        showScanner = false
        let parsed = Format.parseQR(text)
        if !parsed.base.isEmpty { address = parsed.base }
        if !parsed.token.isEmpty { code = parsed.token }
        if !parsed.base.isEmpty && !parsed.token.isEmpty {
            Task {
                try? await Task.sleep(nanoseconds: 250_000_000)
                await submit()
            }
        } else if parsed.token.isEmpty {
            focus = .code
        }
    }

    private func submit() async {
        focus = nil
        Haptic.tap()
        let ok = await session.connect(address: address, code: code)
        if ok {
            Haptic.success()
        } else {
            Haptic.error()
            if session.errorKind == .auth { focus = .code }
        }
    }
}
