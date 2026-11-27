import AppKit

// macOS uygulama ikonu: 1024x1024 ana görsel çizilir, standart iconset boyutlarına indirgenir.
// Kullanım: GenerateIcon <çıktı.iconset klasörü>

let master = 1024
let symbolName = "photo.fill.on.rectangle.fill"

let sizes: [(Int, String)] = [
    (16, "icon_16x16"),
    (32, "icon_16x16@2x"),
    (32, "icon_32x32"),
    (64, "icon_32x32@2x"),
    (128, "icon_128x128"),
    (256, "icon_128x128@2x"),
    (256, "icon_256x256"),
    (512, "icon_256x256@2x"),
    (512, "icon_512x512"),
    (1024, "icon_512x512@2x"),
]

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

/// Ekran ölçeğinden bağımsız, tam piksel boyutunda bitmap üzerine çizer.
func bitmap(pixels: Int, draw: (NSRect) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw(NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func drawIcon(in rect: NSRect) {
    let size = rect.width

    // Squircle: köşe yarıçapı ≈ %22 (Apple ikon şablonu)
    let cornerRadius = size * 0.2237
    NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).addClip()

    // Yukarıdan aşağıya iki renkli gradyan: açık mavi-mordan koyu indigo-mora
    NSGradient(colors: [
        NSColor(calibratedRed: 0.42, green: 0.47, blue: 0.99, alpha: 1.0),
        NSColor(calibratedRed: 0.24, green: 0.20, blue: 0.80, alpha: 1.0),
    ])?.draw(in: rect, angle: -90)

    // Ortada beyaz, semibold SF Symbol, ikonun ≈ %50'si
    let config = NSImage.SymbolConfiguration(pointSize: size * 0.5, weight: .semibold)
        .applying(.init(paletteColors: [.white]))
    guard let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
        .withSymbolConfiguration(config) else { return }
    let s = symbol.size
    symbol.draw(in: NSRect(x: (size - s.width) / 2, y: (size - s.height) / 2, width: s.width, height: s.height))
}

let masterRep = bitmap(pixels: master) { drawIcon(in: $0) }
let masterImage = NSImage(size: NSSize(width: master, height: master))
masterImage.addRepresentation(masterRep)

for (px, name) in sizes {
    let rep = px == master ? masterRep : bitmap(pixels: px) { masterImage.draw(in: $0) }
    guard let png = rep.representation(using: .png, properties: [:]) else { continue }
    try png.write(to: outputDir.appendingPathComponent("\(name).png"))
    print("\(name).png (\(px)px)")
}
