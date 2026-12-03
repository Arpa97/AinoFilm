//
//  ContentView.swift
//  AinoFilm
//
//  Created by Andrea D'Arpa on 12/3/26.
//


import SwiftUI

struct ContentView: View {

    @StateObject private var camera = CameraService()

    @State private var manualExposure = false
    @State private var manualFocus = false
    @State private var manualWB = false

    @State private var iso: Float = 100
    @State private var shutterSpeed: Double = 1.0 / 125
    @State private var focusPosition: Float = 0.5
    @State private var temperature: Float = 5500
    @State private var tint: Float = 0
    @State private var selectedRecipe = "neutral"

    private let isoValues: [Float] = [
        35, 50, 64, 80, 100, 125,
        160, 200, 250, 320, 400,
        500, 640, 800, 1000, 1250,
        1600, 2000, 2500, 3200,
        4000, 5000, 6400, 7840
    ]

    private let shutterDenominators: [Double] = [
        1, 2, 4, 8, 15, 30,
        60, 125, 250, 500,
        1000, 2000, 4000, 8000,
        16000, 32000, 64000
    ]
    
    private var previewAspectRatio: CGFloat {

        guard let image = camera.previewImage,
              image.height > 0 else {
            return 3.0 / 4.0
        }

        return CGFloat(image.width) /
               CGFloat(image.height)
    }
    
    @State private var activePanel: ControlPanel?

    private enum ControlPanel: String, Identifiable {

        case exposure
        case focus
        case whiteBalance
        case recipes
        var id: String { rawValue }
    }

    private var currentRecipe: FilmRecipe {

        FilmRecipe.builtIn.first {
            $0.id == selectedRecipe
        } ?? .neutral
    }
    
