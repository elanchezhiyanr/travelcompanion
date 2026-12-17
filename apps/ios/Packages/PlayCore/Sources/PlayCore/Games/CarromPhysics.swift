import Foundation

extension Carrom {
    struct Simulation {
        var positions: [SIMD2<Double>]
        var pocketed: UInt32
        var frames: [Frame]

        func contains(_ index: Int) -> Bool { pocketed & (1 << index) != 0 }
    }

    static let pockets: [SIMD2<Double>] = [
        SIMD2(0.045, 0.045), SIMD2(0.955, 0.045),
        SIMD2(0.955, 0.955), SIMD2(0.045, 0.955)
    ]

    static func simulate(
        coins: [Coin], origin: SIMD2<Double>, velocity: SIMD2<Double>,
        record: Bool, stepLimit: Int = 1920
    ) -> Simulation {
        let striker = coins.count
        let indices = 0...striker
        var positions = coins.map { SIMD2($0.x, $0.y) } + [origin]
        var velocities = Array(repeating: SIMD2<Double>.zero, count: coins.count) + [velocity]
        var pocketed: UInt32 = 0
        for index in coins.indices where coins[index].pocketedBy != nil { pocketed |= 1 << index }
        var frames: [Frame] = []
        let dt = 1.0 / 240
        let friction = 0.72 * dt

        func frame() -> Frame {
            Frame(positions: positions.map { SIMD2<Float>(Float($0.x), Float($0.y)) }, pocketed: pocketed)
        }

        if record { frames.append(frame()) }
        for step in 1...stepLimit {
            var moving: UInt32 = 0
            for index in indices where pocketed & (1 << index) == 0 {
                let speedSquared = dot(velocities[index], velocities[index])
                guard speedSquared >= 0.000001 else {
                    velocities[index] = .zero
                    continue
                }
                moving |= 1 << index
                let speed = sqrt(speedSquared)
                positions[index] += velocities[index] * dt
                velocities[index] *= max(0, 1 - friction / speed)
                let point = positions[index]
                if (point.x < 0.09 || point.x > 0.91) && (point.y < 0.09 || point.y > 0.91),
                   pockets.contains(where: { dot(point - $0, point - $0) <= 0.045 * 0.045 }) {
                    pocketed |= 1 << index
                    moving &= ~(1 << index)
                    continue
                }
                let radius = index == striker ? strikerRadius : coinRadius
                for axis in 0..<2 {
                    let coordinate = positions[index][axis]
                    if coordinate < radius || coordinate > 1 - radius {
                        let boundary = min(max(coordinate, radius), 1 - radius)
                        positions[index][axis] = boundary
                        if (coordinate - boundary) * velocities[index][axis] > 0 {
                            velocities[index][axis] *= -0.75
                        }
                    }
                }
            }
            if moving == 0 { break }

            for first in indices where moving & (1 << first) != 0 {
                for second in indices where first != second && pocketed & (1 << second) == 0 {
                    if second < first && moving & (1 << second) != 0 { continue }
                    let distance = (first == striker || second == striker) ? strikerRadius + coinRadius : 2 * coinRadius
                    let delta = positions[second] - positions[first]
                    let lengthSquared = dot(delta, delta)
                    guard lengthSquared < distance * distance else { continue }
                    let length = sqrt(lengthSquared)
                    let normal = length > 0 ? delta / length : SIMD2(1, 0)
                    let firstWeight = first == striker ? 2.0 / 3 : 1.0
                    let secondWeight = second == striker ? 2.0 / 3 : 1.0
                    let correction = normal * ((distance - length) / (firstWeight + secondWeight))
                    positions[first] -= correction * firstWeight
                    positions[second] += correction * secondWeight
                    let approach = dot(velocities[first] - velocities[second], normal)
                    if approach > 0 {
                        let impulse = normal * (1.9 * approach / (firstWeight + secondWeight))
                        velocities[first] -= impulse * firstWeight
                        velocities[second] += impulse * secondWeight
                    }
                }
            }
            if record && step.isMultiple(of: 8) { frames.append(frame()) }
        }
        if record {
            let resting = frame()
            if frames.last != resting { frames.append(resting) }
        }
        return Simulation(positions: positions, pocketed: pocketed, frames: frames)
    }

    static func dot(_ lhs: SIMD2<Double>, _ rhs: SIMD2<Double>) -> Double {
        lhs.x * rhs.x + lhs.y * rhs.y
    }
}
