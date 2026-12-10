import UIKit

enum NyxelWatermark {
    static func apply(to image: UIImage) -> UIImage {
        let size = image.size
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            image.draw(at: .zero)

            // Banda inferior degradada
            let bandHeight: CGFloat = max(62, size.height * 0.06)
            let band = CGRect(x: 0, y: size.height - bandHeight, width: size.width, height: bandHeight)
            let cg = ctx.cgContext
            cg.saveGState()
            let colors = [UIColor(white: 0, alpha: 0.0).cgColor,
                          UIColor(white: 0, alpha: 0.78).cgColor]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors as CFArray, locations: [0, 1]) {
                cg.clip(to: band)
                cg.drawLinearGradient(grad,
                                      start: CGPoint(x: 0, y: band.minY),
                                      end: CGPoint(x: 0, y: band.maxY),
                                      options: [])
            }
            cg.restoreGState()

            // Pastilla accent lateral
            let pillRect = CGRect(x: 18, y: band.midY - 3, width: 6, height: 6)
            UIColor(red: 0.42, green: 0.86, blue: 0.75, alpha: 1).setFill()
            UIBezierPath(ovalIn: pillRect).fill()

            // Texto "NYXEL"
            let brand = NSAttributedString(string: "NYXEL", attributes: [
                .font: UIFont.systemFont(ofSize: max(18, size.width * 0.028), weight: .heavy),
                .foregroundColor: UIColor.white,
                .kern: 3.0
            ])
            let brandSize = brand.size()
            brand.draw(at: CGPoint(x: 34, y: band.midY - brandSize.height / 2))

            // Sub-marca
            let sub = NSAttributedString(string: "EXTERNAL · nyxel.app", attributes: [
                .font: UIFont.systemFont(ofSize: max(10, size.width * 0.014), weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.65),
                .kern: 1.2
            ])
            let subSize = sub.size()
            sub.draw(at: CGPoint(x: size.width - subSize.width - 20,
                                 y: band.midY - subSize.height / 2))
        }
    }
}
