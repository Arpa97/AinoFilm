//
//  FilmRecipe.swift
//  AinoFilm
//
//  Created by Andrea D'Arpa on 12/3/26.
//

import Foundation

nonisolated struct FilmRecipe: Identifiable, Codable, Sendable {

    var id: String
    var name: String

    var saturation: Float
    var contrast: Float
    var brightness: Float

    var highlights: Float
    var shadows: Float

    var redGain: Float
    var greenGain: Float
    var blueGain: Float

    static let neutral = FilmRecipe(
        id: "neutral",
        name: "Original",
        saturation: 1.0,
        contrast: 1.0,
        brightness: 0.0,
        highlights: 1.0,
        shadows: 0.0,
        redGain: 1.0,
        greenGain: 1.0,
        blueGain: 1.0
    )

    static let builtIn: [FilmRecipe] = [

        neutral,

        FilmRecipe(
            id: "classic-chrome",
            name: "Classic Chrome",
            saturation: 0.72,
            contrast: 1.12,
            brightness: -0.02,
            highlights: 0.85,
            shadows: 0.05,
            redGain: 1.03,
            greenGain: 1.0,
            blueGain: 0.96
        ),

        FilmRecipe(
            id: "classic-negative",
            name: "Classic Negative",
            saturation: 0.85,
            contrast: 1.28,
            brightness: -0.03,
            highlights: 0.85,
            shadows: 0.02,
            redGain: 1.06,
            greenGain: 1.02,
            blueGain: 0.94
        ),

        FilmRecipe(
            id: "velvia",
            name: "Velvia",
            saturation: 1.45,
            contrast: 1.18,
            brightness: 0.0,
            highlights: 0.95,
            shadows: 0.0,
            redGain: 1.03,
            greenGain: 1.06,
            blueGain: 1.04
        ),

        FilmRecipe(
            id: "portra-400",
            name: "Portra 400",
            saturation: 0.85,
            contrast: 0.88,
            brightness: 0.025,
            highlights: 0.80,
            shadows: 0.12,
            redGain: 1.06,
            greenGain: 1.02,
            blueGain: 0.96
        ),

        FilmRecipe(
            id: "acros",
            name: "Acros",
            saturation: 0.0,
            contrast: 1.25,
            brightness: -0.01,
            highlights: 0.90,
            shadows: 0.03,
            redGain: 1.0,
            greenGain: 1.0,
            blueGain: 1.0
        ),

        FilmRecipe(
            id: "kodachrome-64",
            name: "Kodachrome 64",
            saturation: 1.15,
            contrast: 1.22,
            brightness: -0.01,
            highlights: 0.88,
            shadows: 0.02,
            redGain: 1.08,
            greenGain: 1.0,
            blueGain: 0.94
        )
    ]
}
