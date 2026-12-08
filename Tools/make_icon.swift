#!/usr/bin/env swift
import AppKit
import Foundation
import SwiftUI

@MainActor
func renderIcon() throws {
    let cornerRadius: CGFloat = 220
    let tileSize: CGFloat = 864

    let tile = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

    let content = ZStack {
        tile
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 1.00, green: 0.68, blue: 0.28),
                        Color(red: 0.95, green: 0.30, blue: 0.27)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RadialGradient(
                    colors: [Color.white.opacity(0.28), Color.clear],
                    center: .topLeading,
                    startRadius: 0,
                    endRadius: 720
                )
                .clipShape(tile)
            )
            .overlay(
                tile.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.40), Color.white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 4
                )
            )
            .frame(width: tileSize, height: tileSize)
            .shadow(color: Color.black.opacity(0.16), radius: 26, y: 16)

        Image(systemName: "cup.and.saucer.fill")
            .font(.system(size: 390, weight: .medium))
            .foregroundStyle(.white)
            .shadow(color: Color.black.opacity(0.15), radius: 22, y: 12)
    }
    .frame(width: 1024, height: 1024)

    let renderer = ImageRenderer(content: content)
    renderer.scale = 1
    renderer.isOpaque = false

    guard let image = renderer.nsImage,
          let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "WakelyIcon", code: 1, userInfo: [
            NSLocalizedDescriptionKey: "Unable to render app icon"
        ])
    }

    let outputURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Resources/AppIcon-1024.png")
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    try png.write(to: outputURL)
    print(outputURL.path)
}

try MainActor.assumeIsolated {
    try renderIcon()
}
