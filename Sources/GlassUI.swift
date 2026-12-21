import AppKit
import QuartzCore

/// Keep AppKit in charge of frames, anchors and hit testing. Only the presentation moves.
enum GlassMotion {
    static var enabled: Bool {
        #if LAUNCHPAD_TEST
        return false
        #else
        return !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #endif
    }

    static func centered(_ layer: CALayer, scale: CGFloat, offsetY: CGFloat = 0) -> CATransform3D {
        // Transform coordinates are relative to the layer's actual anchor, even for flipped views.
        let x = layer.bounds.width * (0.5 - layer.anchorPoint.x)
        let y = layer.bounds.height * (0.5 - layer.anchorPoint.y)
        let origin = CATransform3DMakeTranslation(x, y + offsetY, 0)
        return CATransform3DTranslate(CATransform3DScale(origin, scale, scale, 1), -x, -y, 0)
    }

    static func animate(_ duration: TimeInterval, curve: CAMediaTimingFunctionName = .easeOut,
                        changes: () -> Void, completion: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = enabled ? duration : 0
            context.timingFunction = CAMediaTimingFunction(name: curve)
            changes()
        }, completionHandler: completion)
    }

    static func crossfade(_ view: NSView, duration: TimeInterval = 0.18) {
        guard enabled, view.window != nil else { return }
        view.wantsLayer = true
        let transition = CATransition()
        transition.type = .fade
        transition.duration = duration
        transition.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        view.layer?.add(transition, forKey: "transition")
    }

    private static func add(_ animation: CAAnimation, to layer: CALayer, key: String, delay: TimeInterval) {
        if delay > 0 {
            animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + delay
            animation.fillMode = .backwards
        }
        layer.add(animation, forKey: key)
    }

    static func enter(_ view: NSView, scale: CGFloat = 0.965, drop: CGFloat = 7,
                      delay: TimeInterval = 0, fade: TimeInterval = 0.16) {
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        let reversing = layer.animation(forKey: "exit") != nil
        let current = reversing ? layer.presentation() : nil
        layer.removeAnimation(forKey: "exit")
        guard enabled else { return }
        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = current?.opacity ?? 0
        opacity.toValue = 1
        opacity.duration = fade
        opacity.timingFunction = CAMediaTimingFunction(name: .easeOut)
        add(opacity, to: layer, key: "entrance", delay: delay)
        let dy = view.superview?.isFlipped == true ? drop : -drop
        spring(layer, from: current?.transform ?? centered(layer, scale: scale, offsetY: dy), delay: delay)
    }

    @discardableResult
    static func exit(_ view: NSView, completion: @escaping () -> Void) -> DispatchWorkItem? {
        guard enabled, let layer = view.layer else { completion(); return nil }
        let current = layer.presentation() ?? layer
        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = current.opacity
        opacity.toValue = 0
        let shrink = CABasicAnimation(keyPath: "transform")
        shrink.fromValue = NSValue(caTransform3D: current.transform)
        shrink.toValue = NSValue(caTransform3D: centered(layer, scale: 0.965))
        let group = CAAnimationGroup()
        group.animations = [opacity, shrink]
        group.duration = 0.16
        group.timingFunction = CAMediaTimingFunction(name: .easeIn)
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        layer.removeAnimation(forKey: "entrance")
        layer.removeAnimation(forKey: "settle")
        layer.add(group, forKey: "exit")
        // Core Animation may suspend callbacks for occluded windows. Keep cleanup bounded.
        let work = DispatchWorkItem(block: completion)
        DispatchQueue.main.asyncAfter(deadline: .now() + group.duration, execute: work)
        return work
    }

    static func spring(_ layer: CALayer, from: CATransform3D, to: CATransform3D = CATransform3DIdentity,
                       delay: TimeInterval = 0) {
        guard enabled else { return }
        let animation = CASpringAnimation(keyPath: "transform")
        animation.mass = 1
        animation.stiffness = 820
        animation.damping = 52
        animation.duration = 0.25
        animation.fromValue = NSValue(caTransform3D: from)
        animation.toValue = NSValue(caTransform3D: to)
        add(animation, to: layer, key: "settle", delay: delay)
    }

    static func feedback(_ layer: CALayer, scale: CGFloat) {
        let target = centered(layer, scale: enabled ? scale : 1)
        guard !CATransform3DEqualToTransform(layer.transform, target) else { return }
        let current = layer.presentation()?.transform ?? layer.transform
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = target
        CATransaction.commit()
        layer.removeAnimation(forKey: "settle")
        spring(layer, from: current, to: target)
    }

    static func shade(_ layer: CALayer, color: NSColor, pressed: Bool) {
        let old = layer.presentation()?.backgroundColor ?? layer.backgroundColor ?? NSColor.clear.cgColor
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.backgroundColor = color.cgColor
        CATransaction.commit()
        guard enabled else { return }
        let fill = CABasicAnimation(keyPath: "backgroundColor")
        fill.fromValue = old
        fill.toValue = layer.backgroundColor
        fill.duration = pressed ? 0.075 : 0.16
        fill.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(fill, forKey: "shade")
    }

    static func breathe(_ layer: CALayer?, active: Bool, low: Float = 0.62, delay: TimeInterval = 0) {
        guard let layer else { return }
        guard active, enabled else {
            layer.removeAnimation(forKey: "breathing")
            return
        }
        guard layer.animation(forKey: "breathing") == nil else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = low
        pulse.duration = 0.88
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + delay
        layer.add(pulse, forKey: "breathing")
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// Native Liquid Glass surface using NSGlassEffectView on macOS 26+ with refined NSVisualEffectView fallback on macOS 13–15.
final class GlassSurfaceView: NSView {
    let contentContainer = NSView()
    private let cornerRadiusValue: CGFloat
    private let fallbackEffectView: NSVisualEffectView?
    private let glassBackdrop: NSView?

    init(
        cornerRadius: CGFloat = 16,
        fallbackMaterial: NSVisualEffectView.Material = .hudWindow
    ) {
        self.cornerRadiusValue = cornerRadius
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.translatesAutoresizingMaskIntoConstraints = false
            glass.cornerRadius = cornerRadius
            glass.style = .regular
            self.glassBackdrop = glass
            self.fallbackEffectView = nil
        } else {
            let vev = NSVisualEffectView()
            vev.translatesAutoresizingMaskIntoConstraints = false
            vev.material = fallbackMaterial
            vev.blendingMode = .withinWindow
            vev.state = .active
            vev.wantsLayer = true
            vev.layer?.cornerRadius = cornerRadius
            vev.layer?.cornerCurve = .continuous
            vev.layer?.masksToBounds = true
            self.fallbackEffectView = vev
            self.glassBackdrop = nil
        }
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        updateLayer()

        contentContainer.translatesAutoresizingMaskIntoConstraints = false
        if #available(macOS 26.0, *), let glass = glassBackdrop as? NSGlassEffectView {
            addSubview(glass)
            glass.contentView = contentContainer
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: trailingAnchor),
                glass.topAnchor.constraint(equalTo: topAnchor),
                glass.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        } else if let vev = fallbackEffectView {
            addSubview(vev)
            vev.addSubview(contentContainer)
            NSLayoutConstraint.activate([
                vev.leadingAnchor.constraint(equalTo: leadingAnchor),
                vev.trailingAnchor.constraint(equalTo: trailingAnchor),
                vev.topAnchor.constraint(equalTo: topAnchor),
                vev.bottomAnchor.constraint(equalTo: bottomAnchor),
                contentContainer.leadingAnchor.constraint(equalTo: vev.leadingAnchor),
                contentContainer.trailingAnchor.constraint(equalTo: vev.trailingAnchor),
                contentContainer.topAnchor.constraint(equalTo: vev.topAnchor),
                contentContainer.bottomAnchor.constraint(equalTo: vev.bottomAnchor),
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func updateLayer() {
        if #available(macOS 26.0, *) {
            layer?.borderWidth = 0
        } else {
            let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            layer?.borderWidth = 0.75
            layer?.borderColor = (isDark ? NSColor.white.withAlphaComponent(0.14) : NSColor.black.withAlphaComponent(0.08)).cgColor
        }
    }
}

/// Compact semantic status badge pill.
final class GlassBadgePill: NSView {
    private let label = NSTextField(labelWithString: "")
    private var tintColor: NSColor
    private(set) var isLoading = false

    init(text: String, tint: NSColor, fontSize: CGFloat = 10.5) {
        self.tintColor = tint
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 9
        layer?.cornerCurve = .continuous

        label.wantsLayer = true
        label.translatesAutoresizingMaskIntoConstraints = false
        label.stringValue = text
        label.font = .systemFont(ofSize: fontSize, weight: .semibold)
        label.textColor = tint
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 2.5),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2.5),
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        updateLayer()
        needsDisplay = true
    }

    override var wantsUpdateLayer: Bool { true }

    required init?(coder: NSCoder) { fatalError() }

    func setLoading(_ isLoading: Bool) {
        self.isLoading = isLoading
        GlassMotion.breathe(label.layer, active: isLoading)
    }

    @discardableResult
    func update(text: String, tint: NSColor, width: ClosedRange<CGFloat>, centered: Bool = false) -> CGFloat {
        guard text != label.stringValue || tint != tintColor else { return frame.width }
        GlassMotion.crossfade(self)
        label.stringValue = text
        label.textColor = tint
        tintColor = tint
        needsDisplay = true
        updateLayer()
        var target = frame
        let natural = ceil(label.intrinsicContentSize.width) + (centered ? 28 : 22)
        target.size.width = min(width.upperBound, max(width.lowerBound, natural))
        if centered { target.origin.x = (frame.midX - target.width / 2).rounded() }
        if GlassMotion.enabled {
            GlassMotion.animate(0.22) { self.animator().frame = target }
        } else {
            frame = target
        }
        return target.width
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
        updateLayer()
    }

    override func updateLayer() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = tintColor.withAlphaComponent(isDark ? 0.22 : 0.12).cgColor
        layer?.borderWidth = 0.5
        layer?.borderColor = tintColor.withAlphaComponent(isDark ? 0.36 : 0.22).cgColor
    }
}
