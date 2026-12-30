import AppKit

// MARK: - NSImage Extension
extension NSImage {
    // MARK: - Properties
    private static var centeredSymbols: [String: NSImage] = [:]

    // MARK: - Methods
    /// The symbol in the middle of a square, by what is visible of it, like the icons in System Settings.
    /// An image view centers the symbol's own box and rounds to whole points, which is up to a point off.
    static func centeredSymbol(_ name: String, size: CGFloat) -> NSImage? {
        let key = "\(name) \(size)"
        if let image = centeredSymbols[key] { return image }
        let configuration = NSImage.SymbolConfiguration(pointSize: size * 0.47, weight: .medium)
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration) else { return nil }
        let scale: CGFloat = 4
        guard let visible = symbol.visiblePart(scale: scale) else { return symbol }
        let width = CGFloat(visible.width) / scale, height = CGFloat(visible.height) / scale
        let frame = NSRect(x: (size - width) / 2, y: (size - height) / 2, width: width, height: height)
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.interpolationQuality = .high
            context.draw(visible, in: frame)
            return true
        }
        image.isTemplate = true
        centeredSymbols[key] = image
        return image
    }

    /// This image without the empty space around it. AppKit rounds a symbol's position whenever it draws one, but not a bitmap's.
    private func visiblePart(scale: CGFloat) -> CGImage? {
        let margin: CGFloat = 1
        let width = Int(((size.width + 2 * margin) * scale).rounded(.up))
        let height = Int(((size.height + 2 * margin) * scale).rounded(.up))
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                                            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                            bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap), let pixels = bitmap.bitmapData else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: scale, y: scale)
        draw(in: NSRect(origin: NSPoint(x: margin, y: margin), size: size))
        NSGraphicsContext.restoreGraphicsState()

        var left = width, right = -1, top = height, bottom = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * bitmap.bytesPerRow + x * 4 + 3] > 0 {
                left = min(left, x)
                right = max(right, x)
                top = min(top, y)
                bottom = max(bottom, y)
            }
        }
        guard right >= 0 else { return nil }
        return bitmap.cgImage?.cropping(to: CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1))
    }
}