    private var recipeSelector: some View {

        ScrollView(.horizontal, showsIndicators: false) {

            HStack(spacing: 8) {

                ForEach(FilmRecipe.builtIn) { recipe in

                    Button {

                        selectedRecipe = recipe.id

                        camera.setRecipe(recipe)

                    } label: {

                        Text(recipe.name)
                            .font(.system(
                                size: 12,
                                weight: .medium
                            ))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                selectedRecipe == recipe.id
                                ? Color.white
                                : Color.white.opacity(0.1)
                            )
                            .foregroundStyle(
                                selectedRecipe == recipe.id
                                ? Color.black
                                : Color.white
                            )
                            .clipShape(Capsule())
                    }
                    .disabled(camera.isCapturing)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    var body: some View {

        GeometryReader { geometry in

            let landscape =
                geometry.size.width > geometry.size.height

            Group {
                if landscape {
                    landscapeLayout
                } else {
                    portraitLayout
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            camera.start()
        }
        .onDisappear {
            camera.stop()
        }
        .sheet(item: $activePanel) { panel in

            controlPanel(panel)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }
    
    // MARK: - Adaptive Layout

    private var portraitLayout: some View {

        VStack(spacing: 10) {

            compactHeader

            compactParameters

            viewfinder
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )
                .layoutPriority(1)

            captureBar
                .padding(.bottom, 8)
        }
        .padding(.top, 4)
    }

    private var landscapeLayout: some View {

        HStack(spacing: 16) {

            viewfinder
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )
                .layoutPriority(1)

            VStack(spacing: 16) {

                compactHeader

                compactParameters

                Spacer(minLength: 0)

                shutterButton

                Spacer(minLength: 0)

                whiteBalanceButton
            }
            .frame(width: 190)
        }
        .padding(8)
    }
    
    // MARK: - Viewfinder

    private var viewfinder: some View {

        GeometryReader { geometry in

            let ratio = previewAspectRatio

            let width = min(
                geometry.size.width,
                geometry.size.height * ratio
            )

            let height = width / ratio

            ZStack {

                Color.black

                FilteredPreview(
                    image: camera.previewImage
                )
                .frame(
                    width: width,
                    height: height
                )
                .clipped()
                .overlay(alignment: .bottom) {

                    compactRecipeSelector
                        .padding(.bottom, 12)
                }
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height
            )
        }
    }
    
    // MARK: - Compact Header

    private var compactHeader: some View {

        HStack {

            Text("AinoFilm.")
                .font(.system(
                    size: 15,
                    weight: .bold
                ))
                .tracking(3)

            Spacer()

            Text(manualExposure ? "M" : "AUTO")
                .font(.system(
                    size: 11,
                    design: .monospaced
                ))

            Text("JPEG")
                .font(.system(
                    size: 10,
                    design: .monospaced
                ))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("AinoFilm.")
                .font(.system(size: 28, weight: .bold))

            Spacer()

            Text(manualExposure ? "M" : "AUTO")
                .font(.system(
                    size: 14,
                    design: .monospaced
                ))

            Text("JPEG")
                .font(.system(
                    size: 12,
                    design: .monospaced
                ))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
    }

    
    // MARK: - Compact Parameters

    private var compactParameters: some View {

        HStack(spacing: 0) {

            parameterButton(
                title: "ISO",
                value: manualExposure
                    ? "\(Int(iso))"
                    : "AUTO"
            ) {
                activePanel = .exposure
            }

            parameterButton(
                title: "SS",
                value: manualExposure
                    ? shutterLabel(shutterSpeed)
                    : "AUTO"
            ) {
                activePanel = .exposure
            }

            parameterButton(
                title: "LENS",
                value: String(
                    format: "f/%.1f",
                    camera.capabilities?.aperture ?? 1.6
                )
            ) {}

            parameterButton(
                title: "FOCUS",
                value: manualFocus ? "MF" : "AF"
            ) {
                activePanel = .focus
            }
        }
        .padding(.horizontal, 8)
    }

    private func parameterButton(
        title: String,
        value: String,
        action: @escaping () -> Void
    ) -> some View {

        Button(action: action) {

            VStack(spacing: 3) {

                Text(title)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)

                Text(value)
                    .font(.system(
                        size: 13,
                        weight: .medium,
                        design: .monospaced
                    ))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Film Simulation Menu

    private var compactRecipeSelector: some View {

        Button {

            activePanel = .recipes

        } label: {

            HStack(spacing: 8) {

                Image(systemName: "film")
                    .font(.system(size: 12))

                Text(currentRecipe.name)
                    .font(.system(
                        size: 12,
                        weight: .medium
                    ))

                Image(systemName: "chevron.up")
                    .font(.system(size: 9))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.black.opacity(0.75))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(camera.isCapturing)
    }
    
    private var recipeControls: some View {

        VStack(spacing: 8) {

            ForEach(FilmRecipe.builtIn) { recipe in

                Button {

                    selectedRecipe = recipe.id

                    camera.setRecipe(recipe)

                    activePanel = nil

                } label: {

                    HStack {

                        Text(recipe.name)
                            .font(.system(
                                size: 16,
                                weight: .medium
                            ))

                        Spacer()

                        if selectedRecipe == recipe.id {

                            Image(systemName: "checkmark")
                                .foregroundStyle(.orange)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .background(
                        selectedRecipe == recipe.id
                            ? Color.orange.opacity(0.12)
                            : Color.white.opacity(0.05)
                    )
                    .clipShape(
                        RoundedRectangle(cornerRadius: 10)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // MARK: - Exposure Summary

    private var exposureBar: some View {
        HStack {

            parameter(
                title: "ISO",
                value: manualExposure
                    ? "\(Int(iso))"
                    : "AUTO"
            )

            Spacer()

            parameter(
                title: "SHUTTER",
                value: manualExposure
                    ? shutterLabel(shutterSpeed)
                    : "AUTO"
            )

            Spacer()

            parameter(
                title: "LENS",
                value: String(
                    format: "f/%.1f",
                    camera.capabilities?.aperture ?? 1.6
                )
            )

            Spacer()

            parameter(
                title: "FOCUS",
                value: manualFocus ? "MF" : "AF"
            )
        }
        .padding(.horizontal, 20)
    }

    private func parameter(
        title: String,
        value: String
    ) -> some View {

        VStack(alignment: .leading, spacing: 4) {

            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(
                    size: 17,
                    weight: .medium,
                    design: .monospaced
                ))
        }
    }

    // MARK: - Exposure

    private var exposureControls: some View {

        VStack(spacing: 8) {

            Toggle(
                "Manual Exposure",
                isOn: $manualExposure
            )
            .onChange(of: manualExposure) { _, enabled in

                if enabled {
                    applyExposure()
                } else {
                    camera.setAutoExposure()
                }
            }

            if manualExposure {

                HStack {

                    Text("ISO")

                    Spacer()

                    Picker("ISO", selection: $iso) {

                        ForEach(
                            availableISO,
                            id: \.self
                        ) { value in

                            Text("\(Int(value))")
                                .tag(value)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: iso) { _, _ in
                        applyExposure()
                    }
                }

                HStack {

                    Text("Shutter Speed")

                    Spacer()

                    Picker(
                        "Shutter Speed",
                        selection: $shutterSpeed
                    ) {

                        ForEach(
                            availableShutterSpeeds,
                            id: \.self
                        ) { duration in

                            Text(shutterLabel(duration))
                                .tag(duration)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: shutterSpeed) { _, _ in
                        applyExposure()
                    }
                }
            }
        }
    }

    // MARK: - Focus

    private var focusControls: some View {

        VStack(spacing: 8) {

            Toggle(
                "Manual Focus",
                isOn: $manualFocus
            )
            .onChange(of: manualFocus) { _, enabled in

                if enabled {
                    camera.setFocus(
                        position: focusPosition
                    )
                } else {
                    camera.setAutoFocus()
                }
            }

            if manualFocus {

                Slider(
                    value: $focusPosition,
                    in: 0...1
                )
                .onChange(of: focusPosition) { _, value in

                    camera.setFocus(position: value)
                }

                HStack {

                    Text("NEAR")

                    Spacer()

                    Text(
                        "\(focusPosition, specifier: "%.2f")"
                    )

                    Spacer()

                    Text("FAR")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - White Balance

    private var whiteBalanceControls: some View {

        VStack(spacing: 8) {

            Toggle(
                "Manual White Balance",
                isOn: $manualWB
            )
            .onChange(of: manualWB) { _, enabled in

                if enabled {
                    applyWhiteBalance()
                } else {
                    camera.setAutoWhiteBalance()
                }
            }

            if manualWB {

                HStack {

                    Text("Temperature")

                    Spacer()

                    Text("\(Int(temperature)) K")
                }

                Slider(
                    value: $temperature,
                    in: 2500...10000,
                    step: 100
                )
                .onChange(of: temperature) { _, _ in
                    applyWhiteBalance()
                }

                HStack {

                    Text("Tint")

                    Spacer()

                    Text("\(Int(tint))")
                }

                Slider(
                    value: $tint,
                    in: -100...100,
                    step: 1
                )
                .onChange(of: tint) { _, _ in
                    applyWhiteBalance()
                }
            }
        }
    }

    // MARK: - Shutter

    private var shutterButton: some View {

        Button {
            camera.capturePhoto()
        } label: {

            ZStack {

                Circle()
                    .strokeBorder(
                        Color.white,
                        lineWidth: 3
                    )
                    .frame(width: 76, height: 76)

                Circle()
                    .fill(
                        camera.isCapturing
                            ? Color.gray
                            : Color.white
                    )
                    .frame(width: 64, height: 64)
            }
        }
        .disabled(
            !camera.isRunning ||
            camera.isCapturing
        )
        .padding(.bottom, 8)
    }

    // MARK: - Capture Bar

    private var captureBar: some View {

        HStack {

            Color.clear
                .frame(width: 44, height: 44)

            Spacer()

            shutterButton

            Spacer()

            whiteBalanceButton
        }
        .padding(.horizontal, 24)
    }

    private var whiteBalanceButton: some View {

        Button {

            activePanel = .whiteBalance

        } label: {

            VStack(spacing: 4) {

                Image(systemName: "sun.max")
                    .font(.system(size: 20))

                Text(
                    manualWB
                        ? "\(Int(temperature))K"
                        : "AWB"
                )
                .font(.system(
                    size: 9,
                    design: .monospaced
                ))
            }
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Control Panels

    private func controlPanel(
        _ panel: ControlPanel
    ) -> some View {

        VStack(spacing: 20) {

            HStack {

                Text(panelTitle(panel))
                    .font(.system(
                        size: 20,
                        weight: .semibold
                    ))

                Spacer()

                Button {

                    activePanel = nil

                } label: {

                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                }
            }

            ScrollView {

                VStack(spacing: 16) {

                    switch panel {

                    case .exposure:
                        exposureControls

                    case .focus:
                        focusControls

                    case .whiteBalance:
                        whiteBalanceControls
                        
                    case .recipes:
                        recipeControls
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(24)
        .padding(.top, 12)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .background(Color.black)
    }

    private func panelTitle(
        _ panel: ControlPanel
    ) -> String {
        
        switch panel {
            
        case .exposure:
            return "Exposure"
            
        case .focus:
            return "Manual Focus"
            
        case .whiteBalance:
            return "White Balance"
            
        case .recipes:
            return "Film Simulations"
    }
    }
    
    // MARK: - Helpers

    private var availableISO: [Float] {

        guard let capabilities = camera.capabilities
        else { return isoValues }

        return isoValues.filter {
            $0 >= capabilities.minISO &&
            $0 <= capabilities.maxISO
        }
    }

    private var availableShutterSpeeds: [Double] {

        let durations = shutterDenominators.map {
            1.0 / $0
        }

        guard let capabilities = camera.capabilities
        else { return durations }

        return durations.filter {
            $0 >= capabilities.minExposureDuration &&
            $0 <= capabilities.maxExposureDuration
        }
    }

    private func applyExposure() {

        guard manualExposure else { return }

        camera.setExposure(
            iso: iso,
            duration: shutterSpeed
        )
    }

    private func applyWhiteBalance() {

        guard manualWB else { return }

        camera.setWhiteBalance(
            temperature: temperature,
            tint: tint
        )
    }

    private func shutterLabel(
        _ duration: Double
    ) -> String {

        if duration >= 1 {
            return "1s"
        }

        return "1/\(Int((1 / duration).rounded()))"
    }
}

#Preview {
    ContentView()
}
