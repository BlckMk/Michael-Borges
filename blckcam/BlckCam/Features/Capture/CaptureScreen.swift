import Observation
import RoomPlan
import SwiftUI
import UIKit

/// Estado da captura, compartilhado entre a tela SwiftUI e o controlador do RoomPlan.
@Observable
final class CaptureModel {
    enum Phase {
        case scanning
        case processing
        case review(CapturedRoom)
        case failed(String)
    }
    var phase: Phase = .scanning
    weak var controller: RoomCaptureViewController?
}

/// Tela de escaneamento do cômodo (RoomPlan + LiDAR).
struct CaptureScreen: View {
    let roomName: String
    /// Devolve o cômodo escaneado, ou nil se o usuário cancelou.
    let onFinish: (CapturedRoom?) -> Void

    @State private var model = CaptureModel()
    @State private var showTips = true

    var body: some View {
        ZStack {
            RoomCaptureRepresentable(model: model)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                HStack {
                    Button("Cancelar") {
                        model.controller?.stopSession()
                        onFinish(nil)
                    }
                    .buttonStyle(GhostButtonStyle(compact: true))
                    Spacer()
                    Text(roomName)
                        .font(.urb(16, .semibold))
                        .padding(.horizontal, 14).frame(minHeight: 38)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.horizontal, 18)

                Spacer()

                bottomPanel
                    .padding(.horizontal, 18)
                    .padding(.bottom, 8)
            }
        }
        .background(Color.black)
        .statusBarHidden()
    }

    @ViewBuilder private var bottomPanel: some View {
        switch model.phase {
        case .scanning:
            VStack(spacing: 12) {
                if showTips {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Dicas para um bom scan").font(.urb(15, .semibold))
                        Text("• Caminhe devagar e mantenha o iPhone na altura do peito.\n• Aponte para todas as paredes, cantos, portas e janelas.\n• Acenda as luzes e evite espelhos e vidros grandes.")
                            .font(.urb(14)).foregroundStyle(Color(hex: "#D6D6DC"))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .onTapGesture { withAnimation { showTips = false } }
                }
                Button {
                    model.controller?.finish()
                } label: {
                    Label("Concluir scan", systemImage: "checkmark")
                }
                .buttonStyle(AccentButtonStyle())
            }
        case .processing:
            HStack(spacing: 12) {
                ProgressView().tint(BC.acc)
                Text("Processando o modelo 3D…").font(.urb(16, .medium))
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(.ultraThinMaterial, in: Capsule())
        case .review(let room):
            VStack(spacing: 10) {
                Text("\(room.walls.count) paredes · \(room.doors.count) portas · \(room.windows.count) janelas · \(room.objects.count) móveis")
                    .font(.urb(14)).foregroundStyle(Color(hex: "#D6D6DC"))
                Button {
                    onFinish(room)
                } label: {
                    Label("Salvar cômodo", systemImage: "sparkle")
                }
                .buttonStyle(AccentButtonStyle())
                Button("Escanear de novo") { model.controller?.start() }
                    .buttonStyle(GhostButtonStyle(compact: true))
            }
        case .failed(let message):
            VStack(spacing: 10) {
                Text(message).font(.urb(15)).multilineTextAlignment(.center)
                Button("Tentar de novo") { model.controller?.start() }
                    .buttonStyle(AccentButtonStyle())
            }
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }
}

struct RoomCaptureRepresentable: UIViewControllerRepresentable {
    let model: CaptureModel
    func makeUIViewController(context: Context) -> RoomCaptureViewController {
        RoomCaptureViewController(model: model)
    }
    func updateUIViewController(_ vc: RoomCaptureViewController, context: Context) {}
}

/// Hospeda a `RoomCaptureView` da Apple, que já mostra as instruções e o modelo se formando.
final class RoomCaptureViewController: UIViewController, RoomCaptureViewDelegate {
    private var captureView: RoomCaptureView!
    private let model: CaptureModel
    private var running = false

    init(model: CaptureModel) {
        self.model = model
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) não é usado")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        captureView = RoomCaptureView(frame: view.bounds)
        captureView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        captureView.delegate = self
        view.addSubview(captureView)
        model.controller = self
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !running { start() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSession()
    }

    func start() {
        model.phase = .scanning
        running = true
        captureView.captureSession.run(configuration: RoomCaptureSession.Configuration())
    }

    /// Para o scan e pede o processamento do modelo final.
    func finish() {
        model.phase = .processing
        stopSession()
    }

    func stopSession() {
        guard running else { return }
        running = false
        captureView.captureSession.stop()
    }

    // MARK: RoomCaptureViewDelegate

    func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool {
        if let error {
            DispatchQueue.main.async {
                self.model.phase = .failed("Não deu para processar o scan: \(error.localizedDescription)")
            }
            return false
        }
        return true
    }

    func captureView(didPresent processedResult: CapturedRoom, error: Error?) {
        DispatchQueue.main.async {
            if let error {
                self.model.phase = .failed("Não deu para gerar o modelo: \(error.localizedDescription)")
            } else {
                self.model.phase = .review(processedResult)
            }
        }
    }
}
