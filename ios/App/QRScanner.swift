import AVFoundation
import UIKit

final class QRScanner: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: (String) -> Void = { _ in }
    private let session = AVCaptureSession()
    private let q = DispatchQueue(label: "salim.qr")
    private var preview: AVCaptureVideoPreviewLayer?
    private var done = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let cam = AVCaptureDevice.default(for: .video), let inp = try? AVCaptureDeviceInput(device: cam), session.canAddInput(inp) else { label(Store.L("카메라를 열 수 없어요", "Não abriu a câmera")); addClose(); return }
        session.addInput(inp)
        let out = AVCaptureMetadataOutput()
        if session.canAddOutput(out) { session.addOutput(out); out.setMetadataObjectsDelegate(self, queue: .main); out.metadataObjectTypes = [.qr] }
        let p = AVCaptureVideoPreviewLayer(session: session)
        p.videoGravity = .resizeAspectFill
        view.layer.addSublayer(p); preview = p
        label(Store.L("영수증의 QR 코드를 비춰 주세요", "Aponte para o QR code do cupom")); addClose()
        q.async { self.session.startRunning() }
    }
    private func label(_ t: String) {
        let l = UILabel(); l.text = t; l.textColor = .white; l.font = .boldSystemFont(ofSize: 19); l.textAlignment = .center; l.numberOfLines = 0
        l.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(l)
        NSLayoutConstraint.activate([l.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 28),
            l.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24), l.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)])
    }
    private func addClose() {
        var c = UIButton.Configuration.filled(); c.title = Store.L("닫기", "Fechar"); c.baseBackgroundColor = .white; c.baseForegroundColor = .black; c.cornerStyle = .capsule
        c.contentInsets = .init(top: 12, leading: 28, bottom: 12, trailing: 28)
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
        b.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(b)
        NSLayoutConstraint.activate([b.centerXAnchor.constraint(equalTo: view.centerXAnchor), b.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -28)])
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview?.frame = view.bounds }
    override func viewWillDisappear(_ a: Bool) { super.viewWillDisappear(a); q.async { if self.session.isRunning { self.session.stopRunning() } } }
    func metadataOutput(_ o: AVCaptureMetadataOutput, didOutput objs: [AVMetadataObject], from c: AVCaptureConnection) {
        guard !done, let s = (objs.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
        done = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss(animated: true) { self.onCode(s) }
    }
}
