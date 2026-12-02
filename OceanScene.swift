import SpriteKit
import UIKit

final class OceanScene: SKScene {
    weak var gameState: GameState?
    var onPhotoCaptured: ((PhotoRecord) -> Void)?
    var onOutOfOxygen: (() -> Void)?

    private var bathysphereNode: SKNode!
    private var spotlightLight: SKLightNode?
    private var darknessOverlay: SKShapeNode!
    private var spotlightCircle: SKShapeNode!
    private var aimReticle: SKShapeNode!
    private var flashNode: SKSpriteNode!

    // Virtual joystick state
    private var joystickBase: SKShapeNode!
    private var joystickKnob: SKShapeNode!
    private var joystickTouch: UITouch?
    private var joystickVector: CGVector = .zero
    private let joystickRadius: CGFloat = 54.0

    // Fish tracking
    private struct ActiveFish {
        let node: SKNode
        let species: FishSpecies
        var velocity: CGVector
        var turnTimer: TimeInterval
        var baseY: CGFloat
    }
    private var activeFish: [ActiveFish] = []
    private var spawnTimer: TimeInterval = 0.0
    private var lastUpdateTime: TimeInterval = 0.0
    private var outOfOxygenTriggered = false

    // World coordinate scale: 12 pixels per meter of depth below surface line (y = 0 is surface)
    private let pixelsPerMeter: CGFloat = 12.0
    private let maxWorldDepthMeters: Int = 1800

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.05, green: 0.28, blue: 0.46, alpha: 1.0)
        setupEnvironment()
        setupBathysphere()
        setupCameraAndHUD()
        seedInitialFish()
    }

    private func setupEnvironment() {
        // Subtle floating marine snow / bubbles
        for i in 0..<36 {
            let speck = SKShapeNode(circleOfRadius: CGFloat((i % 3) + 1) * 1.1)
            speck.fillColor = SKColor.white.withAlphaComponent(0.22)
            speck.strokeColor = .clear
            speck.position = CGPoint(
                x: CGFloat.random(in: -420...420),
                y: CGFloat.random(in: -900...80)
            )
            speck.zPosition = 2
            addChild(speck)
        }
    }

    private func setupBathysphere() {
        let container = SKNode()
        container.position = CGPoint(x: 0, y: -40)
        container.zPosition = 10

        // Top tow cable / ballast cap
        let cap = SKShapeNode(rectOf: CGSize(width: 22, height: 10), cornerRadius: 3)
        cap.fillColor = SKColor(red: 0.92, green: 0.68, blue: 0.16, alpha: 1.0)
        cap.strokeColor = SKColor.black.withAlphaComponent(0.5)
        cap.lineWidth = 1.5
        cap.position = CGPoint(x: 0, y: 24)
        container.addChild(cap)

        // Main spherical hull
        let hull = SKShapeNode(circleOfRadius: 24)
        hull.fillColor = SKColor(red: 0.96, green: 0.76, blue: 0.20, alpha: 1.0)
        hull.strokeColor = SKColor(red: 0.20, green: 0.24, blue: 0.28, alpha: 1.0)
        hull.lineWidth = 3.0
        container.addChild(hull)

        // Observation viewport porthole
        let glass = SKShapeNode(circleOfRadius: 11)
        glass.fillColor = SKColor(red: 0.68, green: 0.94, blue: 1.0, alpha: 0.92)
        glass.strokeColor = SKColor(red: 0.18, green: 0.22, blue: 0.26, alpha: 1.0)
        glass.lineWidth = 2.5
        glass.position = CGPoint(x: 8, y: 2)
        container.addChild(glass)

        // Rear thruster fin
        let fin = SKShapeNode(path: {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -22, y: 8))
            p.lineTo: CGPoint(x: -34, y: 16)
            p.lineTo: CGPoint(x: -34, y: -12)
            p.lineTo: CGPoint(x: -22, y: -6)
            p.closeSubpath()
            return p
        }())
        fin.fillColor = SKColor(red: 0.85, green: 0.34, blue: 0.24, alpha: 1.0)
        fin.strokeColor = .clear
        container.addChild(fin)

        bathysphereNode = container
        addChild(container)
    }

    private func setupCameraAndHUD() {
        let cam = SKCameraNode()
        cam.position = bathysphereNode.position
        cam.zPosition = 50
        addChild(cam)
        camera = cam

        // Darkness veil attached to camera so depth darkening covers viewport smoothly
        let veilSize = CGSize(width: 1600, height: 1600)
        darknessOverlay = SKShapeNode(rectOf: veilSize)
        darknessOverlay.fillColor = SKColor.black.withAlphaComponent(0.0)
        darknessOverlay.strokeColor = .clear
        darknessOverlay.zPosition = 30
        cam.addChild(darknessOverlay)

        // Soft searchlight glow ring around bathysphere in deeper water
        let radius = gameState?.spotlightRadius ?? 135.0
        spotlightCircle = SKShapeNode(circleOfRadius: radius)
        spotlightCircle.fillColor = SKColor(red: 0.78, green: 0.95, blue: 1.0, alpha: 0.08)
        spotlightCircle.strokeColor = SKColor(red: 0.82, green: 0.96, blue: 1.0, alpha: 0.28)
        spotlightCircle.lineWidth = 1.5
        spotlightCircle.zPosition = 31
        cam.addChild(spotlightCircle)

        // Camera framing reticle ahead of bathysphere
        aimReticle = SKShapeNode(rectOf: CGSize(width: 120, height: 84), cornerRadius: 10)
        aimReticle.strokeColor = SKColor.white.withAlphaComponent(0.55)
        aimReticle.lineWidth = 1.5
        aimReticle.fillColor = SKColor.white.withAlphaComponent(0.04)
        aimReticle.zPosition = 32
        cam.addChild(aimReticle)

        // Camera flash overlay
        flashNode = SKSpriteNode(color: .white, size: CGSize(width: 1600, height: 1600))
        flashNode.alpha = 0.0
        flashNode.zPosition = 60
        cam.addChild(flashNode)

        // Left-side virtual thumbstick
        joystickBase = SKShapeNode(circleOfRadius: joystickRadius)
        joystickBase.fillColor = SKColor.white.withAlphaComponent(0.10)
        joystickBase.strokeColor = SKColor.white.withAlphaComponent(0.35)
        joystickBase.lineWidth = 2.0
        joystickBase.zPosition = 45
        cam.addChild(joystickBase)

        joystickKnob = SKShapeNode(circleOfRadius: 22)
        joystickKnob.fillColor = SKColor.white.withAlphaComponent(0.45)
        joystickKnob.strokeColor = .white
        joystickKnob.lineWidth = 1.5
        joystickKnob.zPosition = 46
        cam.addChild(joystickKnob)

        layoutJoystick()
    }

    private func layoutJoystick() {
        let halfW = size.width * 0.5
        let halfH = size.height * 0.5
        let basePos = CGPoint(x: -halfW + 96, y: -halfH + 110)
        joystickBase.position = basePos
        joystickKnob.position = basePos
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if joystickBase != nil {
            layoutJoystick()
        }
    }

    private func seedInitialFish() {
        for _ in 0..<10 {
            spawnFish(nearDepth: max(10, currentDepthMeters() + Int.random(in: -15...45)))
        }
    }

    private func currentDepthMeters() -> Int {
        let raw = max(0, Int((-bathysphereNode.position.y) / pixelsPerMeter))
        return min(maxWorldDepthMeters, raw)
    }

    func triggerCameraShutter() {
        guard let state = gameState, state.isDiving else { return }

        // Camera flash animation
        flashNode.removeAllActions()
        flashNode.alpha = 0.85
        flashNode.run(SKAction.fadeOut(withDuration: 0.18))

        let depth = currentDepthMeters()
        let reticleWorldPos = convert(aimReticle.position, from: camera!)
        let captureRect = CGRect(
            x: reticleWorldPos.x - 85,
            y: reticleWorldPos.y - 62,
            width: 170,
            height: 124
        )

        // Find highest-value fish inside or very close to the camera frame
        var bestCandidate: (fish: ActiveFish, distance: CGFloat)? = nil
        for item in activeFish {
            let pos = item.node.position
            let expanded = captureRect.insetBy(dx: -24, dy: -24)
            if expanded.contains(pos) {
                let dist = hypot(pos.x - reticleWorldPos.x, pos.y - reticleWorldPos.y)
                if let currentBest = bestCandidate {
                    let scoreNew = CGFloat(item.species.photoPayout) - dist * 0.8
                    let scoreOld = CGFloat(currentBest.fish.species.photoPayout) - currentBest.distance * 0.8
                    if scoreNew > scoreOld {
                        bestCandidate = (item, dist)
                    }
                } else {
                    bestCandidate = (item, dist)
                }
            }
        }

        if let match = bestCandidate {
            let directHit = match.distance <= 55.0
            let record = state.recordPhoto(species: match.fish.species, depthMeters: depth, directHit: directHit)
            onPhotoCaptured?(record)

            // Brief highlight pulse on photographed fish
            match.fish.node.run(SKAction.sequence([
                SKAction.scale(to: 1.35, duration: 0.08),
                SKAction.scale(to: 1.0, duration: 0.12)
            ]))
        } else {
            state.showBanner("No specimen in frame — aim at a fish and snap!")
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let camPos = touch.location(in: camera!)
        // Left half of screen controls virtual joystick
        if camPos.x < 40 && joystickTouch == nil {
            joystickTouch = touch
            updateJoystickKnob(camLocation: camPos)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = joystickTouch, touches.contains(touch) else { return }
        let camPos = touch.location(in: camera!)
        updateJoystickKnob(camLocation: camPos)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = joystickTouch, touches.contains(touch) {
            resetJoystick()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let touch = joystickTouch, touches.contains(touch) {
            resetJoystick()
        }
    }

    private func updateJoystickKnob(camLocation: CGPoint) {
        let base = joystickBase.position
        let dx = camLocation.x - base.x
        let dy = camLocation.y - base.y
        let dist = hypot(dx, dy)
        if dist > 0.001 {
            let clamped = min(dist, joystickRadius)
            let nx = dx / dist
            let ny = dy / dist
            joystickKnob.position = CGPoint(x: base.x + nx * clamped, y: base.y + ny * clamped)
            joystickVector = CGVector(dx: nx * (clamped / joystickRadius), dy: ny * (clamped / joystickRadius))
        }
    }

    private func resetJoystick() {
        joystickTouch = nil
        joystickKnob.position = joystickBase.position
        joystickVector = .zero
    }

    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 { lastUpdateTime = currentTime }
        let dt = min(0.05, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime

        guard let state = gameState else { return }

        // Move bathysphere
        let baseSpeed: CGFloat = 195.0 * state.thrusterSpeedMultiplier
        var vx = joystickVector.dx * baseSpeed
        var vy = joystickVector.dy * baseSpeed

        // Gentle buoyancy / surface stop
        if bathysphereNode.position.y > -24 {
            bathysphereNode.position.y = -24
            if vy > 0 { vy = 0 }
        }
        let maxWorldY = -CGFloat(maxWorldDepthMeters) * pixelsPerMeter
        if bathysphereNode.position.y < maxWorldY {
            bathysphereNode.position.y = maxWorldY
            if vy < 0 { vy = 0 }
        }
        bathysphereNode.position.x = max(-360, min(360, bathysphereNode.position.x + vx * dt))
        bathysphereNode.position.y += vy * dt

        // Flip hull horizontally to match movement direction
        if abs(vx) > 8 {
            bathysphereNode.xScale = vx >= 0 ? 1.0 : -1.0
        }

        // Update depth & deepest record
        let depth = currentDepthMeters()
        state.currentDepthMeters = depth
        if depth > state.deepestReachMeters {
            state.deepestReachMeters = depth
        }

        // Oxygen consumption when underwater
        if state.isDiving && depth > 2 {
            // Slightly faster drain at extreme depths
            let depthDrainFactor = 1.0 + Double(depth) / 1400.0
            let drainRate = 2.4 * depthDrainFactor
            state.currentOxygen = max(0.0, state.currentOxygen - drainRate * dt)

            if state.currentOxygen <= 0.0 && !outOfOxygenTriggered {
                outOfOxygenTriggered = true
                state.endDive(reason: "Oxygen depleted! Emergency winch surfaced bathysphere.")
                onOutOfOxygen?()
            }
        } else if !state.isDiving {
            outOfOxygenTriggered = false
            state.currentOxygen = min(state.maxOxygen, state.currentOxygen + 28.0 * dt)
        }

        // Smooth camera follow & depth darkness progression
        camera?.position = bathysphereNode.position
        let depthRatio = min(1.0, CGFloat(depth) / 1250.0)
        // Darkens from clear blue (0.05) toward pitch abyssal black (0.90)
        darknessOverlay.fillColor = SKColor.black.withAlphaComponent(0.05 + depthRatio * 0.85)

        // Update searchlight radius & position relative to hull facing
        let facing: CGFloat = bathysphereNode.xScale >= 0 ? 1.0 : -1.0
        let lightRadius = state.spotlightRadius
        spotlightCircle.path = CGPath(ellipseIn: CGRect(x: -lightRadius, y: -lightRadius, width: lightRadius * 2, height: lightRadius * 2), transform: nil)
        spotlightCircle.position = CGPoint(x: facing * 34, y: 0)
        aimReticle.position = CGPoint(x: facing * 78, y: 4)

        // Update fish movement & visibility
        updateFish(dt: dt, currentDepth: depth)

        spawnTimer += dt
        if spawnTimer >= 1.1 && activeFish.count < 16 {
            spawnTimer = 0
            spawnFish(nearDepth: depth + Int.random(in: -40...120))
        }
    }

    private func spawnFish(nearDepth targetDepth: Int) {
        let clampedDepth = max(5, min(maxWorldDepthMeters, targetDepth))
        let pool = FishSpecies.eligibleSpecies(forDepth: clampedDepth)
        guard let species = pool.randomElement() else { return }

        let node = buildFishNode(species: species)
        let startFromLeft = Bool.random()
        let xPos: CGFloat = startFromLeft ? CGFloat.random(in: -340 ... -120) : CGFloat.random(in: 120 ... 340)
        let yPos: CGFloat = -CGFloat(clampedDepth) * pixelsPerMeter + CGFloat.random(in: -55...55)

        node.position = CGPoint(x: xPos, y: yPos)
        let dir: CGFloat = startFromLeft ? 1.0 : -1.0
        node.xScale = dir
        let speed = species.speed * CGFloat.random(in: 0.8...1.2)
        let vel = CGVector(dx: dir * speed, dy: CGFloat.random(in: -14...14))

        addChild(node)
        activeFish.append(ActiveFish(
            node: node,
            species: species,
            velocity: vel,
            turnTimer: Double.random(in: 1.5...4.0),
            baseY: yPos
        ))
    }

    private func buildFishNode(species: FishSpecies) -> SKNode {
        let parent = SKNode()
        parent.zPosition = 8

        let c = species.rarity.baseColor
        let bodyColor = SKColor(red: c.r, green: c.g, blue: c.b, alpha: 1.0)

        let body: SKShapeNode
        switch species.silhouette {
        case .dartFish:
            body = SKShapeNode(ellipseOf: CGSize(width: 28, height: 12))
        case .reefBream:
            body = SKShapeNode(ellipseOf: CGSize(width: 26, height: 18))
        case .lanternAngler:
            body = SKShapeNode(circleOfRadius: 14)
        case .glassRibbon:
            body = SKShapeNode(rectOf: CGSize(width: 44, height: 7), cornerRadius: 3.5)
        case .trenchLeviathan:
            body = SKShapeNode(ellipseOf: CGSize(width: 58, height: 22))
        }
        body.fillColor = bodyColor
        body.strokeColor = SKColor.white.withAlphaComponent(0.45)
        body.lineWidth = 1.2
        parent.addChild(body)

        // Tail fin
        let tail = SKShapeNode(path: {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -12, y: 0))
            p.addLineTo(to: CGPoint(x: -22, y: 8))
            p.addLineTo(to: CGPoint(x: -22, y: -8))
            p.closeSubpath()
            return p
        }())
        tail.fillColor = bodyColor.withAlphaComponent(0.85)
        tail.strokeColor = .clear
        parent.addChild(tail)

        // Eye
        let eye = SKShapeNode(circleOfRadius: 2.5)
        eye.fillColor = .white
        eye.strokeColor = .clear
        eye.position = CGPoint(x: 9, y: 2)
        parent.addChild(eye)

        // Bioluminescent lure/glow for deeper/rarer fish
        if species.bioluminescent {
            let glow = SKShapeNode(circleOfRadius: 4.5)
            glow.fillColor = SKColor(red: 0.55, green: 1.0, blue: 0.88, alpha: 0.95)
            glow.strokeColor = .clear
            glow.position = CGPoint(x: 15, y: 8)
            parent.addChild(glow)
        }

        return parent
    }

    private func updateFish(dt: TimeInterval, currentDepth: Int) {
        let minKeepY = -CGFloat(max(120, currentDepth + 220)) * pixelsPerMeter
        let maxKeepY = -CGFloat(max(0, currentDepth - 220)) * pixelsPerMeter

        for i in stride(from: activeFish.count - 1, through: 0, by: -1) {
            var item = activeFish[i]
            item.turnTimer -= dt

            item.node.position.x += item.velocity.dx * dt
            item.node.position.y += item.velocity.dy * dt + sin(CGFloat(item.turnTimer) * 4.0) * 14.0 * dt

            if item.node.position.x > 360 {
                item.velocity.dx = -abs(item.velocity.dx)
                item.node.xScale = -1.0
            } else if item.node.position.x < -360 {
                item.velocity.dx = abs(item.velocity.dx)
                item.node.xScale = 1.0
            }

            if item.turnTimer <= 0 {
                item.turnTimer = Double.random(in: 1.8...4.2)
                item.velocity.dy = CGFloat.random(in: -22...22)
            }

            // Cull fish far outside vertical view window
            if item.node.position.y < minKeepY || item.node.position.y > maxKeepY {
                item.node.removeFromParent()
                activeFish.remove(at: i)
            } else {
                activeFish[i] = item
            }
        }
    }
}
