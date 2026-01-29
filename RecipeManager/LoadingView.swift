//
//  LoadingView.swift
//  RecipeManager
//
//  Animated launch screen: icon pulse, text reveal, bouncing loader.
//

import SwiftUI

struct LoadingView: View {
    @State private var iconScale: CGFloat = 0.6
    @State private var iconOpacity: Double = 0
    @State private var iconRotation: Double = -8
    @State private var titleOpacity: Double = 0
    @State private var titleOffset: CGFloat = 20
    @State private var taglineOpacity: Double = 0

    var body: some View {
        ZStack {
            // Warm gradient background
            LinearGradient(
                colors: [
                    AppTheme.background,
                    AppTheme.accentSoft.opacity(0.25),
                    AppTheme.background
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Subtle radial glow behind icon
            Circle()
                .fill(
                    RadialGradient(
                        colors: [AppTheme.accent.opacity(0.15), .clear],
                        center: .center,
                        startRadius: 20,
                        endRadius: 120
                    )
                )
                .frame(width: 240, height: 240)
                .blur(radius: 20)
                .scaleEffect(iconScale)

            VStack(spacing: 0) {
                Spacer()

                // Animated icon stack
                ZStack {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 72))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.accent)
                        .scaleEffect(iconScale)
                        .opacity(iconOpacity)
                        .rotationEffect(.degrees(iconRotation))
                }
                .frame(height: 100)

                // Title with stagger
                Text("Recipe Manager")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .opacity(titleOpacity)
                    .offset(y: titleOffset)
                    .padding(.top, 28)

                Text("Never lose a recipe again")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .opacity(taglineOpacity)
                    .padding(.top, 8)

                Spacer()

                // Bouncing dots loader (TimelineView drives the bounce)
                TimelineView(.periodic(from: .now, by: 0.4)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let index = Int(t / 0.4) % 3
                    HStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { i in
                            Circle()
                                .fill(AppTheme.accent)
                                .frame(width: 10, height: 10)
                                .scaleEffect(index == i ? 1.35 : 0.85)
                        }
                    }
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: index)
                }
                .padding(.bottom, 56)
            }
        }
        .onAppear {
            // Icon: pop in with spring + slight rotation
            withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) {
                iconScale = 1
                iconOpacity = 1
                iconRotation = 0
            }
            // Title: fade + slide up
            withAnimation(.easeOut(duration: 0.5).delay(0.25)) {
                titleOpacity = 1
                titleOffset = 0
            }
            // Tagline
            withAnimation(.easeOut(duration: 0.4).delay(0.5)) {
                taglineOpacity = 1
            }
        }
    }
}