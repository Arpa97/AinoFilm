//
//  FilmEngine.swift
//  AinoFilm
//
//  Created by Andrea D'Arpa on 12/3/26.
//

import Foundation
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreGraphics
import ImageIO

nonisolated final class FilmEngine {

    private let context = CIContext()

    // MARK: - RAW Development

    func developRAW(_ data: Data) -> CIImage? {

        guard let rawFilter = CIRAWFilter(
            imageData: data,
            identifierHint: nil
        ) else {
            return nil
        }

        return rawFilter.outputImage
    }

    // MARK: - Film Simulation

    func apply(
        _ recipe: FilmRecipe,
        to image: CIImage
    ) -> CIImage {

        if recipe.id == "neutral" {
            return image
        }

        var result = image

        // Highlights and Shadows

        let tone = CIFilter.highlightShadowAdjust()

        tone.inputImage = result
        tone.highlightAmount = recipe.highlights
        tone.shadowAmount = recipe.shadows

        result = tone.outputImage ?? result

        // RGB Color Response

        let matrix = CIFilter.colorMatrix()

        matrix.inputImage = result

        matrix.rVector = CIVector(
            x: CGFloat(recipe.redGain),
            y: 0,
            z: 0,
            w: 0
        )

        matrix.gVector = CIVector(
            x: 0,
            y: CGFloat(recipe.greenGain),
            z: 0,
            w: 0
        )

        matrix.bVector = CIVector(
            x: 0,
            y: 0,
            z: CGFloat(recipe.blueGain),
            w: 0
        )

        result = matrix.outputImage ?? result

        // Color Controls

        let colors = CIFilter.colorControls()

        colors.inputImage = result
        colors.saturation = recipe.saturation
        colors.contrast = recipe.contrast
        colors.brightness = recipe.brightness

        result = colors.outputImage ?? result

        return result.cropped(to: image.extent)
    }
    
    func makePreviewImage(
        from pixelBuffer: CVPixelBuffer,
        recipe: FilmRecipe
    ) -> CGImage? {

        let input = CIImage(
            cvPixelBuffer: pixelBuffer
        )

        let maxDimension: CGFloat = 1080

        let longestSide = max(
            input.extent.width,
            input.extent.height
        )

        guard longestSide > 0 else {
            return nil
        }

        let scale = min(
            1.0,
            maxDimension / longestSide
        )

        let resized = input.transformed(
            by: CGAffineTransform(
                scaleX: scale,
                y: scale
            )
        )

        let processed = apply(
            recipe,
            to: resized
        )

        return context.createCGImage(
            processed,
            from: processed.extent
        )
    }

    // MARK: - JPEG Export

    func exportJPEG(_ image: CIImage) -> Data? {

        guard let colorSpace = CGColorSpace(
            name: CGColorSpace.sRGB
        ) else {
            return nil
        }

        return context.jpegRepresentation(
            of: image,
            colorSpace: colorSpace,
            options: [
                CIImageRepresentationOption(
                    rawValue: kCGImageDestinationLossyCompressionQuality as String
                ): 0.98
            ]
        )
    }
    // MARK: - Full Pipeline

    func processRAW(
        _ data: Data,
        recipe: FilmRecipe
    ) -> Data? {

        guard let developed = developRAW(data) else {
            return nil
        }

        let processed = apply(
            recipe,
            to: developed
        )

        return exportJPEG(processed)
    }

    func processJPEG(
        _ data: Data,
        recipe: FilmRecipe
    ) -> Data? {

        if recipe.id == "neutral" {
            return data
        }

        guard let image = CIImage(
            data: data,
            options: [.applyOrientationProperty: true]
        ) else {
            return nil
        }

        let processed = apply(recipe, to: image)

        return exportJPEG(processed)
    }
}
