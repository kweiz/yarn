import ARKit
import RealityKit
import SwiftUI
import UniformTypeIdentifiers

private enum StudioPattern: String, CaseIterable {
    case draft = "My pattern"
    case lily = "Flamingo Lily"
}

private enum PatternFiles {
    static let example = """
    P1: Round coaster
    R1: color[#E8B590], 6sc
    R2: 6sc2inc
    R3: 6(sc, sc2inc)
    """
    // Knotly's Flamingo Lily in US stitch notation. Its eight identical spike
    // rounds are written out so each round can be edited separately.
    static let lilyReference = URL(string: "https://www.knotly.com/projects/80acb148-b161-4d86-9b34-ef0097baefaa")!
    static let lily = """
    P1: Petal
    R1: color[#DF5E58], 10hdc
    R2: 10dc2inc
    R3: 2(3sc, sc2inc), 2(sc, sc2inc), 2(3sc, sc2inc)
    R4: 2(4sc, sc2inc), 2(2sc, sc2inc), 2(4sc, sc2inc)
    R5: 5sc, sc2inc, 2(2sc, sc2inc), 2(3sc, sc2inc), 2(2sc, sc2inc), sc2inc, 5sc
    R6: 6hdc, hdc2inc, 2(3hdc, hdc2inc), 2(4hdc, hdc2inc), 2(3hdc, hdc2inc), 7hdc
    R7: 7dc, 16dc2inc, tr, bk, 4ch, r[2], 3sl, tr, 16dc2inc, 7dc
    SEW: P1R6S3:S5-P1R6S45:S43

    P2: Flower spike
    R1: color[#F5C647], 6sc
    R2: 6sc
    R3: 6sc
    R4: 6sc
    R5: 6sc
    R6: 6sc
    R7: 6sc
    R8: 6sc

    MOUNT: P2R8 on P1R1
    """
    static let folder = URL.documentsDirectory.appending(path: "Yarn Models")
    static func destination(name: String, ext: String) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let safe = name.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }.joined(separator: "-")
        return folder.appending(path: "\(String(safe.prefix(48)))-\(UUID().uuidString.prefix(8)).\(ext)")
    }
}

