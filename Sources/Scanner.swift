import SwiftUI
import UIKit
import AVFoundation

struct ScanScreen: View {
    let onCode: (String) -> Void
    let onCancel: () -> Void
    var types: [AVMetadataObject.ObjectType] = [.qr]
    var hint: String = "وجّه الكاميرا على الـ QR اللي في نافذة «الموبايل» جوه البرنامج"

    var body: some View {
        ZStack {
            ScannerView(onCode: onCode, types: types)
                .ignoresSafeArea()
            VStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.9), lineWidth: 3)
                    .frame(width: 250, height: 250)
                Spacer()
            }
            VStack {
                Text(hint)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .background(Color.black.opacity(0.55))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 24)
                    .padding(.top, 54)
                Spacer()
                Button {
                    onCancel()
                } label: {
                    Text("إلغاء")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 14)
                        .background(Color.black.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.bottom, 44)
            }
        }
        .background(Color.black.ignoresSafeArea())
    }
}

struct ScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    var types: [AVMetadataObject.ObjectType] = [.qr]

    func makeUIViewController(context: Context) -> ScannerVC {
        let vc = ScannerVC()
        vc.onCode = onCode
        vc.types = types
        return vc
    }

    func updateUIViewController(_ vc: ScannerVC, context: Context) {}
}

final class ScannerVC: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var types: [AVMetadataObject.ObjectType] = [.qr]
    private let session = AVCaptureSession()
    private var preview: AVCaptureVideoPreviewLayer?
    private var output: AVCaptureMetadataOutput?
    private var finished = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                if granted {
                    self.setup()
                } else {
                    self.showDenied()
                }
            }
        }
    }

    private func showDenied() {
        let label = UILabel()
        label.text = "لازم تسمح للكاميرا من: الإعدادات ← فاتورة ← الكاميرا\nأو اكتب العنوان والكود بإيدك."
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        label.frame = view.bounds.insetBy(dx: 30, dy: 0)
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(label)
    }

    private func setup() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            showDenied()
            return
        }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        self.output = output
        output.setMetadataObjectsDelegate(self, queue: .main)
        // الأنواع المتاحة خاصية على النسخة، وبتتحسب بعد ما الخرج يتضاف للسيشن
        applyTypes(output)
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        preview = layer
        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
            // لو القايمة رجعت فاضية وقت الضبط، بنعيدها بعد ما السيشن يشتغل
            DispatchQueue.main.async { [weak self] in
                guard let self = self, let output = self.output else { return }
                if output.metadataObjectTypes.isEmpty { self.applyTypes(output) }
            }
        }
    }

    private func applyTypes(_ output: AVCaptureMetadataOutput) {
        let available = output.availableMetadataObjectTypes
        guard !available.isEmpty else { return }
        var wanted = types.filter { available.contains($0) }
        if wanted.isEmpty { wanted = available }
        output.metadataObjectTypes = wanted
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning { session.stopRunning() }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !finished else { return }
        for object in metadataObjects {
            guard let code = object as? AVMetadataMachineReadableCodeObject,
                  let text = code.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { continue }
            finished = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            session.stopRunning()
            onCode?(text)
            return
        }
    }
}
