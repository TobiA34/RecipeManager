import Foundation
import UIKit
import PDFKit

/// Generate PDF data for a recipe (for export/share).
func generateRecipePDF(recipe: Recipe, scaledServings: Int? = nil) -> Data {
    let pageWidth: CGFloat = 612
    let pageHeight: CGFloat = 792
    let margin: CGFloat = 50
    let lineHeight: CGFloat = 22

    let pdfMeta = [kCGPDFContextCreator: "Recipe Manager"]
    let format = UIGraphicsPDFRendererFormat()
    format.documentInfo = pdfMeta as [String: Any]

    let pageRect = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
    let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)

    let data = renderer.pdfData { context in
        context.beginPage()
        var y = margin

        let titleFont = UIFont.boldSystemFont(ofSize: 24)
        let sectionFont = UIFont.boldSystemFont(ofSize: 16)
        let bodyFont = UIFont.systemFont(ofSize: 12)

        func draw(_ text: String, font: UIFont, color: UIColor = .black) {
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
            let rect = CGRect(x: margin, y: y, width: pageWidth - 2 * margin, height: 200)
            (text as NSString).draw(in: rect, withAttributes: attrs)
            let bounds = (text as NSString).boundingRect(with: CGSize(width: pageWidth - 2 * margin, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin, attributes: attrs, context: nil)
            y += bounds.height + 8
        }

        draw(recipe.title.isEmpty ? "Recipe" : recipe.title, font: titleFont)
        y += 12

        if !recipe.ingredients.isEmpty {
            draw("Ingredients", font: sectionFont)
            let ings = (scaledServings != nil && recipe.baseServings > 0 && scaledServings! != recipe.baseServings)
                ? recipe.scaledIngredients(servings: scaledServings!)
                : recipe.ingredients
            for line in ings {
                draw("• \(line)", font: bodyFont)
            }
            y += 16
        }

        if !recipe.steps.isEmpty {
            draw("Steps", font: sectionFont)
            for (i, step) in recipe.steps.enumerated() {
                draw("\(i + 1). \(step.text)", font: bodyFont)
            }
        }

        if !recipe.notes.isEmpty {
            y += 16
            draw("Notes", font: sectionFont)
            draw(recipe.notes, font: bodyFont)
        }
    }

    return data
}

/// Plain-text representation of a recipe (for copy/share as text).
func recipeAsPlainText(recipe: Recipe, scaledServings: Int? = nil) -> String {
    var lines: [String] = []
    lines.append(recipe.title.isEmpty ? "Recipe" : recipe.title)
    lines.append("")
    let ings = (scaledServings != nil && recipe.baseServings > 0 && scaledServings! != recipe.baseServings)
        ? recipe.scaledIngredients(servings: scaledServings!)
        : recipe.ingredients
    if !ings.isEmpty {
        lines.append("Ingredients")
        lines.append(contentsOf: ings.map { "• \($0)" })
        lines.append("")
    }
    if !recipe.steps.isEmpty {
        lines.append("Steps")
        for (i, step) in recipe.steps.enumerated() {
            lines.append("\(i + 1). \(step.text)")
        }
        lines.append("")
    }
    if !recipe.notes.isEmpty {
        lines.append("Notes")
        lines.append(recipe.notes)
    }
    if let url = recipe.sourceURL {
        if lines.last?.isEmpty != true { lines.append("") }
        lines.append("Source: \(url.absoluteString)")
    }
    return lines.joined(separator: "\n")
}
