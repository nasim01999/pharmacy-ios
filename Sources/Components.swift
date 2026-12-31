import SwiftUI
import UIKit
import PDFKit

// MARK: - كارت

struct Card<Content: View>: View {
    var padding: CGFloat = 14
    let content: () -> Content

    init(padding: CGFloat = 14, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
            .shadow(color: Theme.shadow, radius: 6, x: 0, y: 2)
    }
}

// MARK: - أزرار

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.accent
    var textColor: Color = .white
    var height: CGFloat = 50

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .bold))
            .foregroundColor(textColor)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(configuration.isPressed ? color.opacity(0.82) : color)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
    }
}

struct SoftButtonStyle: ButtonStyle {
    var height: CGFloat = 50

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(configuration.isPressed ? Theme.lightButtonPressed : Theme.lightButton)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
    }
}

struct GhostButtonStyle: ButtonStyle {
    /// ثانوي: بياخد لون النص العادي، اللون الأساسي للزرار الأساسي بس
    var color: Color = Theme.ink
    var height: CGFloat = 50

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(color)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(color.opacity(configuration.isPressed ? 0.6 : 0.35), lineWidth: 1.5)
            )
    }
}

// MARK: - رسالة (نجاح / تحذير / خطأ)

struct Banner: View {
    enum Kind { case info, ok, warn, bad }

    var kind: Kind = .info
    var text: String

    private var colors: (bg: Color, fg: Color, icon: String) {
        switch kind {
        case .ok: return (Theme.goodBG, Theme.good, "checkmark.circle.fill")
        case .warn: return (Theme.warnBG, Theme.warn, "exclamationmark.triangle.fill")
        case .bad: return (Theme.badBG, Theme.bad, "xmark.octagon.fill")
        case .info: return (Theme.soft, Theme.ink, "info.circle.fill")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: colors.icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(colors.fg)
            Text(text)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(colors.fg)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(colors.bg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - حالات فاضية وتحميل

struct EmptyCard: View {
    var icon = "tray"
    var title: String
    var hint: String = ""

    var body: some View {
        Card(padding: 22) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 34, weight: .regular))
                    .foregroundColor(Theme.muted.opacity(0.55))
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                if !hint.isEmpty {
                    Text(hint)
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.muted.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct SkeletonCard: View {
    var lines: Int = 3

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    bar(width: 52, height: 14)
                    bar(width: 90, height: 11)
                    Spacer(minLength: 0)
                    bar(width: 66, height: 14)
                }
                ForEach(0..<max(1, lines), id: \.self) { index in
                    if index == lines - 1 {
                        bar(width: 150, height: 11)
                    } else {
                        bar(width: nil, height: 11)
                    }
                }
            }
        }
    }

    private func bar(width: CGFloat?, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Theme.line.opacity(0.75))
            .frame(width: width, height: height)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - تاجات وعناوين

struct Tag: View {
    var text: String
    var color: Color = Theme.warn
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 3) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .heavy))
            }
            Text(text)
                .font(.system(size: 10.5, weight: .heavy))
        }
        .foregroundColor(color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(color.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct NumberBadge: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .heavy))
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Theme.soft)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

struct SectionLabel: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FieldLabel: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .bold))
            .foregroundColor(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - مشاركة الملفات (PDF)

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

/// ملف بنعرضه جوه التطبيق: الرابط والعنوان اللي فوق
struct PreviewFile: Identifiable {
    let id = UUID()
    let url: URL
    var title = ""
}

/// عرض PDF جوه التطبيق. ليه زرار قفل ظاهر دايمًا، وسحب لتحت من الشريط اللي فوق بيقفل،
/// لأن مستند الـ PDF بياكل سحب الشيت نفسه فمابيتقفلش.
struct PDFPreview: View {
    let file: PreviewFile

    @Environment(\.dismiss) private var dismiss
    @State private var drag: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            header
            PDFKitView(url: file.url)
                .background(Color.white)
        }
        .background(Theme.bg.ignoresSafeArea())
        .offset(y: drag)
        .interactiveDismissDisabled(true)
        // سحب لتحت من أي حتة، حتى فوق الـ PDF، بيقفل المعاينة
        .simultaneousGesture(
            DragGesture(minimumDistance: 20)
                .onChanged { value in
                    let height = value.translation.height
                    if height > 0 && height > abs(value.translation.width) * 1.5 {
                        drag = height
                    }
                }
                .onEnded { value in
                    if value.translation.height > 140 {
                        dismiss()
                    } else {
                        withAnimation(.easeOut(duration: 0.2)) { drag = 0 }
                    }
                }
        )
    }

    private var header: some View {
        VStack(spacing: 7) {
            Capsule()
                .fill(Theme.line)
                .frame(width: 42, height: 5)
                .padding(.top, 9)
            HStack(spacing: 10) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(Theme.ink)
                        .frame(width: 34, height: 34)
                        .background(Theme.soft)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                Text(file.title.isEmpty ? "معاينة" : file.title)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)

                Spacer(minLength: 0)

                ShareLink(item: file.url) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .frame(width: 34, height: 34)
                        .background(Theme.soft)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.bg)
        .contentShape(Rectangle())
    }
}

struct PDFKitView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .white
        if let document = PDFDocument(url: url) { view.document = document }
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

// MARK: - هزّة خفيفة

enum Haptic {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

// MARK: - قفل الكيبورد

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

// MARK: - مربع تحديد

struct CheckBox: View {
    var on: Bool
    var side: CGFloat = 23

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(on ? Theme.accent : Color.clear)
                .frame(width: side, height: side)
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(on ? Theme.accent : Theme.line, lineWidth: 1.6)
                .frame(width: side, height: side)
            if on {
                Image(systemName: "checkmark")
                    .font(.system(size: side * 0.5, weight: .heavy))
                    .foregroundColor(.white)
            }
        }
        .frame(width: side, height: side)
    }
}


// MARK: - شيت اختيار (بدل Menu بتاعة النظام)

struct MenuSheetItem: Identifiable {
    var id: String
    var title: String
    var icon: String? = nil
    var tint: Color = Theme.ink
    var isOn: Bool = false
}

/// قايمة خيارات بترسمها SwiftUI نفسها، عشان العربي يطلع صح على أي جهاز
struct MenuSheet: View {
    var title: String
    var items: [MenuSheetItem]
    var onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(items) { item in
                        Button {
                            dismiss()
                            onPick(item.id)
                        } label: {
                            HStack(spacing: 10) {
                                if let icon = item.icon {
                                    Image(systemName: icon)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(item.tint)
                                        .frame(width: 22, alignment: .center)
                                }
                                Text(item.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(item.tint)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                if item.isOn {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .heavy))
                                        .foregroundColor(Theme.accent)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.card)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("تم") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.accent)
                }
            }
        }
        .presentationDetents([.height(detentHeight)])
        .presentationDragIndicator(.visible)
    }

    /// ارتفاع الشيت على قد عدد الخيارات، مش شيت كبير فاضي
    private var detentHeight: CGFloat {
        min(520, 130 + CGFloat(max(1, items.count)) * 62)
    }
}
