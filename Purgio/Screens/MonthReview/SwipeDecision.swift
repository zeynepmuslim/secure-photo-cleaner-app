//
//  SwipeDecision.swift
//  Purgio
//
//  Created by ZeynepMüslim on 24.11.2026.
//

import CoreGraphics

/// What a released drag on the swipe deck does, from the drag's translation and velocity
/// (both in the screen's points, y down).
enum SwipeDecision: Equatable {
    case store      // up
    case delete     // left
    case keep       // right
    case springBack

    /// How far the card must travel to complete a swipe.
    static let distanceThreshold: CGFloat = 100
    /// How fast a flick must be to complete a swipe, in points per second.
    static let velocityThreshold: CGFloat = 800
    /// Up needs a steeper angle than 60° from horizontal: a thumb's arc curves upward before it goes
    /// right, and a rightward arc mustn't count as up.
    static let upAngleThreshold: CGFloat = .pi / 3
    /// Below this sideways distance the direction comes from the velocity instead.
    static let directionDeadZone: CGFloat = 10

    static func resolve(translation: CGPoint, velocity: CGPoint) -> SwipeDecision {
        let translationAngle = atan2(abs(translation.y), max(abs(translation.x), 1))
        let velocityAngle = atan2(abs(velocity.y), max(abs(velocity.x), 1))
        let isUp = (translation.y < -distanceThreshold && translationAngle > upAngleThreshold)
            || (velocity.y < -velocityThreshold && velocityAngle > upAngleThreshold)
        if isUp { return .store }

        guard abs(translation.x) > distanceThreshold || abs(velocity.x) > velocityThreshold else {
            return .springBack
        }
        let isRight = abs(translation.x) > directionDeadZone ? translation.x > 0 : velocity.x > 0
        return isRight ? .keep : .delete
    }
}