struct PatternStudio: View {
    @AppStorage("studio.pattern") private var draft = PatternFiles.example
    @AppStorage("studio.flamingoLily") private var lily = PatternFiles.lily
    @AppStorage("studio.selection") private var selection = StudioPattern.draft
    private var code: String { selection == .lily ? lily : draft }
    @AppStorage("studio.latestModel") private var latest = ""
    @State private var model: Entity?
    @State private var renderedCode: String?
    @State private var exported: URL?
    @State private var status = ""
    @State private var busy = false
    @State private var job: Task<Void, Never>?
    @State private var token = UUID()
    @State private var title = "Pattern"
    @State private var finish: PreviewYarnFinish = .cotton
    @State private var renderedFinish: PreviewYarnFinish?
    @State private var showsGuide = false
    @FocusState private var editingCode: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if sizeClass == .regular {
                HStack(spacing: 20) {
                    editor.frame(maxWidth: 370)
                    preview
                }
            } else {
                ScrollView { VStack { preview.frame(height: 260); editor } }
            }
        }
        .padding()
        .navigationTitle("Pattern simulator")
        .onChange(of: selection) {
            token = UUID(); job?.cancel(); busy = false
            model = nil; renderedCode = nil; exported = nil; status = ""
        }
        .onDisappear { token = UUID(); job?.cancel(); busy = false }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Pattern", selection: $selection) {
                ForEach(StudioPattern.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            if selection == .lily {
                HStack {
                    Link("Compare with Knotly", destination: PatternFiles.lilyReference)
                    Spacer()
                    if lily != PatternFiles.lily {
                        Button("Restore example") { lily = PatternFiles.lily }
                    }
                }
                .font(.subheadline)
            }
            HStack {
                Text("Pattern code").font(.headline)
                Spacer()
                Button("Syntax", systemImage: "questionmark.circle") { showsGuide = true }
            }
            .sheet(isPresented: $showsGuide) {
                NavigationStack {
                    ScrollView {
                        Text("""
                        Start each piece with P1: Name and number joined rounds R1, R2, and so on. The first round uses a ring foundation.

                        Use sc, hdc, dc, tr, sl, or ch. A prefix repeats a stitch or a group. For example, 6(sc, sc2inc) consumes 12 stitches and makes 18.

                        Use sc2inc or inc for an increase and sc2tog or dec for a decrease. Set a yarn color with color[#DF5E58]. It carries forward until the next color change.

                        bk steps back one root. After making a chain, r[2] works back from the second chain from the hook.

                        For a seam, write SEW: P1R2S1:S3-P2R1S3:S1. Both ranges must contain the same number of stitches.

                        Use MOUNT: P2R8 on P1R1 to position two pieces face to face at the centres of those rounds. Mount bases before attaching other pieces to them.
                        """).frame(maxWidth: .infinity, alignment: .leading).padding()
                    }
                    .navigationTitle("Pattern syntax")
                    .toolbar { Button("Done") { showsGuide = false } }
                }
            }
            TextEditor(text: selection == .lily ? $lily : $draft)
                .focused($editingCode)
                .font(.system(.body, design: .monospaced))
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .frame(minHeight: 180)
                .overlay { RoundedRectangle(cornerRadius: 8).stroke(.secondary.opacity(0.35)) }
                .accessibilityLabel("Crochet pattern code")
            Picker("Yarn finish", selection: $finish) {
                ForEach(PreviewYarnFinish.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            HStack {
                Button("Run pattern", systemImage: "play.fill", action: run).buttonStyle(.borderedProminent)
                if busy { ProgressView() }
            }
            .disabled(busy)
            if !status.isEmpty { Text(status).font(.footnote).accessibilityLabel(status) }
            if let model, renderedCode == code, renderedFinish == finish {
                Button("Export model", systemImage: "square.and.arrow.down") { export(model) }
                    .buttonStyle(.bordered).disabled(busy)
                if let exported {
                    ShareLink(item: exported) { Label("Save or share file", systemImage: "square.and.arrow.up") }
                    NavigationLink("View in AR") { ExportedARView(initial: exported) }
                }
            } else if model != nil {
                Text("Run your changes to update the preview.").font(.footnote)
            }
        }
    }

    @ViewBuilder private var preview: some View {
        if let model {
            VStack(spacing: 6) {
                StudioOrbit(model: model).clipShape(.rect(cornerRadius: 16))
                Text("Drag to move. Drag with two fingers to rotate.").font(.footnote)
            }
        } else {
            ContentUnavailableView("Run a pattern to preview it", systemImage: "cube")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func run() {
        editingCode = false
        let source = code
        let selectedFinish = finish
        let exampleTitle = selection == .lily ? StudioPattern.lily.rawValue : nil
        let id = UUID()
        token = id; busy = true; status = "Simulating stitches…"; exported = nil
        job = Task {
            do {
                let worker = Task.detached(priority: .userInitiated) {
                    let program = try CrochetProgram.compile(source)
                    return (try program.simulate(), program.nodes.count, program.rounds.count,
                            program.parts.sorted { $0.key < $1.key }.first?.value ?? "Pattern")
                }
                let (surfaces, stitches, rounds, name) = try await withTaskCancellationHandler {
                    try await worker.value
                } onCancel: { worker.cancel() }
                guard token == id else { return }
                model = try patternEntity(surfaces, finish: selectedFinish)
                renderedFinish = selectedFinish
                renderedCode = source; title = exampleTitle ?? name
                status = "\(rounds) rounds · \(stitches) stitches"
            } catch {
                guard token == id else { return }
                status = error.localizedDescription
            }
            if token == id { busy = false }
        }
    }

    private func export(_ model: Entity) {
        busy = true
        let id = UUID()
        token = id
        job = Task {
            do {
                let url = try PatternFiles.destination(name: title, ext: "reality")
                try await model.write(to: url)
                _ = try await Entity(contentsOf: url)
                guard token == id else { return }
                latest = url.lastPathComponent; exported = url
                status = "Saved \(url.lastPathComponent)"
            } catch {
                guard token == id else { return }
                status = error.localizedDescription
            }
            busy = false
        }
    }
}

private struct StudioOrbit: UIViewRepresentable {
    let model: Entity
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        context.coordinator.setup(view)
        return view
    }
    func updateUIView(_ view: ARView, context: Context) { context.coordinator.display(model) }

    final class Coordinator: NSObject {
        let anchor = AnchorEntity(world: .zero)
        let pivot = Entity()
        let camera = PerspectiveCamera()
        let keyLight = DirectionalLight()
        var source: Entity?
        var displayed: Entity?
        var yaw: Float = 1.36, pitch: Float = 0.80, radius: Float = 0.1
        var panInCamera = SIMD3<Float>.zero
        func setup(_ view: ARView) {
            view.environment.background = .color(UIColor(red: 0.095, green: 0.12, blue: 0.15, alpha: 1))
            anchor.addChild(camera)
            anchor.addChild(pivot)
            camera.camera.near = 0.0005
            for (light, point, intensity) in [(keyLight, SIMD3<Float>(1,2,2), Float(1800)),
                                               (DirectionalLight(), SIMD3<Float>(-1,1,-1), Float(550))] {
                light.light.intensity = intensity
                light.look(at: .zero, from: point, relativeTo: nil)
                anchor.addChild(light)
            }
            view.scene.addAnchor(anchor)
            let pan = UIPanGestureRecognizer(target: self, action: #selector(drag(_:)))
            pan.maximumNumberOfTouches = 1
            view.addGestureRecognizer(pan)
            let orbit = UIPanGestureRecognizer(target: self, action: #selector(orbit(_:)))
            orbit.minimumNumberOfTouches = 2
            orbit.maximumNumberOfTouches = 2
            view.addGestureRecognizer(orbit)
        }
        func display(_ entity: Entity) {
            guard source !== entity else { return }
            source = entity
            displayed?.removeFromParent()
            let clone = entity.clone(recursive: true)
            let bounds = clone.visualBounds(relativeTo: clone)
            clone.position = -bounds.center
            radius = max(0.015, simd_length(bounds.extents) * 1.4)
            var shadow = DirectionalLightComponent.Shadow()
            shadow.shadowProjection = .automatic(maximumDistance: 4 * radius)
            keyLight.shadow = shadow
            panInCamera = .zero
            pivot.addChild(clone); displayed = clone
            updateCamera()
        }
        @objc func drag(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view as? ARView,
                  let centre = view.project(pivot.position(relativeTo: nil)) else { return }
            let delta = gesture.translation(in: view)
            gesture.setTranslation(.zero, in: view)
            let bounds = view.bounds
            let target = CGPoint(x: min(bounds.maxX, max(bounds.minX, centre.x + delta.x)),
                                 y: min(bounds.maxY, max(bounds.minY, centre.y + delta.y)))
            guard let ray = view.ray(through: target) else { return }
            // Intersect the screen ray at the same camera depth on every drag.
            let origin = camera.convert(position: ray.origin, from: nil)
            let direction = camera.convert(direction: ray.direction, from: nil)
            guard direction.z < -0.0001 else { return }
            let point = origin + direction * ((-radius - origin.z) / direction.z)
            panInCamera = [point.x, point.y, 0]
            pivot.position = camera.convert(direction: panInCamera, to: anchor)
        }
        @objc func orbit(_ gesture: UIPanGestureRecognizer) {
            let d = gesture.translation(in: gesture.view)
            gesture.setTranslation(.zero, in: gesture.view)
            yaw -= Float(d.x) * 0.012
            pitch = min(1.54, max(-1.54, pitch + Float(d.y) * 0.012))
            updateCamera()
        }
        func updateCamera() {
            camera.look(at: .zero, from: SIMD3<Float>(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch)) * radius, relativeTo: nil)
            pivot.position = camera.convert(direction: panInCamera, to: anchor)
        }
    }
}

struct ExportedARView: View {
    var initial: URL?
    @AppStorage("studio.latestModel") private var latest = ""
    @Environment(\.isYarnTabActive) private var active
    @State private var selection: URL?
    @State private var picking = false
    @State private var entity: Entity?
    @State private var message = ""
    private var file: URL? {
        selection ?? initial ?? (latest.isEmpty ? nil : PatternFiles.folder.appending(path: latest))
    }
    var body: some View {
        VStack {
            if let entity, active, ARWorldTrackingConfiguration.isSupported {
                FilePlacement(entity: entity).id(ObjectIdentifier(entity))
                Text("Tap a surface to place the model. Drag it along the surface to move it.").font(.footnote)
            } else {
                ContentUnavailableView(file == nil ? "Choose an exported model" : "Model preview",
                                       systemImage: "arkit", description: Text(message))
            }
            Button("Open model file", systemImage: "folder") { picking = true }
                .buttonStyle(.bordered).padding()
        }
        .navigationTitle("View in AR")
        .task(id: active ? file : nil) {
            entity = nil
            guard active, let file else { return }
            do {
                message = "Loading \(file.lastPathComponent)…"
                let loaded = try await Entity(contentsOf: file)
                try Task.checkCancellation()
                entity = loaded
                message = ARWorldTrackingConfiguration.isSupported ? "" : "AR requires a device with world tracking."
            } catch { if !Task.isCancelled { message = error.localizedDescription } }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.usdz, UTType(filenameExtension: "reality") ?? .data]) { result in
            do {
                let source = try result.get()
                let access = source.startAccessingSecurityScopedResource()
                defer { if access { source.stopAccessingSecurityScopedResource() } }
                let target = try PatternFiles.destination(name: source.deletingPathExtension().lastPathComponent, ext: source.pathExtension)
                try FileManager.default.copyItem(at: source, to: target)
                selection = target
            } catch { message = error.localizedDescription }
        }
    }
}

private struct FilePlacement: UIViewRepresentable {
    let entity: Entity
    func makeCoordinator() -> Coordinator { Coordinator(entity: entity) }
    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        view.session.run(config)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.place(_:)))
        let drag = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.drag(_:)))
        drag.maximumNumberOfTouches = 1
        tap.require(toFail: drag)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(drag)
        return view
    }
    func updateUIView(_ view: ARView, context: Context) {}
    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) { view.session.pause() }
    final class Coordinator: NSObject {
        let placement = Entity()
        var anchor: AnchorEntity?
        var grab: (height: Float, offset: SIMD3<Float>)?
        init(entity: Entity) {
            super.init()
            let model = entity.clone(recursive: true)
            placement.addChild(model)
            let bounds = model.visualBounds(relativeTo: placement)
            model.position -= [bounds.center.x, bounds.min.y, bounds.center.z]
            let size = simd_max(bounds.extents, SIMD3<Float>(repeating: 0.001))
            let shape = ShapeResource.generateBox(size: size)
                .offsetBy(translation: [0, bounds.extents.y * 0.5, 0])
            placement.components.set(CollisionComponent(shapes: [shape]))
        }
        @objc func place(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? ARView,
                  let hit = view.raycast(from: gesture.location(in: view), allowing: .estimatedPlane, alignment: .horizontal).first else { return }
            anchor?.removeFromParent()
            let next = AnchorEntity(world: hit.worldTransform)
            placement.position = .zero
            next.addChild(placement); view.scene.addAnchor(next); anchor = next
        }
        @objc func drag(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view as? ARView, anchor != nil else { return }
            let location = gesture.location(in: view)
            switch gesture.state {
            case .began:
                grab = nil
                let delta = gesture.translation(in: view)
                let start = CGPoint(x: location.x - delta.x, y: location.y - delta.y)
                guard let hit = view.hitTest(start, query: .all).first(where: { $0.entity === placement }) else { return }
                grab = (hit.position.y, placement.position(relativeTo: nil) - hit.position)
                fallthrough
            case .changed, .ended:
                defer { if gesture.state == .ended { grab = nil } }
                guard let grab, let ray = view.ray(through: location),
                      abs(ray.direction.y) > 0.001 else { return }
                let distance = (grab.height - ray.origin.y) / ray.direction.y
                guard distance > 0 else { return }
                placement.setPosition(ray.origin + ray.direction * distance + grab.offset, relativeTo: nil)
            default:
                grab = nil
            }
        }
    }
}
